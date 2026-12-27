from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework import status
from .models import User, Game, Transaction, Category, PointLedger, SupportTicket, SupportMessage
from .serializers import UserSerializer, GameSerializer, TransactionSerializer, CategorySerializer, PointLedgerSerializer
from .services.auth_service import AuthService
from .services.topup_service import TopupService
from .services.rewards_service import RewardsService
from .models import Setting
from django.conf import settings
import os
import time
import logging

logger = logging.getLogger(__name__)


def _validate_image_upload(uploaded_file, max_mb=5):
    """Validate uploaded image extension, size, and actual image header via Pillow."""
    if not uploaded_file:
        return None, None
    allowed_exts = {'.jpg', '.jpeg', '.png', '.webp', '.gif'}
    ext = os.path.splitext(os.path.basename(uploaded_file.name or ''))[1].lower()
    if ext not in allowed_exts:
        return None, 'نوع الملف غير مسموح به. يُسمح فقط بالصور (JPG, PNG, WEBP, GIF).'
    if uploaded_file.size > max_mb * 1024 * 1024:
        return None, f'حجم الصورة كبير جداً. الحد الأقصى {max_mb} ميجابايت.'
    try:
        from PIL import Image
        img = Image.open(uploaded_file)
        img.verify()
        uploaded_file.seek(0)
    except Exception:
        return None, 'الملف المرفوع ليس صورة صالحة.'
    return ext, None


def get_user_from_request(request):
    """Extract user from Authorization header"""
    auth_header = request.headers.get('Authorization', '')
    if auth_header.startswith('Bearer '):
        token = auth_header[7:]
        user = AuthService.get_user_from_token(token)
        if user:
            from django.utils import timezone
            now = timezone.now()
            # Update last_active at most once every 60 seconds
            if not user.last_active or (now - user.last_active).total_seconds() > 60:
                user.last_active = now
                user.save(update_fields=['last_active'])
                # Track daily login
                from api.models import UserLoginLog
                UserLoginLog.objects.get_or_create(user=user, login_date=now.date())
                
            # Automatically capture country if it's missing, even on auto-login
            if not user.country:
                try:
                    _trigger_country_capture(request, user.username)
                except Exception:
                    pass
                    
        return user
    return None


# Health check
@api_view(['GET'])
def health_check(request):
    return Response({'status': 'ok', 'message': 'Nishan API is running'})


