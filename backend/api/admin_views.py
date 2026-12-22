import json
from rest_framework.decorators import api_view
from rest_framework.response import Response
from django.db.models import Sum, Count, Q
from django.utils import timezone
from datetime import timedelta
from .models import User, Game, Transaction, Category, PointLedger, SupportTicket, SupportMessage, Package, AdView, Setting
from dashboard.models import Notification
from dashboard.firebase_service import send_push_notification
from .views import get_user_from_request
from dashboard.views import serialize_datetime

def is_admin(request):
    user = get_user_from_request(request)
    if user and user.is_admin:
        return user
    return None

@api_view(['GET'])
def admin_stats(request):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    now = timezone.now()
    filter_val = request.GET.get('timeframe', 'today')
    start_date = None
    end_date = None
    
    if filter_val == 'all_time':
        time_label = "كل الأوقات"
    elif filter_val == 'last_hour':
        start_date = now - timedelta(hours=1)
        time_label = "آخر ساعة"
    elif filter_val == 'last_week':
        start_date = now - timedelta(days=7)
        time_label = "آخر أسبوع"
    elif filter_val == 'last_month':
        start_date = now - timedelta(days=30)
        time_label = "آخر 30 يوم"
    else: # today
        start_date = now.replace(hour=0, minute=0, second=0, microsecond=0)
        time_label = "اليوم"
        
    def filter_kwargs(prefix='created_at'):
        if start_date and end_date and filter_val != 'all_time':
            return {f"{prefix}__range": (start_date, end_date)}
        elif start_date:
            return {f"{prefix}__gte": start_date}
        return {}

    date_kw = filter_kwargs('created_at')
    view_kw = filter_kwargs('viewed_at')
    
    # 1. Live Bar (always live, ignoring timeframe except for what's already calculated)
    now_5m = now - timedelta(minutes=5)
    live_active_users = User.objects.filter(last_login__gte=now_5m).count() # or last_active if available
    live_processing_orders = Transaction.objects.filter(status='Pending').count()
    successful_orders = Transaction.objects.filter(status='Completed', **date_kw).count()
    failed_orders = Transaction.objects.filter(status='Failed', **date_kw).count()
    
    # 2. KPIs
    kpi_points_earned = PointLedger.objects.filter(amount__gt=0, **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    kpi_points_spent_raw = PointLedger.objects.filter(amount__lt=0, **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    kpi_points_spent = abs(kpi_points_spent_raw)
    kpi_new_users = User.objects.filter(**date_kw).count()
    total_purchases = PointLedger.objects.filter(source='Purchase', **date_kw).count()
    total_ad_views = AdView.objects.filter(**view_kw).count()
    
    # 3. Lists
    top_games_qs = Transaction.objects.filter(status='Completed', game__isnull=False, **date_kw).values('game__name').annotate(total=Count('id')).order_by('-total')[:5]
    top_games_stats = [{'game__name': g['game__name'], 'total': g['total']} for g in top_games_qs]
    
    top_packages_qs = Transaction.objects.filter(status='Completed', **date_kw).exclude(package_name='').exclude(package_name__isnull=True).values('package_name').annotate(total=Count('id')).order_by('-total')[:5]
    top_packages = [{'package_name': p['package_name'], 'total': p['total']} for p in top_packages_qs]
    
    top_spenders_qs = PointLedger.objects.filter(amount__lt=0, **date_kw).values('user__username').annotate(spent=Sum('amount')).order_by('spent')[:5]
    top_spenders = [{'username': u['user__username'], 'spent': abs(u['spent'])} for u in top_spenders_qs]
    
    # Minigames real logic
    raw_minigames = PointLedger.objects.filter(source='Game', **date_kw).values('description').annotate(total_plays=Count('id'), period_points=Sum('amount'))
    name_mapping = {'Lucky Wheel': 'عجلة الحظ', 'Scratch Card': 'بطاقة الخدش', 'Champions Challenge': 'تحدي الأبطال', 'تيك تاك تو': 'X vs O'}
    merged_stats = {}
    for mg in raw_minigames:
        desc = mg['description'].replace('مكافأة لعبة: ', '').strip()
        clean_name = name_mapping.get(desc, desc)
        if clean_name not in merged_stats:
            merged_stats[clean_name] = {'total_plays': 0, 'period_points': 0}
        merged_stats[clean_name]['total_plays'] += mg['total_plays']
        merged_stats[clean_name]['period_points'] += (mg['period_points'] or 0)
        
    minigames_stats = [{'clean_name': k, 'total_plays': v['total_plays'], 'today_points': v['period_points']} for k, v in merged_stats.items()]
    minigames_stats.sort(key=lambda x: x['total_plays'], reverse=True)
    
    # 4. Analytics
    top_game_detailed = None
    top_game_row = Transaction.objects.filter(status='Completed', game__isnull=False, **date_kw).values('game__name').annotate(total_orders=Count('id'), total_spent=Sum('amount'), users_count=Count('user', distinct=True)).order_by('-total_orders').first()
    if top_game_row:
        top_game_detailed = {
            'game__name': top_game_row['game__name'],
            'total_orders': top_game_row['total_orders'],
            'users_count': top_game_row['users_count'],
            'total_spent': top_game_row['total_spent'] or 0
        }
        
    purchase_points = PointLedger.objects.filter(amount__gt=0, source='Purchase', **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    ad_points = PointLedger.objects.filter(amount__gt=0, source='Ad', **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    daily_reward_points = PointLedger.objects.filter(amount__gt=0, source='DailyReward', **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    
    rewarded_ads = AdView.objects.filter(ad_type='Rewarded', **view_kw).count()
    interstitial_ads = AdView.objects.filter(ad_type='Interstitial', **view_kw).count()
    multiplier_ads = AdView.objects.filter(ad_type='Multiplier', **view_kw).count()
    
    return Response({
        'status': 'success',
        # Live Bar
        'live_active_users': live_active_users,
        'live_processing_orders': live_processing_orders,
        'successful_orders': successful_orders,
        'failed_orders': failed_orders,
        'live_server_health': 'مستقر 100%',
        # KPIs
        'time_label': time_label,
        'kpi_points_earned': kpi_points_earned,
        'kpi_points_spent': kpi_points_spent,
        'kpi_new_users': kpi_new_users,
        'total_purchases': total_purchases,
        'total_ad_views': total_ad_views,
        # Lists
        'top_games_stats': top_games_stats,
        'top_packages': top_packages,
        'top_spenders': top_spenders,
        'minigames_stats': minigames_stats,
        # Analytics
        'top_game_detailed': top_game_detailed,
        'purchase_points': purchase_points,
        'ad_points': ad_points,
        'daily_reward_points': daily_reward_points,
        'rewarded_ads': rewarded_ads,
        'interstitial_ads': interstitial_ads,
        'multiplier_ads': multiplier_ads,
    })

@api_view(['GET'])
def admin_users(request):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    query = request.GET.get('q', '').strip()
    if query:
        users = User.objects.filter(Q(username__icontains=query) | Q(account_id__icontains=query), is_admin=False).order_by('-created_at')[:50]
    else:
        users = User.objects.filter(is_admin=False).order_by('-created_at')[:50]
        
    results = []
    for u in users:
        results.append({
            'id': u.id,
            'account_id': u.account_id if u.account_id else str(u.id),
            'username': u.username,
            'email': u.email or 'لا يوجد',
            'points': u.points,
            'balance': float(u.balance),
            'is_banned': u.is_banned,
            'created_at': serialize_datetime(u.created_at)
        })
    return Response({'status': 'success', 'users': results})

@api_view(['POST'])
def admin_user_action(request, target_user_id):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    try:
        target = User.objects.get(id=target_user_id)
        action = request.data.get('action')
        
        if action == 'add_points':
            points = int(request.data.get('points', 0))
            reason = request.data.get('reason', 'إضافة نقاط من الإدارة')
            if points > 0:
                target.points += points
                target.save()
                PointLedger.objects.create(user=target, amount=points, source='Admin', description=reason)
                return Response({'status': 'success', 'message': f'تمت إضافة {points} نقطة بنجاح.'})
        
        elif action == 'deduct_points':
            points = int(request.data.get('points', 0))
            reason = request.data.get('reason', 'خصم نقاط من الإدارة')
            if points > 0 and target.points >= points:
                target.points -= points
                target.save()
                PointLedger.objects.create(user=target, amount=-points, source='Admin', description=reason)
                return Response({'status': 'success', 'message': f'تم خصم {points} نقطة بنجاح.'})
            else:
                return Response({'status': 'error', 'message': 'نقاط غير كافية أو قيمة خاطئة.'})
                
        elif action == 'ban':
            reason = request.data.get('reason', 'مخالفة الشروط')
            target.is_banned = True
            target.ban_reason = reason
            target.save()
            return Response({'status': 'success', 'message': 'تم حظر المستخدم.'})
            
        elif action == 'unban':
            target.is_banned = False
            target.banned_until = None
            target.save()
            return Response({'status': 'success', 'message': 'تم فك الحظر.'})
            
    except User.DoesNotExist:
        return Response({'status': 'error', 'message': 'المستخدم غير موجود'})
        
    return Response({'status': 'error', 'message': 'إجراء غير معروف'})

@api_view(['GET'])
def admin_games(request):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    games = Game.objects.select_related('category').all().order_by('-created_at')
    categories = Category.objects.all().order_by('sort_order')
    packages = Package.objects.select_related('game').all().order_by('game__name', 'price')
    
    return Response({
        'status': 'success',
        'games': [{
            'id': g.id, 'name': g.name, 'category_id': g.category_id,
            'input_type': g.input_type,
            'icon_url': g.icon_path.url if g.icon_path else None
        } for g in games],
        'categories': [{
            'id': c.id, 'name': c.name, 'is_active': c.is_active, 'sort_order': c.sort_order
        } for c in categories],
        'packages': [{
            'id': p.id, 'name': p.name, 'game_id': p.game_id, 'price': p.price, 'note': p.note,
            'image_url': p.image.url if getattr(p, 'image', None) else None
        } for p in packages]
    })

@api_view(['POST'])
def admin_games_save(request):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    item_type = request.data.get('type') # 'game', 'category', 'package'
    action = request.data.get('action') # 'add', 'edit', 'delete'
    item_id = request.data.get('id')
    
    if item_type == 'game':
        if action == 'delete':
            Game.objects.filter(id=item_id).delete()
            from .cache_utils import bump_catalog_version
            bump_catalog_version()
            return Response({'status': 'success'})
        elif action in ['add', 'edit']:
            name = request.data.get('name')
            cat_id = request.data.get('category_id')
            in_type = request.data.get('input_type', 'id')
            cat = Category.objects.filter(id=cat_id).first() if cat_id else None
            
            if action == 'add':
                Game.objects.create(id=item_id, name=name, category=cat, input_type=in_type)
            else:
                Game.objects.filter(id=item_id).update(name=name, category=cat, input_type=in_type)
            from .cache_utils import bump_catalog_version
            bump_catalog_version()
            return Response({'status': 'success'})
            
    elif item_type == 'package':
        if action == 'delete':
            Package.objects.filter(id=item_id).delete()
            from .cache_utils import bump_catalog_version
            bump_catalog_version()
            return Response({'status': 'success'})
        elif action in ['add', 'edit']:
            name = request.data.get('name')
            game_id = request.data.get('game_id')
            price = request.data.get('price')
            note = request.data.get('note', '')
            game = Game.objects.filter(id=game_id).first()
            if not game: return Response({'status': 'error'})
            
            if action == 'add':
                Package.objects.create(name=name, game=game, price=price, note=note)
            else:
                Package.objects.filter(id=item_id).update(name=name, game=game, price=price, note=note)
            from .cache_utils import bump_catalog_version
            bump_catalog_version()
            return Response({'status': 'success'})
            
    elif item_type == 'category':
        if action == 'delete':
            Category.objects.filter(id=item_id).delete()
            from .cache_utils import bump_catalog_version
            bump_catalog_version()
            return Response({'status': 'success'})
        elif action in ['add', 'edit']:
            name = request.data.get('name')
            sort_order = request.data.get('sort_order', 0)
            is_active = str(request.data.get('is_active', 'true')).lower() == 'true'
            
            if action == 'add':
                Category.objects.create(name=name, sort_order=sort_order, is_active=is_active)
            else:
                Category.objects.filter(id=item_id).update(name=name, sort_order=sort_order, is_active=is_active)
            from .cache_utils import bump_catalog_version
            bump_catalog_version()
            return Response({'status': 'success'})
            
    return Response({'status': 'error', 'message': 'Invalid action'})

@api_view(['POST'])
def admin_notify(request):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    title = request.data.get('title')
    body = request.data.get('body')
    
    if not title or not body:
        return Response({'status': 'error', 'message': 'Title and body required'})
        
    users = User.objects.filter(is_admin=False)
    notifs = [Notification(title=title, body=body, target_user=u, notification_type='system') for u in users]
    Notification.objects.bulk_create(notifs)
    
    for u in users:
        if u.fcm_token:
            send_push_notification(u.fcm_token, title, body, {'type': 'system'})
            
    return Response({'status': 'success', 'message': f'تم إرسال الإشعار لـ {users.count()} مستخدم'})

@api_view(['GET'])
def admin_financials(request):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    ledgers = PointLedger.objects.select_related('user').all().order_by('-created_at')[:100]
    data = [{
        'id': l.id,
        'user': l.user.username,
        'amount': l.amount,
        'source': l.source,
        'description': l.description,
        'created_at': serialize_datetime(l.created_at)
    } for l in ledgers]
    return Response({'status': 'success', 'ledgers': data})

@api_view(['GET'])
def admin_ads(request):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    views = AdView.objects.select_related('user').all().order_by('-viewed_at')[:100]
    data = [{
        'id': v.id,
        'user': v.user.username,
        'ad_type': v.ad_type,
        'viewed_at': v.viewed_at.strftime("%Y-%m-%d")
    } for v in views]
    return Response({'status': 'success', 'ads': data})

@api_view(['GET', 'POST'])
def admin_support(request):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    if request.method == 'GET':
        tickets = SupportTicket.objects.select_related('user').all().order_by('-created_at')
        data = [{
            'id': t.id,
            'user': t.user.username,
            'subject': t.subject,
            'status': t.status,
            'created_at': serialize_datetime(t.created_at)
        } for t in tickets]
        return Response({'status': 'success', 'tickets': data})
        
    elif request.method == 'POST':
        action = request.data.get('action')
        ticket_id = request.data.get('ticket_id')
        ticket = SupportTicket.objects.filter(id=ticket_id).first()
        if not ticket: return Response({'status': 'error', 'message': 'Ticket not found'})
        
        if action == 'close':
            ticket.status = 'Closed'
            ticket.save()
            return Response({'status': 'success', 'message': 'تم إغلاق التذكرة'})
            
        elif action == 'reply':
            message = request.data.get('message')
            SupportMessage.objects.create(ticket=ticket, sender=user, message=message, is_admin_reply=True)
            ticket.status = 'Answered'
            ticket.save()
            return Response({'status': 'success', 'message': 'تم إرسال الرد'})

@api_view(['GET', 'POST'])
def admin_settings(request):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    if request.method == 'GET':
        settings = Setting.objects.all()
        data = {s.key: s.value for s in settings}
        return Response({'status': 'success', 'settings': data})
        
    elif request.method == 'POST':
        key = request.data.get('key')
        value = request.data.get('value')
        Setting.objects.update_or_create(key=key, defaults={'value': value})
        from .cache_utils import bump_config_version
        bump_config_version()
        return Response({'status': 'success', 'message': 'تم تحديث الإعداد'})

@api_view(['GET'])
def admin_orders(request):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    status_filter = request.GET.get('status', 'all')
    search_query = request.GET.get('q', '').strip()
    timeframe = request.GET.get('timeframe', 'all_time')
    game_filter = request.GET.get('game', 'all')
    
    orders_qs = Transaction.objects.select_related('user', 'game').order_by('-created_at')
    
    # 1. Status Filter
    if status_filter != 'all':
        db_status_map = {'pending': 'Pending', 'completed': 'Completed', 'rejected': 'Failed'}
        if status_filter in db_status_map:
            orders_qs = orders_qs.filter(status=db_status_map[status_filter])
        else:
            orders_qs = orders_qs.filter(status=status_filter)
            
    # 2. Timeframe Filter
    now = timezone.now()
    if timeframe == 'today':
        start_date = now.replace(hour=0, minute=0, second=0, microsecond=0)
        orders_qs = orders_qs.filter(created_at__gte=start_date)
    elif timeframe == 'last_hour':
        start_date = now - timedelta(hours=1)
        orders_qs = orders_qs.filter(created_at__gte=start_date)
    elif timeframe == 'last_week':
        start_date = now - timedelta(days=7)
        orders_qs = orders_qs.filter(created_at__gte=start_date)
    elif timeframe == 'last_month':
        start_date = now - timedelta(days=30)
        orders_qs = orders_qs.filter(created_at__gte=start_date)
        
    # 3. Game Filter
    if game_filter != 'all' and game_filter:
        orders_qs = orders_qs.filter(game__name=game_filter)
            
    # 4. Search Filter
    if search_query:
        orders_qs = orders_qs.filter(
            Q(user__username__icontains=search_query) | 
            Q(player_identifier__icontains=search_query) |
            Q(game__name__icontains=search_query)
        )
        
    total_count = orders_qs.count()
    
    # Get list of unique games that have transactions for the filter dropdown
    raw_games = Transaction.objects.exclude(game__isnull=True).values_list('game__name', flat=True)
    unique_games = list(set(raw_games))
        
    orders_list = list(orders_qs[:100]) # Limit to top 100 for performance

    # Sync pending Mega Center orders (up to 10 per request so admin view stays fresh and fast)
    from .services.topup_service import TopupService
    synced_count = 0
    for idx, tx in enumerate(orders_list):
        if tx.status == 'Pending' and synced_count < 10:
            synced = TopupService.sync_transaction(tx.id)
            if synced:
                orders_list[idx] = synced
            synced_count += 1

    data = []
    for tx in orders_list:
        data.append({
            'id': tx.id,
            'user': {
                'id': tx.user.id,
                'username': tx.user.username,
                'avatar_url': request.build_absolute_uri(tx.user.avatar.url) if tx.user.avatar else None,
            },
            'gameName': tx.game.name if tx.game else 'لعبة غير معروفة',
            'gameIcon': request.build_absolute_uri(tx.game.icon_path.url) if tx.game and getattr(tx.game, 'icon_path', None) else None,
            'playerId': tx.player_identifier,
            'packageName': tx.package_name or '---',
            'pricePoints': int(tx.amount),
            'status': 'rejected' if tx.status == 'Failed' else 'completed' if tx.status == 'Completed' else 'pending',
            'timestamp': tx.created_at.isoformat(),
            'deliveryCode': tx.delivery_code,
        })
        
    return Response({
        'status': 'success', 
        'orders': data, 
        'total_count': total_count,
        'available_games': unique_games
    })

@api_view(['POST'])
def admin_order_action(request, order_id):
    user = is_admin(request)
    if not user: return Response({'status': 'error', 'message': 'Unauthorized'}, status=403)
    
    try:
        tx = Transaction.objects.get(id=order_id)
        action = request.data.get('action') # 'accept' or 'reject'
        reason = request.data.get('reason', '')
        delivery_code = request.data.get('deliveryCode', '')
        
        if tx.status != 'Pending':
            return Response({'status': 'error', 'message': 'لا يمكن تعديل طلب غير معلق'})
            
        if action == 'accept':
            tx.status = 'Completed'
            tx.delivery_code = delivery_code
            tx.save()
            
            from dashboard.firebase_service import update_transaction_status_in_firestore, send_push_notification
            update_transaction_status_in_firestore(tx.id, tx.status, tx.delivery_code)
            
            if tx.user.fcm_token:
                send_push_notification(
                    tx.user.fcm_token,
                    "اكتمل طلبك! 🎉",
                    f"تم تنفيذ طلب الشحن الخاص بك للعبة {tx.game.name if tx.game else ''} بنجاح."
                )
            from dashboard.models import Notification
            Notification.objects.create(
                target_user=tx.user,
                title="اكتمل طلبك! 🎉",
                body=f"تم تنفيذ طلب الشحن الخاص بك للعبة {tx.game.name if tx.game else ''} بنجاح.",
                notification_type='transaction'
            )
            
            return Response({'status': 'success', 'message': 'تم اكتمال الطلب بنجاح'})
            
        elif action == 'reject':
            tx.status = 'Failed'
            tx.delivery_code = reason
            tx.save()
            
            tx.user.points += int(tx.amount)
            tx.user.save()
            
            PointLedger.objects.create(
                user=tx.user,
                amount=int(tx.amount),
                source='Admin',
                description=f"استرجاع نقاط لرفض طلب: {reason}"
            )
            
            from dashboard.firebase_service import update_transaction_status_in_firestore, send_push_notification
            update_transaction_status_in_firestore(tx.id, tx.status, tx.delivery_code)
            
            if tx.user.fcm_token:
                send_push_notification(
                    tx.user.fcm_token,
                    "تم رفض طلبك ❌",
                    f"تم رفض طلب الشحن وإرجاع {tx.amount} نقطة لرصيدك. السبب: {reason}"
                )
            
            from dashboard.models import Notification
            Notification.objects.create(
                target_user=tx.user,
                title="تم رفض طلبك ❌",
                body=f"تم رفض طلب الشحن وإرجاع {tx.amount} نقطة لرصيدك. السبب: {reason}",
                notification_type='transaction'
            )
            
            return Response({'status': 'success', 'message': 'تم رفض الطلب واسترجاع النقاط'})
            
    except Transaction.DoesNotExist:
        return Response({'status': 'error', 'message': 'الطلب غير موجود'})
        
    return Response({'status': 'error', 'message': 'إجراء غير معروف'})