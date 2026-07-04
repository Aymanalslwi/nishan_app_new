import os
import re

views_path = 'backend/dashboard/views.py'
with open(views_path, 'r', encoding='utf-8') as f:
    content = f.read()

new_views = """
@admin_required
def users_list(request):
    users_qs = User.objects.annotate(
        total_purchases=Count('transactions', filter=Q(transactions__status='Completed', transactions__amount__gt=0), distinct=True),
        total_spent=Coalesce(Sum('point_ledgers__amount', filter=Q(point_ledgers__amount__lt=0)), Value(0)),
        total_ads=Count('ad_views', distinct=True),
        total_logins=Count('login_logs', distinct=True)
    ).order_by('-created_at')[:300]
    
    users_list = []
    for u in users_qs:
        users_list.append({
            'id': u.id,
            'username': u.username,
            'avatar': u.avatar.url if u.avatar else None,
            'email': u.email or '',
            'balance': float(u.balance),
            'points': int(u.points),
            'is_admin': bool(u.is_admin),
            'is_verified': bool(u.is_verified),
            'is_banned': bool(u.is_banned),
            'created_at': serialize_datetime(u.created_at),
            'total_purchases': u.total_purchases,
            'total_spent': abs(u.total_spent),
            'total_ads': u.total_ads,
            'total_logins': u.total_logins,
        })
    import json
    return render(request, 'dashboard/users.html', {'users_json': json.dumps(users_list), 'active_tab': 'users'})

@admin_required
def transactions_list(request):
    transactions_list = []
    for tx in Transaction.objects.select_related('user', 'game').order_by('-created_at')[:300]:
        transactions_list.append({
            'id': tx.id,
            'user_id': tx.user.id,
            'username': tx.user.username,
            'user_avatar': tx.user.avatar.url if getattr(tx.user, 'avatar', None) else None,
            'player_identifier': tx.player_identifier or '',
            'game_name': tx.game.name if tx.game else 'Unknown',
            'game_image': tx.game.image.url if getattr(tx.game, 'image', None) else None,
            'amount': float(tx.amount),
            'package_name': tx.package_name or '',
            'status': tx.status,
            'created_at': serialize_datetime(tx.created_at)
        })
    import json
    return render(request, 'dashboard/transactions.html', {'transactions_json': json.dumps(transactions_list), 'active_tab': 'transactions'})

@admin_required
def notifications_admin(request):
    notifications_list = []
    for n in Notification.objects.select_related('target_user').order_by('-created_at')[:200]:
        notifications_list.append({
            'id': n.id,
            'title': n.title,
            'body': n.body,
            'target_user': n.target_user.username if n.target_user else 'الجميع',
            'type': n.get_notification_type_display(),
            'is_read': bool(n.is_read),
            'created_at': serialize_datetime(n.created_at)
        })
    import json
    return render(request, 'dashboard/notifications.html', {'notifications_json': json.dumps(notifications_list), 'active_tab': 'notifications'})

@admin_required
def settings_view(request):
    standard_keys = ['APP_NAME', 'APP_STATUS', 'ZAINCASH_API_KEY', 'TWILIO_SMS_KEY']
    for key in standard_keys:
        if not Setting.objects.filter(key=key).exists():
            Setting.objects.create(key=key, value='Nishan App' if key=='APP_NAME' else ('active' if key=='APP_STATUS' else ''))

    settings_dict = {}
    for s in Setting.objects.all():
        settings_dict[s.key] = s.value
    import json
    return render(request, 'dashboard/settings.html', {'settings_json': json.dumps(settings_dict), 'active_tab': 'settings'})

@admin_required
def feedback_view(request):
    import json
    feedbacks_list = []
    for f in Feedback.objects.select_related('user').order_by('-created_at')[:200]:
        feedbacks_list.append({
            'id': f.id,
            'username': f.user.username,
            'type': f.type,
            'content': f.content,
            'is_resolved': bool(f.is_resolved),
            'created_at': serialize_datetime(f.created_at)
        })
    return render(request, 'dashboard/feedback.html', {'feedbacks_json': json.dumps(feedbacks_list), 'active_tab': 'feedback'})
"""

if 'def users_list(' not in content:
    with open(views_path, 'a', encoding='utf-8') as f:
        f.write(new_views)
    print("Successfully added new views.")
else:
    print("Views already exist.")
