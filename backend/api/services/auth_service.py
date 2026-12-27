import re
import secrets
import logging
from datetime import datetime
from urllib.parse import urlparse
import requests
from django.core.signing import TimestampSigner, BadSignature, SignatureExpired
from ..models import User

logger = logging.getLogger(__name__)

_TOKEN_PREFIX = "nst-"
_TOKEN_MAX_AGE_SECONDS = 60 * 60 * 24 * 30  # 30 days
_TOKEN_SIGNER = TimestampSigner(salt="nishan.auth.token.v1")


class AuthService:
    @staticmethod
    def generate_token(user_id):
        """Generate a cryptographically signed HMAC-SHA256 authentication token."""
        signed = _TOKEN_SIGNER.sign(str(user_id))
        return f"{_TOKEN_PREFIX}{signed}"

    @staticmethod
    def register(username, password, email=None, phone_number=None, country=None, otp_code=None):
        """Register a new user with email OTP verification"""
        from .email_service import EmailService

        # Verify OTP
        clean_username = str(username or '').strip()
        clean_email = str(email or '').strip().lower()
        if not clean_username or not clean_email or not otp_code:
            return {'status': 'error', 'message': 'Email and verification code are required'}
        
        if not EmailService.verify_otp(clean_email, otp_code):
            return {'status': 'error', 'message': 'Invalid or expired verification code'}

        # Check if username exists (case-insensitive)
        if User.objects.filter(username__iexact=clean_username).exists():
            return {'status': 'error', 'message': 'Username already exists'}

        # Check if email exists (case-insensitive)
        if User.objects.filter(email__iexact=clean_email).exists():
            return {'status': 'error', 'message': 'Email is already registered'}

        # Create user
        user = User(
            username=clean_username,
            email=clean_email,
            phone_number=phone_number,
            country=country,
            is_verified=True
        )
        user.set_password(password)
        user.save()

        # Generate token
        token = AuthService.generate_token(user.id)

        return {
            'status': 'success',
            'token': token,
            'user': {
                'id': user.id,
                'nishan_id': user.account_id if user.account_id else str(10000000 + user.id),
                'username': user.username,
                'email': user.email,
                'phone_number': user.phone_number,
                'country': user.country,
                'points': user.points,
                'is_admin': user.is_admin,
                'avatar': user.avatar.url if user.avatar else None,
            }
        }

    @staticmethod
    def login(username, password):
        """Login user (supports username or email, case-insensitive)"""
        ident = str(username or '').strip()
        if not ident:
            return {'status': 'error', 'message': 'Invalid credentials'}
        if '@' in ident:
            user = User.objects.filter(email__iexact=ident).first()
        else:
            user = User.objects.filter(username__iexact=ident).first()
        if not user:
            logger.info('AuthService.login failed - user not found: %s', ident)
            return {'status': 'error', 'message': 'Invalid credentials'}

        if not user.check_password(password):
            logger.info('AuthService.login failed - bad password for user: %s', ident)
            return {'status': 'error', 'message': 'Invalid credentials'}

        if user.is_banned:
            reason = user.ban_reason or 'مخالفة شروط الاستخدام'
            duration_text = ''
            if user.banned_until:
                duration_text = f' حتى {user.banned_until.strftime("%Y-%m-%d")}'
            else:
                duration_text = ' بشكل دائم'
            return {'status': 'error', 'message': f'حسابك محظور{duration_text}. السبب: {reason}'}

        # Update last login
        user.last_login = datetime.now()
        user.save(update_fields=['last_login'])

        # Generate token
        token = AuthService.generate_token(user.id)
        logger.info('AuthService.login success for user: %s (id=%s)', user.username, user.id)

        return {
            'status': 'success',
            'token': token,
            'user': {
                'id': user.id,
                'nishan_id': user.account_id if user.account_id else str(10000000 + user.id),
                'username': user.username,
                'email': user.email,
                'phone_number': user.phone_number,
                'country': user.country,
                'points': user.points,
                'is_admin': user.is_admin,
                'avatar': user.avatar.url if user.avatar else None,
            }
        }

    @staticmethod
    def google_login(id_token):
        """Login or Register user via Google OAuth/Firebase"""
        if not id_token:
            return {'status': 'error', 'message': 'ID Token is required'}

        try:
            # Verify the token via Google's official tokeninfo endpoint with strict timeout
            resp = requests.get(
                "https://oauth2.googleapis.com/tokeninfo",
                params={"id_token": id_token},
                timeout=10,
            )
            if resp.status_code != 200:
                return {'status': 'error', 'message': 'Invalid Google token'}
            idinfo = resp.json()

            email = idinfo.get('email')
            email_verified = str(idinfo.get('email_verified', '')).lower() == 'true'
            display_name = idinfo.get('name')
            avatar_url = idinfo.get('picture')

            if not email or not email_verified:
                return {'status': 'error', 'message': 'Verified email not provided by Google'}
        except Exception as e:
            logger.error(f"Google token verification failed: {e}")
            return {'status': 'error', 'message': 'Invalid Google token'}
        email = str(email).strip().lower()
        user = User.objects.filter(email__iexact=email).first()
        if user is not None:
            if user.is_banned:
                reason = user.ban_reason or 'مخالفة شروط الاستخدام'
                duration_text = ''
                if user.banned_until:
                    duration_text = f' حتى {user.banned_until.strftime("%Y-%m-%d")}'
                else:
                    duration_text = ' بشكل دائم'
                return {'status': 'error', 'message': f'حسابك محظور{duration_text}. السبب: {reason}'}
            
            # Login successful
            user.last_login = datetime.now()
            if user.registration_source != 'Google':
                user.registration_source = 'Google'
            
            if not user.avatar and avatar_url:
                AuthService._download_google_avatar(user, avatar_url)
                    
            user.save()
            logger.info('AuthService.google_login success for existing user: %s', email)
        else:
            # Register new user with safe sanitized unique username
            raw_base = display_name if display_name else email.split('@')[0]
            base_username = re.sub(r'[^a-zA-Z0-9_\u0600-\u06FF]+', '', str(raw_base)).lower()[:28]
            if len(base_username) < 2:
                base_username = re.sub(r'[^a-zA-Z0-9_]+', '', email.split('@')[0]).lower()[:24] or 'player'
            username = base_username
            counter = 1
            while User.objects.filter(username__iexact=username).exists():
                username = f"{base_username[:24]}{counter}"
                counter += 1
                
            user = User(
                username=username,
                email=email,
                is_verified=True,
                registration_source='Google'
            )
            # Set unusable password since auth is via Google
            user.set_password(secrets.token_hex(16))
            user.save()
            
            if avatar_url:
                AuthService._download_google_avatar(user, avatar_url, save_user=True)
                    
            logger.info('AuthService.google_login created new user: %s', email)

        # Generate token
        token = AuthService.generate_token(user.id)

        return {
            'status': 'success',
            'token': token,
            'user': {
                'id': user.id,
                'nishan_id': user.account_id if user.account_id else str(10000000 + user.id),
                'username': user.username,
                'email': user.email,
                'points': user.points,
                'is_admin': user.is_admin,
                'avatar': user.avatar.url if user.avatar else None
            }
        }

    @staticmethod
    def _download_google_avatar(user, avatar_url, save_user=False):
        """Safely download a Google profile avatar over HTTPS with size and host checks."""
        try:
            parsed = urlparse(str(avatar_url))
            if parsed.scheme != 'https' or not (parsed.hostname or '').endswith('googleusercontent.com'):
                return
            resp = requests.get(avatar_url, timeout=8, stream=True)
            if resp.status_code == 200:
                content = resp.content[:2 * 1024 * 1024]  # Max 2MB
                if content:
                    from django.core.files.base import ContentFile
                    user.avatar.save(f"google_{user.id}.jpg", ContentFile(content), save=False)
                    if save_user:
                        user.save(update_fields=['avatar'])
        except Exception as e:
            logger.error(f"Failed to download Google avatar: {e}")

    @staticmethod
    def guest_mode():
        """Allow guest mode access"""
        return {
            'status': 'success',
            'mode': 'guest',
            'message': 'Guest mode enabled - read-only access'
        }

    @staticmethod
    def get_user_from_token(token):
        """Verify HMAC-SHA256 signed token and return the corresponding active User."""
        if not token or not isinstance(token, str) or not token.startswith(_TOKEN_PREFIX):
            return None

        signed_payload = token[len(_TOKEN_PREFIX):]
        try:
            raw_user_id = _TOKEN_SIGNER.unsign(signed_payload, max_age=_TOKEN_MAX_AGE_SECONDS)
            user_id = int(raw_user_id)
            user = User.objects.get(id=user_id)
            if user.is_banned:
                from rest_framework.exceptions import AuthenticationFailed
                reason = user.ban_reason or 'مخالفة شروط الاستخدام'
                if user.banned_until:
                    duration_text = f' حتى {user.banned_until.strftime("%Y-%m-%d")}'
                else:
                    duration_text = ' بشكل دائم'
                msg = f'حسابك محظور{duration_text}. السبب: {reason}'
                raise AuthenticationFailed({'status': 'error', 'message': msg})
            return user
        except (BadSignature, SignatureExpired, ValueError, User.DoesNotExist):
            return None