@api_view(['GET'])
def get_config(request):
    try:
        from django.core.cache import cache
        from .cache_utils import get_config_version
        from .services.rewards_service import RewardsService

        cache_key = f"api_config_v{get_config_version()}"
        cached_payload = cache.get(cache_key)
        if cached_payload is not None:
            return Response(cached_payload)

        keys = ['APP_NAME', 'APP_STATUS', 'SUPPORT_WHATSAPP', 'APP_VERSION', 'FORCE_UPDATE', 'PLAY_STORE_URL']
        vals = {s.key: s.value for s in Setting.objects.filter(key__in=keys)}
        payload = {
            'status': 'success',
            'app_name': vals.get('APP_NAME') or 'Nishan App',
            'app_status': vals.get('APP_STATUS') or 'active',
            'support_whatsapp': vals.get('SUPPORT_WHATSAPP') or '',
            'app_version': vals.get('APP_VERSION') or '1.0.0',
            'force_update': str(vals.get('FORCE_UPDATE', '')).lower() == 'true',
            'play_store_url': vals.get('PLAY_STORE_URL') or 'https://play.google.com/store/apps/details?id=com.nishan.official',
            'points_per_usd': RewardsService.get_points_per_usd(),
        }
        cache.set(cache_key, payload, timeout=60)
        return Response(payload)
    except Exception as e:
        return Response({'status': 'error', 'message': str(e)}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


# Auth endpoints
import traceback

@api_view(['POST'])
def send_otp(request):
    try:
        email = request.data.get('email')
        if not email:
            return Response(
                {'status': 'error', 'message': 'Email required'},
                status=status.HTTP_400_BAD_REQUEST
            )
        from .services.email_service import EmailService
        result = EmailService.send_otp(email)
        return Response(result)
    except Exception as e:
        logger.exception("send_otp error: %s", e)
        return Response(
            {'status': 'error', 'message': 'تعذر إرسال رمز التحقق حالياً، يرجى المحاولة لاحقاً.'},
            status=status.HTTP_500_INTERNAL_SERVER_ERROR
        )

import threading
import requests

def _trigger_country_capture(request, username):
    """Helper to fetch and update user country based on IP."""
    try:
        user = User.objects.filter(username=username).first()
        if not user or user.country:
            return
            
        # Try to use the country passed in the request if available
        country_from_req = request.data.get('country')
        if country_from_req:
            user.country = country_from_req
            user.save(update_fields=['country'])
            return

        ip = request.META.get('HTTP_CF_CONNECTING_IP')
        if not ip:
            ip = request.META.get('HTTP_X_FORWARDED_FOR')
            if ip:
                ip = ip.split(',')[0].strip()
            else:
                ip = request.META.get('HTTP_X_REAL_IP')
                if not ip:
                    ip = request.META.get('REMOTE_ADDR')
                    
        if not ip or ip == '127.0.0.1' or ip.startswith('192.168.') or ip.startswith('10.'):
            # For debugging: save the local IP to see what Nginx is sending
            user.country = f"IP: {ip}"
            user.save(update_fields=['country'])
            return
            
        resp = requests.get(f'http://ip-api.com/json/{ip}?fields=country,status,message', timeout=3)
        if resp.status_code == 200:
            data = resp.json()
            if data.get('status') == 'success':
                country_name = data.get('country')
                if country_name:
                    user.country = country_name
                    user.save(update_fields=['country'])
            else:
                # API returned an error (e.g. reserved IP, rate limit)
                pass
    except Exception as e:
        pass


@api_view(['POST'])
def register(request):
    try:
        username = request.data.get('username')
        password = request.data.get('password')
        email = request.data.get('email', '')
        otp_code = request.data.get('otp_code')

        if not username or not password or not email or not otp_code:
            return Response(
                {'status': 'error', 'message': 'Username, password, email, and verification code are required'},
                status=status.HTTP_400_BAD_REQUEST
            )

        result = AuthService.register(
            username=username,
            password=password,
            email=email,
            otp_code=otp_code
        )
        
        if result['status'] == 'error':
            return Response(result, status=status.HTTP_400_BAD_REQUEST)
            
        # Asynchronously capture country if not set
        actual_username = (result.get('user') or {}).get('username') or username
        _trigger_country_capture(request, actual_username)
        
        return Response(result)
    except Exception as e:
        logger.exception("register error: %s", e)
        return Response(
            {'status': 'error', 'message': 'تعذر إنشاء الحساب حالياً، يرجى المحاولة لاحقاً.'},
            status=status.HTTP_500_INTERNAL_SERVER_ERROR
        )


@api_view(['POST'])
def login(request):
    username = request.data.get('username')
    password = request.data.get('password')

    if not username or not password:
        return Response(
            {'status': 'error', 'message': 'Username and password required'},
            status=status.HTTP_400_BAD_REQUEST
        )

    result = AuthService.login(username, password)
    
    if result['status'] == 'error':
        return Response(result, status=status.HTTP_401_UNAUTHORIZED)
        
    actual_username = (result.get('user') or {}).get('username') or username
    # Asynchronously capture country if not set
    _trigger_country_capture(request, actual_username)
    
    # Include admin flag in response so frontend can distinguish admin users.
    try:
        user_obj = User.objects.filter(username__iexact=actual_username).first()
        # Prefer Django's is_staff when available; fall back to custom is_admin field.
        is_admin_flag = False
        if user_obj is not None:
            is_admin_flag = getattr(user_obj, 'is_staff', None)
            if is_admin_flag is None:
                is_admin_flag = getattr(user_obj, 'is_admin', False)
    except Exception:
        is_admin_flag = False

    # Attach boolean flag to the response
    try:
        result['is_admin'] = bool(is_admin_flag)
    except Exception:
        result['is_admin'] = False

    return Response(result)


@api_view(['POST'])
def guest_mode(request):
    result = AuthService.guest_mode()
    return Response(result)


@api_view(['POST'])
def google_auth(request):
    id_token = request.data.get('idToken')
    
    if not id_token:
        return Response(
            {'status': 'error', 'message': 'idToken is required from Google'},
            status=status.HTTP_400_BAD_REQUEST
        )
        
    result = AuthService.google_login(id_token)
    if result['status'] == 'error':
        return Response(result, status=status.HTTP_401_UNAUTHORIZED)
    actual_username = (result.get('user') or {}).get('username')
    if actual_username:
        _trigger_country_capture(request, actual_username)
    result['is_admin'] = bool((result.get('user') or {}).get('is_admin', False))
    return Response(result)


# User endpoints
@api_view(['GET', 'PUT'])
def get_profile(request):
    user = get_user_from_request(request)

    if not user:
        return Response(
            {'status': 'error', 'message': 'Unauthorized'},
            status=status.HTTP_401_UNAUTHORIZED
        )

    # Handle profile update via PUT (name/email and optional avatar file)
    if request.method == 'PUT':
        name = request.data.get('name')
        email = request.data.get('email')
        phone_number = request.data.get('phone_number')
        country = request.data.get('country')

        # Basic username uniqueness check
        if name and User.objects.exclude(id=user.id).filter(username=name).exists():
            return Response({'status': 'error', 'message': 'Username already taken'}, status=status.HTTP_400_BAD_REQUEST)

        if name:
            user.username = name
        if email is not None:
            user.email = email
        if phone_number is not None:
            user.phone_number = phone_number
        if country is not None:
            user.country = country

        # Handle avatar file if provided (accepts 'avatar' or 'image')
        avatar_file = None
        if hasattr(request, 'FILES'):
            avatar_file = request.FILES.get('avatar') or request.FILES.get('image')

        if avatar_file:
            ext, upload_err = _validate_image_upload(avatar_file, max_mb=5)
            if upload_err:
                return Response({'status': 'error', 'message': upload_err}, status=status.HTTP_400_BAD_REQUEST)
            timestamp = int(time.time())
            safe_name = f"user_{user.id}_{timestamp}{ext}"
            try:
                # save to User.avatar using Django storage
                user.avatar.save(safe_name, avatar_file, save=False)
            except Exception:
                # fallback: write file manually to media/avatars and set name
                avatars_dir = os.path.join(settings.MEDIA_ROOT, 'avatars')
                os.makedirs(avatars_dir, exist_ok=True)
                save_path = os.path.join(avatars_dir, safe_name)
                with open(save_path, 'wb+') as dest:
                    for chunk in avatar_file.chunks():
                        dest.write(chunk)
                user.avatar.name = os.path.join('avatars', safe_name).replace('\\', '/')

        user.save()

        serializer = UserSerializer(user, context={'request': request})
        return Response(serializer.data)

    # Default: GET - return user profile
    serializer = UserSerializer(user, context={'request': request})
    return Response(serializer.data)


@api_view(['POST'])
def update_user(request):
    user = get_user_from_request(request)
    
    if not user:
        return Response(
            {'status': 'error', 'message': 'Unauthorized'},
            status=status.HTTP_401_UNAUTHORIZED
        )
    
    from django.db import transaction as db_transaction

    points_delta = int(request.data.get('points_delta', 0) or 0)
    description = request.data.get('description', '')
    source = request.data.get('source', 'Other')

    # Security constraint: Non-admin users cannot directly inject positive points via update_user
    # (Legacy Google Play IAP receipt verification only accepts non-empty real Play purchase IDs)
    if points_delta > 0 and not user.is_admin:
        if source == 'Google Play' and points_delta in (1000,):
            has_valid_id = (
                isinstance(description, str)
                and 'ID: ' in description
                and 'ID: null' not in description
                and 'ID: None' not in description
                and len(description.split('ID: ', 1)[-1].strip(') ')) >= 6
            )
            if not has_valid_id:
                logger.warning(f"SECURITY ALERT: Invalid Google Play ID tamper attempt by {user.username} ({user.id})")
                return Response(
                    {'status': 'error', 'message': 'معرّف عملية الشراء غير صالح'},
                    status=status.HTTP_403_FORBIDDEN
                )
        else:
            logger.warning(f"SECURITY ALERT: User {user.username} (ID: {user.id}) attempted to inject points ({points_delta}, {source})")
            return Response(
                {'status': 'error', 'message': 'غير مسموح بإضافة نقاط بهذه الطريقة'},
                status=status.HTTP_403_FORBIDDEN
            )

    with db_transaction.atomic():
        locked_user = User.objects.select_for_update().get(id=user.id)

        if points_delta > 0 and source == 'Google Play':
            if PointLedger.objects.filter(user=locked_user, source='Google Play', description=description).exists():
                serializer = UserSerializer(locked_user)
                return Response(serializer.data)

        if points_delta != 0:
            if points_delta < 0 and locked_user.points < abs(points_delta):
                return Response(
                    {'status': 'error', 'message': 'رصيد نقاطك غير كافٍ'},
                    status=status.HTTP_400_BAD_REQUEST
                )
            locked_user.points += points_delta
            locked_user.save(update_fields=['points'])

            PointLedger.objects.create(
                user=locked_user,
                amount=points_delta,
                source=source,
                description=description
            )

    serializer = UserSerializer(locked_user)
    return Response(serializer.data)


# Games endpoints
@api_view(['GET'])
def get_games(request):
    from django.core.cache import cache
    from django.db.models import Prefetch
    from api.models import Package
    from .cache_utils import get_catalog_version

    # Optional filtering by category_id and sorting
    category_id = request.query_params.get('category_id') if hasattr(request, 'query_params') else request.GET.get('category_id')
    sort_by = request.query_params.get('sort') if hasattr(request, 'query_params') else request.GET.get('sort')
    host_key = f"{request.scheme}_{request.get_host()}"
    cache_key = f"api_games_v{get_catalog_version()}_{host_key}_{category_id}_{sort_by}"
    cached_data = cache.get(cache_key)
    if cached_data is not None:
        return Response(cached_data)

    games_qs = Game.objects.filter(is_active=True).select_related('category').prefetch_related(
        Prefetch('packages', queryset=Package.objects.filter(is_active=True).select_related('game').order_by('sort_order', 'price'), to_attr='active_packages')
    )
    if category_id:
        try:
            if str(category_id).lower() == 'none' or str(category_id) == '0':
                games_qs = games_qs.filter(category__isnull=True)
            else:
                games_qs = games_qs.filter(category__id=category_id)
        except Exception:
            pass

    if sort_by == 'newest':
        games_qs = games_qs.order_by('-created_at')
    elif sort_by == 'alpha':
        games_qs = games_qs.order_by('name')
    elif sort_by == 'usage':
        games_qs = games_qs.order_by('-usage_count')

    serializer = GameSerializer(games_qs, many=True, context={'request': request})
    data = list(serializer.data)
    cache.set(cache_key, data, timeout=60)
    return Response(data)


@api_view(['GET'])
def get_categories(request):
    from django.core.cache import cache
    from .cache_utils import get_catalog_version

    host_key = f"{request.scheme}_{request.get_host()}"
    cache_key = f"api_cats_v{get_catalog_version()}_{host_key}"
    cached_data = cache.get(cache_key)
    if cached_data is not None:
        return Response(cached_data)

    cats = Category.objects.filter(is_active=True).order_by('sort_order', 'id')
    serializer = CategorySerializer(cats, many=True, context={'request': request})
    data = list(serializer.data)
    cache.set(cache_key, data, timeout=60)
    return Response(data)


# Transactions endpoints
@api_view(['GET'])
def get_transactions(request):
    user = get_user_from_request(request)
    
    if not user:
        return Response(
            {'status': 'error', 'message': 'Unauthorized'},
            status=status.HTTP_401_UNAUTHORIZED
        )
    
    transactions = TopupService.get_user_transactions(user)
    serializer = TransactionSerializer(transactions, many=True)
    return Response(serializer.data)


@api_view(['GET'])
def get_transaction_status(request, tx_id):
    user = get_user_from_request(request)
    if not user:
        return Response(
            {'status': 'error', 'message': 'Unauthorized'},
            status=status.HTTP_401_UNAUTHORIZED
        )

    try:
        tx = Transaction.objects.select_related('game').get(id=tx_id, user=user)
    except Transaction.DoesNotExist:
        return Response(
            {'status': 'error', 'message': 'Transaction not found'},
            status=status.HTTP_404_NOT_FOUND
        )

    if tx.status == 'Pending':
        synced = TopupService.sync_transaction(tx.id)
        if synced:
            tx = synced

    user.refresh_from_db(fields=['points'])
    serializer = TransactionSerializer(tx)
    return Response({
        'status': 'success',
        'transaction': serializer.data,
        'new_points': user.points,
    })


@api_view(['GET'])
def get_point_transactions(request):
    user = get_user_from_request(request)
    
    if not user:
        return Response(
            {'status': 'error', 'message': 'Unauthorized'},
            status=status.HTTP_401_UNAUTHORIZED
        )
    
    ledgers = PointLedger.objects.filter(user=user).order_by('-created_at')
    serializer = PointLedgerSerializer(ledgers, many=True)
    return Response(serializer.data)

@api_view(['POST'])
def create_transaction(request):
    user = get_user_from_request(request)
    
    if not user:
        return Response(
            {'status': 'error', 'message': 'Unauthorized'},
            status=status.HTTP_401_UNAUTHORIZED
        )
    
    game_id = request.data.get('game_id')
    package_id = request.data.get('package_id')
    player_identifier = request.data.get('player_identifier', '')
    amount = request.data.get('amount', 0)
    
    if not game_id or not amount:
        return Response(
            {'status': 'error', 'message': 'game_id and amount required'},
            status=status.HTTP_400_BAD_REQUEST
        )
    
    try:
        amount = float(amount)
    except ValueError:
        return Response(
            {'status': 'error', 'message': 'Invalid amount'},
            status=status.HTTP_400_BAD_REQUEST
        )
    
    result = TopupService.create_topup(user, game_id, player_identifier, amount, package_id=package_id)
    
    if result['status'] == 'error':
        return Response(result, status=status.HTTP_400_BAD_REQUEST)
    
    return Response(result)


# Rewards endpoints
@api_view(['GET'])
def ad_config(request):
    return Response({'status': 'success', 'unity_config': RewardsService.get_unity_config()})


@api_view(['GET'])
def rewards_hub_status(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)

    return Response(RewardsService.get_rewards_hub_status(user))


@api_view(['GET'])
def weekly_leaderboard(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)

    from .services.leaderboard_service import LeaderboardService
    return Response(LeaderboardService.get_leaderboard_payload(user))


@api_view(['POST'])
def start_game_session(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)

    game_key = request.data.get('game_key', '')
    ip = RewardsService.extract_client_ip(request)
    result = RewardsService.start_game_session(user, game_key, client_ip=ip)
    if result.get('status') == 'error':
        return Response(result, status=status.HTTP_400_BAD_REQUEST)
    return Response(result)


@api_view(['POST'])
def record_game_win(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)

    session_token = request.data.get('session_token', '')
    score = request.data.get('score', 0)
    won = bool(request.data.get('won', True))
    draw = bool(request.data.get('draw', False))
    ip = RewardsService.extract_client_ip(request)
    result = RewardsService.record_game_win(
        user,
        session_token=session_token,
        score=score,
        won=won,
        draw=draw,
        client_ip=ip,
    )
    if result.get('status') == 'error':
        return Response(result, status=status.HTTP_400_BAD_REQUEST)
    return Response(result)

@api_view(['POST'])
def claim_game_session(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)

    session_token = request.data.get('session_token', '')
    score = request.data.get('score', 0)
    won = request.data.get('won', True)
    ip = RewardsService.extract_client_ip(request)
    result = RewardsService.claim_game_session_reward(
        user,
        session_token=session_token,
        score=score,
        won=won,
        client_ip=ip,
    )
    if result.get('status') == 'error':
        return Response(result, status=status.HTTP_400_BAD_REQUEST)
    return Response(result)

@api_view(['POST'])
def claim_daily_20_bonus(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)

    result = RewardsService.claim_daily_20_bonus(user)
    if result.get('status') == 'error':
        return Response(result, status=status.HTTP_400_BAD_REQUEST)
    return Response(result)

@api_view(['POST'])
def track_interstitial_ad(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)

    return Response(RewardsService.record_interstitial_ad(user))

@api_view(['GET'])
def tickets_status(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
    
    result = RewardsService.get_tickets_status(user)
    return Response(result)

@api_view(['POST'])
def claim_ticket(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
    
    result = RewardsService.claim_ticket_ad(user)
    if result.get('status') == 'error':
        return Response(result, status=status.HTTP_400_BAD_REQUEST)
    return Response(result)

@api_view(['POST'])
def claim_bonus_tickets(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
    
    result = RewardsService.claim_bonus_tickets(user, amount=10)
    if result.get('status') == 'error':
        return Response(result, status=status.HTTP_400_BAD_REQUEST)
    return Response(result)

@api_view(['POST'])
def play_game(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
    
    game_name = request.data.get('game_name', 'Unknown Game')
    points = request.data.get('points')
    result = RewardsService.play_game(user, game_name, points=points)
    if result.get('status') == 'error':
        return Response(result, status=status.HTTP_400_BAD_REQUEST)
    return Response(result)

@api_view(['POST'])
def claim_streak(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
    
    is_weekly_box = request.data.get('is_weekly_box', False)
    result = RewardsService.claim_streak(user, is_weekly_box=is_weekly_box)
    if result.get('status') == 'error':
        return Response(result, status=status.HTTP_400_BAD_REQUEST)
    return Response(result)

@api_view(['POST'])
def convert_points(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
    
    points = request.data.get('points', RewardsService.get_points_per_usd())
    try:
        points = int(points)
    except ValueError:
        return Response({'status': 'error', 'message': 'Invalid points value'}, status=status.HTTP_400_BAD_REQUEST)
    
    result = RewardsService.convert_points_to_balance(user, points)
    if result.get('status') == 'error':
        return Response(result, status=status.HTTP_400_BAD_REQUEST)
    return Response(result)


@api_view(['PUT'])
def change_password(request):
    user = get_user_from_request(request)

    if not user:
        return Response(
            {'status': 'error', 'message': 'Unauthorized'},
            status=status.HTTP_401_UNAUTHORIZED
        )

    old_password = request.data.get('old_password') or request.data.get('oldPassword') or request.data.get('current_password')
    new_password = request.data.get('new_password') or request.data.get('newPassword') or request.data.get('password')

    if not old_password or not new_password:
        return Response({'status': 'error', 'message': 'Old and new passwords required'}, status=status.HTTP_400_BAD_REQUEST)

    if not user.check_password(old_password):
        return Response({'status': 'error', 'message': 'Current password is incorrect'}, status=status.HTTP_400_BAD_REQUEST)

    user.set_password(new_password)
    user.save()

    return Response({'status': 'success', 'message': 'Password changed'})

@api_view(['DELETE'])
def delete_account(request):
    user = get_user_from_request(request)
    
    if not user:
        return Response(
            {'status': 'error', 'message': 'Unauthorized'},
            status=status.HTTP_401_UNAUTHORIZED
        )
    
    try:
        user.delete()
        return Response({'status': 'success', 'message': 'Account deleted successfully'})
    except Exception as e:
        return Response({'status': 'error', 'message': str(e)}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


# Debug endpoint (admin only)
@api_view(['GET'])
def debug_state(request):
    user = get_user_from_request(request)
    
    if not user or not user.is_admin:
        return Response(
            {'status': 'error', 'message': 'Admin access required'},
            status=status.HTTP_403_FORBIDDEN
        )
    
    from datetime import date
    today = date.today()
    
    state = {
        'total_users': User.objects.count(),
        'total_games': Game.objects.count(),
        'total_transactions': Transaction.objects.count(),
        'today_transactions': Transaction.objects.filter(created_at__date=today).count(),
        'completed_transactions': Transaction.objects.filter(status='Completed').count(),
        'failed_transactions': Transaction.objects.filter(status='Failed').count(),
        'total_balance': sum([u.balance for u in User.objects.all()]),
        'total_points': sum([u.points for u in User.objects.all()]),
    }
    
    return Response(state)

# Support Endpoints
@api_view(['GET'])
def support_tickets_list(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
    
    tickets = SupportTicket.objects.filter(user=user).order_by('-created_at')
    
    data = []
    for ticket in tickets:
        msgs = ticket.messages.all().order_by('created_at')
        last_msg = msgs.last()
        data.append({
            'id': ticket.id,
            'subject': ticket.subject,
            'ticket_type': ticket.ticket_type,
            'status': ticket.status,
            'created_at': ticket.created_at.isoformat(),
            'last_message': last_msg.message if (last_msg and last_msg.message) else 'لا توجد رسائل',
            'last_message_time': last_msg.created_at.isoformat() if last_msg else ticket.created_at.isoformat(),
            'unread_count': 0 # Optional enhancement
        })
        
    return Response({'status': 'success', 'tickets': data})


from django.http import JsonResponse
@api_view(['GET'])
def debug_mega_center(request, order_id):
    """Admin-only endpoint to debug Mega Center raw response"""
    user = get_user_from_request(request)
    if not (user and user.is_admin) and not (request.user.is_authenticated and request.user.is_superuser):
        return JsonResponse({'status': 'error', 'message': 'Forbidden'}, status=403)
        
    try:
        from api.services.mega_center_service import MegaCenterService
        username, api_key, mock_mode = MegaCenterService._get_credentials()
        payload = {
            'request': 'orderstatus',
            'id': order_id
        }
        response = MegaCenterService._post_rest(payload, username, api_key, timeout=15)
        return JsonResponse({
            'status_code': response.status_code,
            'raw_text': response.text,
            'parsed': MegaCenterService.check_order_status(order_id)
        })
    except Exception as e:
        return JsonResponse({'error': str(e)}, status=500)

@api_view(['GET'])
def debug_txs(request):
    """Admin-only endpoint to inspect recent transactions and their provider responses"""
    user = get_user_from_request(request)
    if not (user and user.is_admin) and not (request.user.is_authenticated and request.user.is_superuser):
        return JsonResponse({'status': 'error', 'message': 'Forbidden'}, status=403)
    
    txs = Transaction.objects.all().order_by('-created_at')[:10]
    data = []
    for tx in txs:
        data.append({
            'id': tx.id,
            'status': tx.status,
            'provider_response': tx.provider_response,
            'created_at': tx.created_at.isoformat()
        })
    return JsonResponse({'transactions': data})

@api_view(['POST'])
def apply_promo_code(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
        
    code_text = request.data.get('code', '').strip()
    if not code_text:
        return Response({'status': 'error', 'message': 'يرجى إدخال كود الهدية/الإحالة'}, status=status.HTTP_400_BAD_REQUEST)
        
    # Check if user already used ANY promo code
    from .models import PromoCode, PromoCodeUsage
    if PromoCodeUsage.objects.filter(user=user).exists():
        return Response({'status': 'error', 'message': 'عذراً، لقد قمت باستخدام كود مسبقاً. يُسمح بكود واحد لكل حساب.'}, status=status.HTTP_400_BAD_REQUEST)
        
    try:
        promo = PromoCode.objects.get(code__iexact=code_text)
    except PromoCode.DoesNotExist:
        return Response({'status': 'error', 'message': 'الكود المدخل غير صحيح'}, status=status.HTTP_400_BAD_REQUEST)
        
    if not promo.is_valid:
        return Response({'status': 'error', 'message': 'هذا الكود غير فعال أو منتهي الصلاحية'}, status=status.HTTP_400_BAD_REQUEST)
        
    # Apply promo
    promo.current_uses += 1
    promo.save()
    
    PromoCodeUsage.objects.create(promo_code=promo, user=user)
    
    if promo.reward_points > 0:
        user.points += promo.reward_points
        user.save()
        
        # Add to ledger
        from .models import PointLedger
        PointLedger.objects.create(
            user=user,
            amount=promo.reward_points,
            source='Gift',
            description=f'استخدام كود هدية/إحالة: {promo.code}'
        )
        
    if promo.advertiser_user and promo.advertiser_reward > 0:
        adv_user = promo.advertiser_user
        adv_user.points += promo.advertiser_reward
        adv_user.save()
        
        from .models import PointLedger
        PointLedger.objects.create(
            user=adv_user,
            amount=promo.advertiser_reward,
            source='Referral',
            description=f'مكافأة إحالة من الكود: {promo.code}'
        )
        
        # Send Notification
        from dashboard.models import Notification
        notif = Notification.objects.create(
            title='مكافأة إحالة جديدة! 🎉',
            body=f'لقد حصلت على {promo.advertiser_reward} نقطة لأن أحد المستخدمين قام باستخدام كودك ({promo.code}).',
            target_user=adv_user,
            notification_type='system'
        )
        from dashboard.firebase_service import send_push_notification
        if adv_user.fcm_token:
            send_push_notification(adv_user.fcm_token, notif.title, notif.body, {'type': 'system'})
        
    return Response({
        'status': 'success',
        'message': f'تم تفعيل الكود بنجاح! حصلت على {promo.reward_points} نقطة.',
        'new_points': user.points
    })

@api_view(['POST'])
def support_create_ticket(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
    
    subject = request.data.get('subject', 'تذكرة دعم فني')
    ticket_type = request.data.get('ticket_type', 'Complaint')
    
    if not subject:
        return Response({'status': 'error', 'message': 'عنوان التذكرة مطلوب'}, status=status.HTTP_400_BAD_REQUEST)
        
    ticket = SupportTicket.objects.create(
        user=user,
        subject=subject,
        ticket_type=ticket_type,
        status='Open'
    )
    
    # Auto-reply
    SupportMessage.objects.create(
        ticket=ticket,
        message='مرحباً بك! استلمنا تذكرتك بنجاح، سيتم التواصل معك قريباً من قبل فريق الدعم الفني.',
        is_admin_reply=True
    )

    return Response({
        'status': 'success',
        'ticket_id': ticket.id,
        'subject': ticket.subject,
        'ticket_type': ticket.ticket_type,
        'ticket_status': ticket.status,
        'created_at': ticket.created_at.isoformat()
    })

@api_view(['GET'])
def support_chat(request, ticket_id):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
    
    is_admin = getattr(user, 'is_admin', False) or getattr(user, 'is_staff', False)
    try:
        if is_admin:
            ticket = SupportTicket.objects.get(id=ticket_id)
        else:
            ticket = SupportTicket.objects.get(id=ticket_id, user=user)
    except SupportTicket.DoesNotExist:
        return Response({'status': 'error', 'message': 'تذكرة غير موجودة'}, status=status.HTTP_404_NOT_FOUND)
        
    messages = ticket.messages.all().order_by('created_at')
    
    data = []
    for msg in messages:
        data.append({
            'id': msg.id,
            'message': msg.message,
            'image': request.build_absolute_uri(msg.image.url) if msg.image else None,
            'is_admin_reply': msg.is_admin_reply,
            'is_system': False,
            'created_at': msg.created_at.isoformat()
        })
        
    if ticket.status == 'Closed':
        data.append({
            'id': f'closed_{ticket.id}',
            'message': 'تم إغلاق هذه التذكرة. أرسل رسالة جديدة لإعادة فتح التذكرة.',
            'image': None,
            'is_admin_reply': True,
            'is_system': True,
            'created_at': ticket.updated_at.isoformat()
        })
            
    return Response({
        'status': 'success', 
        'ticket_status': ticket.status, 
        'subject': ticket.subject,
        'ticket_type': ticket.ticket_type,
        'messages': data
    })

@api_view(['POST'])
def support_send(request, ticket_id):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
    
    is_admin = getattr(user, 'is_admin', False) or getattr(user, 'is_staff', False)
    try:
        if is_admin:
            ticket = SupportTicket.objects.get(id=ticket_id)
        else:
            ticket = SupportTicket.objects.get(id=ticket_id, user=user)
    except SupportTicket.DoesNotExist:
        return Response({'status': 'error', 'message': 'تذكرة غير موجودة'}, status=status.HTTP_404_NOT_FOUND)
    
    message_text = request.data.get('message', '')
    image_file = None
    if hasattr(request, 'FILES'):
        image_file = request.FILES.get('image')
    
    if not message_text and not image_file:
        return Response({'status': 'error', 'message': 'Message or image required'}, status=status.HTTP_400_BAD_REQUEST)

    if image_file:
        ext, upload_err = _validate_image_upload(image_file, max_mb=5)
        if upload_err:
            return Response({'status': 'error', 'message': upload_err}, status=status.HTTP_400_BAD_REQUEST)
        image_file.name = f"support_{ticket.id}_{int(time.time())}{ext}"
    
    msg = SupportMessage.objects.create(
        ticket=ticket,
        message=message_text,
        image=image_file,
        is_admin_reply=is_admin
    )
    
    if ticket.status == 'Closed':
        ticket.status = 'Open'
        ticket.save()
        
    return Response({
        'status': 'success',
        'message_id': msg.id,
        'image_url': request.build_absolute_uri(msg.image.url) if msg.image else None
    })

@api_view(['POST'])
def support_close(request, ticket_id):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error'}, status=status.HTTP_401_UNAUTHORIZED)
        
    is_admin = getattr(user, 'is_admin', False) or getattr(user, 'is_staff', False)
    try:
        if is_admin:
            ticket = SupportTicket.objects.get(id=ticket_id)
        else:
            ticket = SupportTicket.objects.get(id=ticket_id, user=user)
        ticket.status = 'Closed'
        ticket.save()
        return Response({'status': 'success'})
    except SupportTicket.DoesNotExist:
        return Response({'status': 'error', 'message': 'تذكرة غير موجودة'}, status=status.HTTP_404_NOT_FOUND)

@api_view(['DELETE'])
def support_delete(request, ticket_id):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error'}, status=status.HTTP_401_UNAUTHORIZED)
        
    try:
        ticket = SupportTicket.objects.get(id=ticket_id, user=user)
        ticket.delete()
        return Response({'status': 'success'})
    except SupportTicket.DoesNotExist:
        return Response({'status': 'error', 'message': 'تذكرة غير موجودة'}, status=status.HTTP_404_NOT_FOUND)

from dashboard.models import Notification

@api_view(['GET'])
def get_notifications(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error'}, status=status.HTTP_401_UNAUTHORIZED)
        
    notifications = Notification.objects.filter(target_user=user).order_by('-created_at')
    
    data = []
    for notif in notifications:
        data.append({
            'id': notif.id,
            'title': notif.title,
            'body': notif.body,
            'type': notif.notification_type,
            'related_id': notif.related_id,
            'is_read': notif.is_read,
            'created_at': notif.created_at.isoformat()
        })
        
    return Response({
        'status': 'success',
        'notifications': data
    })

@api_view(['POST'])
def mark_notification_read(request, notification_id):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error'}, status=status.HTTP_401_UNAUTHORIZED)
        
    try:
        notif = Notification.objects.get(id=notification_id, target_user=user)
        notif.is_read = True
        notif.save()
        return Response({'status': 'success'})
    except Notification.DoesNotExist:
        return Response({'status': 'error'}, status=status.HTTP_404_NOT_FOUND)

@api_view(['DELETE'])
def delete_notification(request, notification_id):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error'}, status=status.HTTP_401_UNAUTHORIZED)
        
    try:
        notif = Notification.objects.get(id=notification_id, target_user=user)
        notif.delete()
        return Response({'status': 'success'})
    except Notification.DoesNotExist:
        return Response({'status': 'error'}, status=status.HTTP_404_NOT_FOUND)

@api_view(['POST'])
def update_fcm_token(request):
    user = get_user_from_request(request)
    if not user:
        return Response({'status': 'error', 'message': 'Unauthorized'}, status=status.HTTP_401_UNAUTHORIZED)
        
    fcm_token = request.data.get('fcm_token')
    if fcm_token is not None:
        if fcm_token == '':
            user.fcm_token = None
        else:
            from .models import User
            # Clear this token from any other users to prevent cross-notifications
            User.objects.filter(fcm_token=fcm_token).exclude(id=user.id).update(fcm_token=None)
            user.fcm_token = fcm_token
            
        user.save()
        return Response({'status': 'success'})
    return Response({'status': 'error', 'message': 'Token missing'}, status=status.HTTP_400_BAD_REQUEST)

@api_view(['POST'])
@permission_classes([AllowAny])
def sync_prices_webhook(request):
    from django.core.management import call_command
    from django.http import JsonResponse
    import hmac

    secret = str(request.headers.get('X-Sync-Secret') or request.data.get('secret') or '')
    expected_secret = str(os.environ.get('SYNC_SECRET_KEY') or getattr(settings, 'CONFIG', {}).get('SYNC_SECRET_KEY') or '')

    if not expected_secret or not secret or not hmac.compare_digest(secret, expected_secret):
        return JsonResponse({'status': 'error', 'message': 'Unauthorized'}, status=403)

    try:
        call_command('import_mega_services')
        return JsonResponse({'status': 'success', 'message': 'Prices and services synchronized successfully!'})
    except Exception as e:
        logger.error(f"sync_prices_webhook failed: {e}")
        return JsonResponse({'status': 'error', 'message': 'Sync failed'}, status=500)


@api_view(['GET'])
@permission_classes([AllowAny])
def ironsource_webhook(request):
    """
    Server-to-Server (S2S) webhook for ironSource/Tapjoy Offerwall callbacks.
    Fails closed unless IRONSOURCE_PRIVATE_KEY is configured and the signature matches.
    """
    import hashlib
    import hmac
    from django.db import transaction as db_transaction
    from .models import OfferwallTransaction

    user_id = request.GET.get('appUserId')
    rewards = request.GET.get('rewards')
    event_id = request.GET.get('eventId')
    signature = request.GET.get('signature')

    if not all([user_id, rewards, event_id, signature]):
        return Response({'status': 'error', 'message': 'Missing parameters'}, status=status.HTTP_400_BAD_REQUEST)

    private_key = (
        os.environ.get('IRONSOURCE_PRIVATE_KEY')
        or getattr(settings, 'CONFIG', {}).get('IRONSOURCE_PRIVATE_KEY')
        or ''
    )
    if not private_key:
        setting_obj = Setting.objects.filter(key='IRONSOURCE_PRIVATE_KEY').first()
        private_key = setting_obj.value.strip() if setting_obj and setting_obj.value else ''

    # Fail closed if private key is missing or still placeholder
    if not private_key or private_key == 'REPLACE_ME_LATER':
        logger.warning("Blocked ironSource webhook call because IRONSOURCE_PRIVATE_KEY is not configured")
        return Response({'status': 'error', 'message': 'Webhook not configured'}, status=status.HTTP_503_SERVICE_UNAVAILABLE)

    timestamp = request.GET.get('timestamp', '')
    sig_string = f"{timestamp}{event_id}{user_id}{rewards}{private_key}"
    # ironSource S2S protocol requires MD5 digest (not used for password hashing)
    expected_signature = hashlib.md5(sig_string.encode('utf-8'), usedforsecurity=False).hexdigest()

    if not hmac.compare_digest(str(signature).lower(), expected_signature.lower()):
        return Response({'status': 'error', 'message': 'Invalid signature'}, status=status.HTTP_403_FORBIDDEN)

    try:
        amount = int(rewards)
        if amount <= 0 or amount > 10000:
            return Response({'status': 'error', 'message': 'Invalid reward amount'}, status=status.HTTP_400_BAD_REQUEST)
    except ValueError:
        return Response({'status': 'error', 'message': 'Invalid reward amount'}, status=status.HTTP_400_BAD_REQUEST)

    with db_transaction.atomic():
        if OfferwallTransaction.objects.filter(event_id=event_id).exists():
            return Response({'status': 'success', 'message': 'Already processed'}, status=status.HTTP_200_OK)
        try:
            user = User.objects.select_for_update().get(id=user_id)
        except (User.DoesNotExist, ValueError):
            return Response({'status': 'error', 'message': 'User not found'}, status=status.HTTP_404_NOT_FOUND)

        user.tickets += amount
        user.save(update_fields=['tickets'])
        OfferwallTransaction.objects.create(user=user, event_id=event_id, amount=amount)

    logger.info(f"Offerwall reward: Added {amount} tickets to user {user.username} (Event: {event_id})")
    return Response({'status': 'success', 'message': 'Reward credited'}, status=status.HTTP_200_OK)

