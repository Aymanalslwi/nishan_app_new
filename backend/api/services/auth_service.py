import secrets
import logging
from datetime import datetime
from ..models import User

logger = logging.getLogger(__name__)


class AuthService:
    @staticmethod
    def generate_token(user_id):
        """Generate a simple demo token"""
        random_part = secrets.token_hex(8)
        return f"demo-{user_id}-{random_part}"

    @staticmethod
    def register(username, password, email=None, phone_number=None, country=None, otp_code=None):
        """Register a new user with email OTP verification"""
        from .email_service import EmailService

        # Verify OTP
        if not email or not otp_code:
            return {'status': 'error', 'message': 'Email and verification code are required'}
        
        if not EmailService.verify_otp(email, otp_code):
            return {'status': 'error', 'message': 'Invalid or expired verification code'}

        # Check if username exists
        if User.objects.filter(username=username).exists():
            return {'status': 'error', 'message': 'Username already exists'}

        # Check if email exists
        if User.objects.filter(email=email).exists():
            return {'status': 'error', 'message': 'Email is already registered'}

        # Create user
        user = User(
            username=username,
            email=email,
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
                'username': user.username,
                'email': user.email,
                'phone_number': user.phone_number,
                'country': user.country,
                'points': user.points,
                'is_admin': user.is_admin
            }
        }

    @staticmethod
    def login(username, password):
        """Login user (supports username or email)"""
        try:
            if '@' in username:
                user = User.objects.get(email=username)
            else:
                user = User.objects.get(username=username)
        except User.DoesNotExist:
            logger.info('AuthService.login failed - user not found: %s', username)
            return {'status': 'error', 'message': 'Invalid credentials'}

        if not user.check_password(password):
            logger.info('AuthService.login failed - bad password for user: %s', username)
            return {'status': 'error', 'message': 'Invalid credentials'}

        if user.is_banned:
            reason = user.ban_reason or 'مخالفة شروط الاستخدام'
            duration_text = ''
            if user.banned_until:
                # convert to local or simple string
                duration_text = f' حتى {user.banned_until.strftime("%Y-%m-%d")}'
            else:
                duration_text = ' بشكل دائم'
            return {'status': 'error', 'message': f'حسابك محظور{duration_text}. السبب: {reason}'}

        # Update last login
        user.last_login = datetime.now()
        user.save()

        # Generate token
        token = AuthService.generate_token(user.id)
        logger.info('AuthService.login success for user: %s (id=%s)', user.username, user.id)

        return {
            'status': 'success',
            'token': token,
            'user': {
                'id': user.id,
                'username': user.username,
                'email': user.email,
                'phone_number': user.phone_number,
                'country': user.country,
                'points': user.points,
                'is_admin': user.is_admin
            }
        }

    @staticmethod
    def google_login(id_token):
        """Login or Register user via Google OAuth/Firebase"""
        import urllib.request
        import json
        
        if not id_token:
            return {'status': 'error', 'message': 'ID Token is required'}
            
        try:
            # Verify the token via Google's official tokeninfo endpoint
            url = f"https://oauth2.googleapis.com/tokeninfo?id_token={id_token}"
            req = urllib.request.Request(url)
            with urllib.request.urlopen(req) as response:
                idinfo = json.loads(response.read().decode())
                
            email = idinfo.get('email')
            display_name = idinfo.get('name')
            avatar_url = idinfo.get('picture')
            
            if not email:
                return {'status': 'error', 'message': 'Email not provided by Google'}
        except Exception as e:
            logger.error(f"Google token verification failed: {e}")
            return {'status': 'error', 'message': 'Invalid Google token'}
        if not email:
            return {'status': 'error', 'message': 'Email is required from Google provider'}
            
        try:
            user = User.objects.get(email=email)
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
                try:
                    req_img = urllib.request.Request(avatar_url)
                    with urllib.request.urlopen(req_img) as resp:
                        from django.core.files.base import ContentFile
                        user.avatar.save(f"google_{user.id}.jpg", ContentFile(resp.read()), save=False)
                except Exception as e:
                    logger.error(f"Failed to download Google avatar: {e}")
                    
            user.save()
            logger.info('AuthService.google_login success for existing user: %s', email)
        except User.DoesNotExist:
            # Register new user
            # Ensure unique username
            base_username = display_name.replace(' ', '').lower() if display_name else email.split('@')[0]
            username = base_username
            counter = 1
            while User.objects.filter(username=username).exists():
                username = f"{base_username}{counter}"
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
                try:
                    req_img = urllib.request.Request(avatar_url)
                    with urllib.request.urlopen(req_img) as resp:
                        from django.core.files.base import ContentFile
                        user.avatar.save(f"google_{user.id}.jpg", ContentFile(resp.read()), save=False)
                        user.save()
                except Exception as e:
                    logger.error(f"Failed to download Google avatar: {e}")
                    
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
    def guest_mode():
        """Allow guest mode access"""
        return {
            'status': 'success',
            'mode': 'guest',
            'message': 'Guest mode enabled - read-only access'
        }

    @staticmethod
    def get_user_from_token(token):
        """Extract user from token (simple demo implementation)"""
        if not token or not token.startswith('demo-'):
            return None

        try:
            parts = token.split('-')
            if len(parts) >= 2:
                user_id = int(parts[1])
                user = User.objects.get(id=user_id)
                if user.is_banned:
                    from rest_framework.exceptions import AuthenticationFailed
                    reason = user.ban_reason or 'مخالفة شروط الاستخدام'
                    duration_text = ''
                    if user.banned_until:
                        duration_text = f' حتى {user.banned_until.strftime("%Y-%m-%d")}'
                    else:
                        duration_text = ' بشكل دائم'
                    msg = f'حسابك محظور{duration_text}. السبب: {reason}'
                    raise AuthenticationFailed({'status': 'error', 'message': msg})
                return user
        except (ValueError, User.DoesNotExist):
            return None

        return None
