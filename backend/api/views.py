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
        return user
    return None


# Health check
@api_view(['GET'])
def health_check(request):
    return Response({'status': 'ok', 'message': 'Nishan API is running'})


@api_view(['GET'])
def get_config(request):
    try:
        app_name = Setting.objects.filter(key='APP_NAME').first()
        app_status = Setting.objects.filter(key='APP_STATUS').first()
        support_whatsapp = Setting.objects.filter(key='SUPPORT_WHATSAPP').first()
        app_version = Setting.objects.filter(key='APP_VERSION').first()
        force_update = Setting.objects.filter(key='FORCE_UPDATE').first()
        play_store_url = Setting.objects.filter(key='PLAY_STORE_URL').first()
        
        return Response({
            'status': 'success',
            'app_name': app_name.value if app_name else 'Nishan App',
            'app_status': app_status.value if app_status else 'active',
            'support_whatsapp': support_whatsapp.value if support_whatsapp else '',
            'app_version': app_version.value if app_version else '1.0.0',
            'force_update': force_update.value.lower() == 'true' if force_update else False,
            'play_store_url': play_store_url.value if play_store_url else 'https://play.google.com/store/apps/details?id=com.nishan.app',
        })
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
        tb = traceback.format_exc()
        return Response(
            {'status': 'error', 'message': f'Server Debug Error: {str(e)}', 'traceback': tb},
            status=status.HTTP_500_INTERNAL_SERVER_ERROR
        )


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
        
        return Response(result)
    except Exception as e:
        tb = traceback.format_exc()
        return Response(
            {'status': 'error', 'message': f'Server Debug Error: {str(e)}', 'traceback': tb},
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
    # Include admin flag in response so frontend can distinguish admin users.
    try:
        user_obj = User.objects.filter(username=username).first()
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
            timestamp = int(time.time())
            safe_name = f"user_{user.id}_{timestamp}_{avatar_file.name}"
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
    
    points_delta = int(request.data.get('points_delta', 0) or 0)
    description = request.data.get('description', '')
    source = request.data.get('source', 'Other')

    # Security constraint: Non-admin users cannot directly inject positive points via API
    if points_delta > 0 and not user.is_admin:
        # Allow max +1 point if it's explicitly logged as an ad view reward, else reject
        if source == 'Ad' and points_delta <= 2:
            pass # Allowed for small ad rewards (max 2 points)
        else:
            logger.warning(f"SECURITY ALERT: User {user.username} (ID: {user.id}) attempted to tamper points by {points_delta}")
            return Response(
                {'status': 'error', 'message': 'غير مسموح بإضافة نقاط بهذه الطريقة'},
                status=status.HTTP_403_FORBIDDEN
            )

    # Allow deducting points (negative delta) or approved small delta
    if points_delta != 0:
        if points_delta < 0 and user.points < abs(points_delta):
            return Response(
                {'status': 'error', 'message': 'رصيد نقاطك غير كافٍ'},
                status=status.HTTP_400_BAD_REQUEST
            )
        user.points += points_delta
        user.save()
        
        # Log the transaction
        PointLedger.objects.create(
            user=user,
            amount=points_delta,
            source=source,
            description=description
        )

    serializer = UserSerializer(user)
    return Response(serializer.data)


# Games endpoints
@api_view(['GET'])
def get_games(request):
    # Optional filtering by category_id and sorting
    category_id = request.query_params.get('category_id') if hasattr(request, 'query_params') else request.GET.get('category_id')
    sort_by = request.query_params.get('sort') if hasattr(request, 'query_params') else request.GET.get('sort')
    
    from django.db.models import Prefetch
    from api.models import Package
    games_qs = Game.objects.filter(is_active=True).select_related('category').prefetch_related(
        Prefetch('packages', queryset=Package.objects.filter(is_active=True).order_by('sort_order', 'price'), to_attr='active_packages')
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

    games = games_qs
    serializer = GameSerializer(games, many=True, context={'request': request})
    return Response(serializer.data)


@api_view(['GET'])
def get_categories(request):
    cats = Category.objects.filter(is_active=True).order_by('sort_order', 'id')
    serializer = CategorySerializer(cats, many=True, context={'request': request})
    return Response(serializer.data)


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
    
    points = request.data.get('points', 1200)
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

@api_view(['GET', 'POST'])
@permission_classes([AllowAny])
def sync_prices_webhook(request):
    from django.core.management import call_command
    from django.http import JsonResponse
    import os

    secret = request.GET.get('secret') or request.data.get('secret')
    expected_secret = os.environ.get('SYNC_SECRET_KEY', 'nishan-secret-sync-12345')
    
    if secret != expected_secret:
        return JsonResponse({'status': 'error', 'message': 'Unauthorized'}, status=403)
        
    try:
        call_command('import_mega_services')
        return JsonResponse({'status': 'success', 'message': 'Prices and services synchronized successfully!'})
    except Exception as e:
        return JsonResponse({'status': 'error', 'message': str(e)}, status=500)


@api_view(['GET'])
@permission_classes([AllowAny])
def ironsource_webhook(request):
    """
    Server-to-Server (S2S) webhook for ironSource/Tapjoy Offerwall callbacks.
    When a user completes an offer, ironSource sends a GET request here.
    """
    user_id = request.GET.get('appUserId')
    rewards = request.GET.get('rewards')
    event_id = request.GET.get('eventId')
    signature = request.GET.get('signature')
    
    if not all([user_id, rewards, event_id, signature]):
        return Response({'status': 'error', 'message': 'Missing parameters'}, status=status.HTTP_400_BAD_REQUEST)
        
    # TODO: Verify the signature using the ironSource Secret Key:
    # md5(eventId + privateKey) == signature
    # (Will be implemented when the user provides the Secret Key)
    
    try:
        user = User.objects.get(id=user_id)
    except User.DoesNotExist:
        return Response({'status': 'error', 'message': 'User not found'}, status=status.HTTP_404_NOT_FOUND)
        
    # Prevent duplicate processing using OfferwallTransaction model
    from .models import OfferwallTransaction
    if OfferwallTransaction.objects.filter(event_id=event_id).exists():
        # Return 200 OK so ironSource knows it was received, even if duplicate
        return Response({'status': 'success', 'message': 'Already processed'}, status=status.HTTP_200_OK)
        
    try:
        amount = int(rewards)
        
        # Add points (tickets) to user
        user.tickets += amount
        user.save()
        
        # Record the transaction
        OfferwallTransaction.objects.create(
            user=user,
            event_id=event_id,
            amount=amount
        )
        
        logger.info(f"Offerwall reward: Added {amount} tickets to user {user.username} (Event: {event_id})")
        return Response({'status': 'success', 'message': 'Reward credited'}, status=status.HTTP_200_OK)
    except ValueError:
        return Response({'status': 'error', 'message': 'Invalid reward amount'}, status=status.HTTP_400_BAD_REQUEST)

import hashlib

@api_view(['GET'])
@permission_classes([AllowAny])
def timewall_webhook(request):
    """
    Server-to-Server (S2S) webhook for TimeWall callbacks.
    URL format: ?user_id=[USER_ID]&reward=[REWARD]&signature=[SIGNATURE]
    """
    user_id = request.GET.get('user_id')
    reward = request.GET.get('reward')
    signature = request.GET.get('signature')
    
    if not all([user_id, reward, signature]):
        return Response({'status': 'error', 'message': 'Missing parameters'}, status=status.HTTP_400_BAD_REQUEST)
        
    # Verify the signature using the TimeWall Secret Key
    secret_key = '6f72b70c7fd31e889fd6862be5f5f22f'
    raw_string = f"{user_id}{reward}{secret_key}"
    expected_hash = hashlib.sha256(raw_string.encode('utf-8')).hexdigest()
    
    if expected_hash != signature:
        return Response({'status': 'error', 'message': 'Invalid signature'}, status=status.HTTP_403_FORBIDDEN)
        
    try:
        user = User.objects.get(id=user_id)
    except User.DoesNotExist:
        return Response({'status': 'error', 'message': 'User not found'}, status=status.HTTP_404_NOT_FOUND)
        
    # Prevent duplicate processing using OfferwallTransaction model
    from .models import OfferwallTransaction
    import uuid
    
    # We generate a unique transaction ID for tracking, or use one if provided
    transaction_id = request.GET.get('transaction_id', str(uuid.uuid4()))
    
    # If a specific transaction ID was sent by TimeWall, check for duplicates
    if request.GET.get('transaction_id') and OfferwallTransaction.objects.filter(event_id=transaction_id).exists():
        return Response({'status': 'success', 'message': 'Already processed'}, status=status.HTTP_200_OK)
        
    try:
        # reward is the revenue in USD (e.g., 0.0637)
        # We multiply by our Conversion Rate (200) to get the number of tickets
        amount = int(float(reward) * 200)
        
        # Add tickets to user directly from Offerwall
        user.tickets += amount
        user.save()
        
        # Record the transaction
        OfferwallTransaction.objects.create(
            user=user,
            event_id=transaction_id,
            amount=amount
        )
        
        logger.info(f"TimeWall reward: Added {amount} tickets to user {user.username} (Event: {transaction_id})")
        return Response({'status': 'success', 'message': 'Reward credited'}, status=status.HTTP_200_OK)
    except ValueError:
        return Response({'status': 'error', 'message': 'Invalid reward amount'}, status=status.HTTP_400_BAD_REQUEST)


@api_view(['GET'])
@permission_classes([AllowAny])
def bitlabs_webhook(request):
    """
    Server-to-Server (S2S) webhook for BitLabs survey callbacks.
    URL format: ?user_id=[USER_ID]&reward=[USD_PAYOUT]&transaction_id=[TX_ID]&secret=[SECRET]&hash=[HASH]
    """
    user_id = request.GET.get('user_id')
    reward = request.GET.get('reward')
    secret = request.GET.get('secret')
    transaction_id = request.GET.get('transaction_id')
    
    if not all([user_id, reward, secret]):
        return Response({'status': 'error', 'message': 'Missing required parameters'}, status=status.HTTP_400_BAD_REQUEST)
        
    # Verify the secret token matches the BitLabs Server-to-Server Key
    expected_secret = '7fkWltK0sihNVqUqpgbkeszXs1TBfISt'
    if secret != expected_secret:
        return Response({'status': 'error', 'message': 'Invalid secret key'}, status=status.HTTP_403_FORBIDDEN)
        
    try:
        user = User.objects.get(id=user_id)
    except (User.DoesNotExist, ValueError):
        return Response({'status': 'error', 'message': 'User not found'}, status=status.HTTP_404_NOT_FOUND)
        
    # Prevent duplicate processing using OfferwallTransaction model
    from .models import OfferwallTransaction
    import uuid
    
    tx_id = transaction_id if transaction_id else str(uuid.uuid4())
    
    if transaction_id and OfferwallTransaction.objects.filter(event_id=tx_id).exists():
        return Response({'status': 'success', 'message': 'Already processed'}, status=status.HTTP_200_OK)
        
    try:
        # reward is the revenue in USD (e.g. 0.50)
        # We multiply by our Conversion Rate (200) to get the number of tickets
        amount = int(float(reward) * 200)
        
        # Add tickets to user directly from BitLabs
        user.tickets += amount
        user.save()
        
        # Record the transaction
        OfferwallTransaction.objects.create(
            user=user,
            event_id=tx_id,
            amount=amount
        )
        
        logger.info(f"BitLabs reward: Added {amount} tickets to user {user.username} (Event: {tx_id})")
        return Response({'status': 'success', 'message': 'Reward credited'}, status=status.HTTP_200_OK)
    except ValueError:
        return Response({'status': 'error', 'message': 'Invalid reward amount'}, status=status.HTTP_400_BAD_REQUEST)
