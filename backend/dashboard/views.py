from django.shortcuts import render, redirect, get_object_or_404
from django.db.models import Sum, Count, Q, Value
from django.db.models.functions import Coalesce
from django.utils import timezone
from django.contrib import messages
from django.http import HttpResponse, JsonResponse
import csv
import json

from api.models import User, Transaction, Game, Category, Package, Setting, PointLedger, SupportTicket, SupportMessage, AdView
from .models import PromoCode, Feedback, Notification
from functools import wraps

def trigger_promotion_notification(promo):
    if not promo.is_active:
        return
        
    from api.models import User
    from dashboard.models import Notification
    from dashboard.firebase_service import send_push_notification
    import threading
    
    title = f"عرض جديد: {promo.name} 🎁"
    
    if promo.target_type == 'all':
        body = f"تم تفعيل خصم بقيمة {promo.discount_percent}% على كافة الباقات والخدمات! سارع بالطلب الآن."
    elif promo.target_type == 'price_range':
        body = f"خصم مميز بقيمة {promo.discount_percent}% على الباقات التي يتراوح سعرها بين {promo.min_price} و {promo.max_price} نقطة!"
    elif promo.target_type == 'category':
        cats = ", ".join([c.name for c in promo.categories.all()])
        body = f"خصم بقيمة {promo.discount_percent}% على الخدمات في قسم: {cats}!"
    elif promo.target_type == 'game':
        games = ", ".join([g.name for g in promo.games.all()])
        body = f"عرض خاص! خصم {promo.discount_percent}% على باقات: {games}."
    elif promo.target_type == 'package':
        pkgs = ", ".join([p.name for p in promo.packages.all()])
        body = f"عرض محدود! خصم بقيمة {promo.discount_percent}% على باقة: {pkgs}."
    else:
        body = f"تم تفعيل عرض ترويجي جديد بخصم بقيمة {promo.discount_percent}%!"

    users = list(User.objects.filter(is_admin=False))
    if not users:
        return

    notifs = [
        Notification(
            title=title, 
            body=body, 
            target_user=u, 
            notification_type='system'
        ) for u in users
    ]
    Notification.objects.bulk_create(notifs)
    
    def send_push():
        for u in users:
            if u.fcm_token:
                try:
                    send_push_notification(
                        u.fcm_token, 
                        title, 
                        body, 
                        {
                            'type': 'promotion', 
                            'promo_id': str(promo.id),
                            'target_type': promo.target_type
                        }
                    )
                except Exception:
                    pass
                    
    threading.Thread(target=send_push, daemon=True).start()


def save_inline_promotion(target_type, target_instance, promo_active, name, discount_percent_str, duration_val_str, duration_unit, package_ids=None):
    from api.models import Promotion
    from django.utils import timezone
    from datetime import timedelta
    
    def to_eng_digits(v):
        if not v:
            return 0
        cleaned = "".join(['0123456789'[ord(c) - 1632] if 1632 <= ord(c) <= 1641 else c for c in str(v)])
        try:
            return int(cleaned)
        except ValueError:
            return 0

    if promo_active != 'true':
        from django.core.cache import cache
        cache.delete('active_promotions_list')
        if target_type == 'package':
            Promotion.objects.filter(target_type='package', packages=target_instance).delete()
        elif target_type == 'game':
            Promotion.objects.filter(target_type='game', games=target_instance).delete()
            Promotion.objects.filter(target_type='package', packages__game=target_instance).delete()
        return

    discount_percent = to_eng_digits(discount_percent_str)
    duration_val = to_eng_digits(duration_val_str)
    
    if not name or discount_percent <= 0 or duration_val <= 0:
        return

    now = timezone.now()
    if duration_unit == 'hours':
        end_date = now + timedelta(hours=duration_val)
    else:
        end_date = now + timedelta(days=duration_val)

    if target_type == 'package':
        promo = Promotion.objects.filter(target_type='package', packages=target_instance).first()
        if not promo:
            promo = Promotion.objects.create(
                name=name,
                discount_percent=discount_percent,
                target_type='package',
                start_date=now,
                end_date=end_date,
                is_active=True
            )
            promo.packages.set([target_instance])
        else:
            promo.name = name
            promo.discount_percent = discount_percent
            promo.start_date = now
            promo.end_date = end_date
            promo.is_active = True
            promo.save()
            
    elif target_type == 'game':
        from django.core.cache import cache
        cache.delete('active_promotions_list')
        if package_ids:
            Promotion.objects.filter(target_type='game', games=target_instance).delete()
            Promotion.objects.filter(target_type='package', packages__game=target_instance).delete()
            
            promo = Promotion.objects.create(
                name=name,
                discount_percent=discount_percent,
                target_type='package',
                start_date=now,
                end_date=end_date,
                is_active=True
            )
            promo.packages.set(package_ids)
        else:
            Promotion.objects.filter(target_type='package', packages__game=target_instance).delete()
            
            promo = Promotion.objects.filter(target_type='game', games=target_instance).first()
            if not promo:
                promo = Promotion.objects.create(
                    name=name,
                    discount_percent=discount_percent,
                    target_type='game',
                    start_date=now,
                    end_date=end_date,
                    is_active=True
                )
                promo.games.set([target_instance])
            else:
                promo.name = name
                promo.discount_percent = discount_percent
                promo.start_date = now
                promo.end_date = end_date
                promo.is_active = True
                promo.save()

    if 'promo' in locals() and promo:
        trigger_promotion_notification(promo)

def admin_required(view_func):
    @wraps(view_func)
    def _wrapped_view(request, *args, **kwargs):
        admin_id = request.session.get('admin_id')
        if not admin_id:
            return redirect('admin_login')
        try:
            admin_user = User.objects.get(id=admin_id, is_admin=True)
            request.admin_user = admin_user
        except User.DoesNotExist:
            return redirect('admin_login')
        return view_func(request, *args, **kwargs)
    return _wrapped_view

def admin_login(request):
    if request.method == 'POST' and 'send_notification' in request.POST:
        title = request.POST.get('notif_title')
        body = request.POST.get('notif_body')
        username = request.POST.get('notif_username', '').strip()
        notif_type = request.POST.get('notif_type', 'system')
        
        from .firebase_service import send_push_notification
        
        if username:
            try:
                target = User.objects.get(username=username)
                Notification.objects.create(
                    title=title, body=body, target_user=target, notification_type=notif_type
                )
                if target.fcm_token:
                    send_push_notification(target.fcm_token, title, body, {'type': notif_type, 'target_user_id': str(target.id)})
                messages.success(request, f"تم إرسال الإشعار للمستخدم {username} بنجاح!")
            except User.DoesNotExist:
                messages.error(request, f"المستخدم {username} غير موجود.")
        else:
            users = User.objects.all()
            for u in users:
                Notification.objects.create(
                    title=title, body=body, target_user=u, notification_type=notif_type
                )
                if u.fcm_token:
                    send_push_notification(u.fcm_token, title, body, {'type': notif_type})
            messages.success(request, "تم إرسال الإشعار لجميع المستخدمين بنجاح!")
            
        return redirect('dashboard_home')
    if request.method == 'POST':
        username = request.POST.get('username', '').strip()
        password = request.POST.get('password', '').strip()
        user = User.objects.filter(username__iexact=username).first()
        if user and user.check_password(password) and user.is_admin:
            request.session['admin_id'] = user.id
            return redirect('dashboard_home')
        else:
            messages.error(request, 'بيانات الدخول غير صحيحة أو ليس لديك صلاحيات المدير')
    return render(request, 'dashboard/login.html')

def admin_logout(request):
    if 'admin_id' in request.session:
        del request.session['admin_id']
    return redirect('admin_login')

def serialize_datetime(dt):
    return dt.strftime('%Y-%m-%d %H:%M') if dt else ''

@admin_required
def dashboard_home(request):
    context = {
        'active_tab': 'overview',
    }
    return render(request, 'dashboard/index.html', context)

@admin_required
def dashboard_overview_partial(request):
    filter_val = request.GET.get('filter', 'today')
    now = timezone.now()
    start_date = None
    end_date = now
    
    time_label = "اليوم"
    
    if filter_val == 'all_time':
        start_date = None
        time_label = "كل الأوقات"
    elif filter_val == 'last_hour':
        start_date = now - timezone.timedelta(hours=1)
        time_label = "آخر ساعة"
    elif filter_val == 'last_week':
        start_date = now - timezone.timedelta(days=7)
        time_label = "آخر أسبوع"
    elif filter_val == 'last_month':
        start_date = now - timezone.timedelta(days=30)
        time_label = "آخر 30 يوم"
    elif filter_val.startswith('month_'):
        try:
            m = int(filter_val.split('_')[1])
            start_date = now.replace(month=m, day=1, hour=0, minute=0, second=0)
            if m == 12:
                end_date = now.replace(year=now.year+1, month=1, day=1, hour=0, minute=0, second=0) - timezone.timedelta(seconds=1)
            else:
                end_date = now.replace(month=m+1, day=1, hour=0, minute=0, second=0) - timezone.timedelta(seconds=1)
            months_ar = ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]
            time_label = f"شهر {months_ar[m-1]}"
        except Exception:
            start_date = now.replace(hour=0, minute=0, second=0, microsecond=0)
            time_label = "اليوم"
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
    
    now_5m = timezone.now() - timezone.timedelta(minutes=5)
    active_users = User.objects.filter(last_active__gte=now_5m).count()
    processing_orders = Transaction.objects.filter(status='Pending').count() # Pending is always live
    server_health = "متصل"
    
    points_earned_raw = PointLedger.objects.filter(amount__gt=0, **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    points_spent_raw = PointLedger.objects.filter(amount__lt=0, **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    points_spent = abs(points_spent_raw)
    new_users = User.objects.filter(**date_kw).count()
    
    email_users = User.objects.filter(registration_source='Email', **date_kw).count()
    google_users = User.objects.filter(registration_source='Google', **date_kw).count()
    total_reg = email_users + google_users
    email_pct = int((email_users / total_reg) * 100) if total_reg > 0 else 0
    google_pct = int((google_users / total_reg) * 100) if total_reg > 0 else 0
    
    ad_points = PointLedger.objects.filter(source='Ad', **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    purchase_points = PointLedger.objects.filter(source='Purchase', **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    daily_reward_points = PointLedger.objects.filter(source='DailyReward', **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    
    rewarded_ads = AdView.objects.filter(ad_type='Rewarded', **view_kw).count()
    interstitial_ads = AdView.objects.filter(ad_type='Interstitial', **view_kw).count()
    multiplier_ads = AdView.objects.filter(ad_type='Multiplier', **view_kw).count()
    
    top_packages = Transaction.objects.filter(status='Completed', **date_kw).values('package_name').annotate(total=Count('id')).order_by('-total')[:5]
    top_games_stats = Transaction.objects.filter(status='Completed', **date_kw).values('game__name').annotate(total=Count('id')).order_by('-total')[:5]
    
    top_ad_watchers = User.objects.filter(**{'ad_views__'+k: v for k, v in view_kw.items()}).annotate(ad_count=Count('ad_views')).order_by('-ad_count')[:5]
    top_spenders = User.objects.filter(**{'point_ledgers__'+k: v for k, v in date_kw.items()}).annotate(spent=Sum('point_ledgers__amount', filter=Q(point_ledgers__amount__lt=0))).order_by('spent')[:5]
    
    failed_tx = Transaction.objects.filter(status='Failed', **date_kw).select_related('user', 'game').order_by('-created_at')[:5]
    
    # Fraud alerts only makes sense for today, but we can filter by range
    fraud_users = User.objects.filter(**{'ad_views__'+k: v for k, v in view_kw.items()}).annotate(period_ads=Count('ad_views')).filter(period_ads__gte=30)
    fraud_alerts = fraud_users.count()
    
    successful_orders = Transaction.objects.filter(status='Completed', **date_kw).count()
    failed_orders = Transaction.objects.filter(status='Failed', **date_kw).count()
    total_purchases = PointLedger.objects.filter(source='Purchase', **date_kw).count()
    total_ad_views = AdView.objects.filter(**view_kw).count()
    
    top_game_detailed = Transaction.objects.filter(status='Completed', **date_kw).values('game__name').annotate(
        total_orders=Count('id'),
        total_spent=Sum('amount'),
        users_count=Count('user', distinct=True)
    ).order_by('-total_orders').first()
    
    raw_minigames = PointLedger.objects.filter(source='Game', **date_kw).values('description').annotate(total_plays=Count('id'))
    
    # Since today_points was explicitly "Today" regardless of filter, but maybe user meant "Points in this period"
    # I'll calculate points earned in this same period for the minigames list
    period_minigames = PointLedger.objects.filter(source='Game', **date_kw).values('description').annotate(period_points=Sum('amount'))
    
    name_mapping = {
        'Lucky Wheel': 'عجلة الحظ',
        'Scratch Card': 'بطاقة الخدش',
        'Champions Challenge': 'تحدي الأبطال',
        'تيك تاك تو': 'X vs O',
    }
    
    merged_stats = {}
    for mg in raw_minigames:
        desc = mg['description'].replace('مكافأة لعبة: ', '').strip()
        clean_name = name_mapping.get(desc, desc)
        if clean_name not in merged_stats:
            merged_stats[clean_name] = {'total_plays': 0, 'period_points': 0}
        merged_stats[clean_name]['total_plays'] += mg['total_plays']
        
    for mg in period_minigames:
        desc = mg['description'].replace('مكافأة لعبة: ', '').strip()
        clean_name = name_mapping.get(desc, desc)
        if clean_name not in merged_stats:
            merged_stats[clean_name] = {'total_plays': 0, 'period_points': 0}
        merged_stats[clean_name]['period_points'] += (mg['period_points'] or 0)
        
    minigames_stats = [{'clean_name': k, 'total_plays': v['total_plays'], 'today_points': v['period_points']} for k, v in merged_stats.items()]
    minigames_stats.sort(key=lambda x: x['total_plays'], reverse=True)
    
    # Promotion Statistics
    from api.models import Promotion
    total_promotions = Promotion.objects.count()
    active_promotions = Promotion.objects.filter(is_active=True).count()
    active_promos_detailed = Promotion.objects.filter(is_active=True).order_by('-id')[:5]
    
    # Usage Stats
    completed_txs = Transaction.objects.filter(status='Completed')
    promo_usages = completed_txs.filter(applied_promotion__isnull=False).count()
    
    best_promo_query = completed_txs.filter(applied_promotion__isnull=False).values('applied_promotion__name').annotate(usage_count=Count('id')).order_by('-usage_count').first()
    best_promo_name = best_promo_query['applied_promotion__name'] if best_promo_query else "-"
    best_promo_count = best_promo_query['usage_count'] if best_promo_query else 0
    
    top_promo_packages = completed_txs.filter(applied_promotion__isnull=False).values('package_name').annotate(usage_count=Count('id')).order_by('-usage_count')[:5]
    
    context = {
        'time_label': time_label,
        'live_active_users': active_users,
        'live_processing_orders': processing_orders,
        'live_server_health': server_health,
        'kpi_points_earned': points_earned_raw,
        'kpi_points_spent': points_spent,
        'kpi_new_users': new_users,
        'kpi_google_pct': google_pct,
        'kpi_email_pct': email_pct,
        'ad_points': ad_points,
        'purchase_points': purchase_points,
        'daily_reward_points': daily_reward_points,
        'rewarded_ads': rewarded_ads,
        'interstitial_ads': interstitial_ads,
        'multiplier_ads': multiplier_ads,
        'top_packages': top_packages,
        'top_games_stats': top_games_stats,
        'top_ad_watchers': top_ad_watchers,
        'top_spenders': top_spenders,
        'failed_tx': failed_tx,
        'fraud_alerts': fraud_alerts,
        'fraud_users': fraud_users,
        'successful_orders': successful_orders,
        'failed_orders': failed_orders,
        'total_purchases': total_purchases,
        'total_ad_views': total_ad_views,
        'top_game_detailed': top_game_detailed,
        'minigames_stats': minigames_stats,
        'total_promotions': total_promotions,
        'active_promotions': active_promotions,
        'active_promos_detailed': active_promos_detailed,
        'promo_usages': promo_usages,
        'best_promo_name': best_promo_name,
        'best_promo_count': best_promo_count,
        'top_promo_packages': top_promo_packages,
    }
    return render(request, 'dashboard/overview_partial.html', context)

@admin_required
def user_add(request):
    if request.method == 'POST':
        username = request.POST.get('username', '').strip()
        email = request.POST.get('email', '').strip()
        password = request.POST.get('password', '')
        avatar = request.FILES.get('avatar')
        
        # Validation
        if not username:
            return JsonResponse({'status': 'error', 'message': 'اسم المستخدم مطلوب!'})
            
        if len(password) < 8:
            return JsonResponse({'status': 'error', 'message': 'كلمة المرور يجب أن لا تقل عن 8 أحرف!'})
            
        try:
            if User.objects.filter(username=username).exists():
                return JsonResponse({'status': 'error', 'message': 'اسم المستخدم موجود بالفعل!'})
                
            if email and User.objects.filter(email=email).exists():
                return JsonResponse({'status': 'error', 'message': 'البريد الإلكتروني موجود بالفعل!'})
            
            user = User(
                username=username,
                email=email if email else None,
                is_verified=True
            )
            user.set_password(password)
            
            if avatar:
                user.avatar = avatar
                
            user.save()
            
            return JsonResponse({
                'status': 'success',
                'message': f'تم إضافة المستخدم {username} بنجاح!',
                'user': {
                    'id': user.id,
                    'username': user.username,
                    'email': user.email or '',
                }
            })
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': f'حدث خطأ: {str(e)}'})
            
    return JsonResponse({'status': 'error', 'message': 'طلب غير صالح'})

@admin_required
def user_recharge(request):
    if request.method == 'POST':
        user_id = request.POST.get('user_id')
        amount = request.POST.get('amount', 0.0)
        points = request.POST.get('points', 0)
        
        try:
            user = User.objects.get(id=user_id)
            user.balance += float(amount) if amount else 0.0
            user.points += int(points) if points else 0
            user.save()
            return JsonResponse({
                'status': 'success',
                'message': f'تم شحن رصيد ونقاط {user.username} بنجاح!',
                'user_id': user.id,
                'balance': float(user.balance),
                'points': int(user.points)
            })
        except User.DoesNotExist:
            return JsonResponse({'status': 'error', 'message': 'المستخدم غير موجود!'})
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': f'حدث خطأ: {str(e)}'})
            
    return JsonResponse({'status': 'error', 'message': 'طلب غير صالح'})

@admin_required
def user_delete(request, user_id):
    try:
        user = User.objects.get(id=user_id)
        username = user.username
        user.delete()
        return JsonResponse({
            'status': 'success',
            'message': f'تم حذف المستخدم {username} بنجاح!',
            'user_id': user_id
        })
    except User.DoesNotExist:
        return JsonResponse({'status': 'error', 'message': 'المستخدم غير موجود!'})
    except Exception as e:
        return JsonResponse({'status': 'error', 'message': f'حدث خطأ أثناء الحذف: {str(e)}'})

@admin_required
def export_transactions_csv(request):
    status_filter = request.GET.get('status', 'all')
    transactions = Transaction.objects.select_related('user', 'game').order_by('-created_at')
    
    if status_filter == 'completed':
        transactions = transactions.filter(status='Completed')
    elif status_filter == 'pending':
        transactions = transactions.filter(status='Pending')
    elif status_filter == 'failed':
        transactions = transactions.filter(status='Failed')
        
    response = HttpResponse(content_type='text/csv; charset=utf-8-sig')
    response['Content-Disposition'] = 'attachment; filename="nishan_transactions_report.csv"'
    
    writer = csv.writer(response)
    writer.writerow(['رقم الطلب (Order ID)', 'المستخدم (User)', 'معرف اللاعب (Player ID)', 'اللعبة (Game)', 'المبلغ (Amount)', 'الحالة (Status)', 'التاريخ (Date)'])
    
    for tx in transactions:
        writer.writerow([
            f"ORD-{tx.id}",
            tx.user.username,
            tx.player_identifier,
            tx.game.name if tx.game else "Unknown",
            tx.amount,
            tx.status,
            tx.created_at.strftime('%Y-%m-%d %H:%M:%S')
        ])
        
    return response

@admin_required
def promo_create(request):
    if request.method == 'POST':
        code = request.POST.get('code')
        discount_percentage = request.POST.get('discount_percentage', 0)
        discount_amount = request.POST.get('discount_amount', 0.0)
        usage_limit = request.POST.get('usage_limit', 100)
        is_active = request.POST.get('is_active') == 'on' or request.POST.get('is_active') == 'true'
        
        try:
            code_clean = code.upper().strip()
            if PromoCode.objects.filter(code=code_clean).exists():
                return JsonResponse({'status': 'error', 'message': 'كوبون الخصم هذا موجود بالفعل!'})
            
            promo = PromoCode.objects.create(
                code=code_clean,
                discount_percentage=int(discount_percentage) if discount_percentage else 0,
                discount_amount=float(discount_amount) if discount_amount else 0.0,
                usage_limit=int(usage_limit) if usage_limit else 100,
                is_active=is_active
            )
            return JsonResponse({
                'status': 'success',
                'message': f'تم إنشاء الكوبون {promo.code} بنجاح!',
                'promo': {
                    'id': promo.id,
                    'code': promo.code,
                    'discount_percentage': int(promo.discount_percentage),
                    'discount_amount': float(promo.discount_amount),
                    'usage_limit': int(promo.usage_limit),
                    'used_count': int(promo.used_count),
                    'is_active': bool(promo.is_active),
                    'created_at': serialize_datetime(promo.created_at)
                }
            })
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': f'حدث خطأ: {str(e)}'})
            
    return JsonResponse({'status': 'error', 'message': 'طلب غير صالح'})

@admin_required
def promo_delete(request, promo_id):
    try:
        promo = PromoCode.objects.get(id=promo_id)
        code = promo.code
        promo.delete()
        return JsonResponse({
            'status': 'success',
            'message': f'تم حذف الكوبون {code} بنجاح!',
            'promo_id': promo_id
        })
    except PromoCode.DoesNotExist:
        return JsonResponse({'status': 'error', 'message': 'الكوبون غير موجود!'})
    except Exception as e:
        return JsonResponse({'status': 'error', 'message': f'حدث خطأ: {str(e)}'})

@admin_required
def notification_send(request):
    if request.method == 'POST':
        title = request.POST.get('title')
        body = request.POST.get('body')
        target_username = request.POST.get('target_user')
        
        target_user = None
        if target_username:
            try:
                target_user = User.objects.get(username=target_username.strip())
            except User.DoesNotExist:
                return JsonResponse({'status': 'error', 'message': 'اسم المستخدم المستهدف غير موجود!'})
        
        try:
            notif = Notification.objects.create(
                title=title,
                body=body,
                target_user=target_user
            )
            dest = f"المستخدم {target_user.username}" if target_user else "جميع المستخدمين"
            return JsonResponse({
                'status': 'success',
                'message': f'تم إرسال الإشعار لـ {dest} بنجاح!',
                'notification': {
                    'id': notif.id,
                    'title': notif.title,
                    'body': notif.body,
                    'target_user': notif.target_user.username if notif.target_user else '',
                    'is_sent': bool(notif.is_sent),
                    'created_at': serialize_datetime(notif.created_at)
                }
            })
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': f'حدث خطأ أثناء الإرسال: {str(e)}'})
            
    return JsonResponse({'status': 'error', 'message': 'طلب غير صالح'})

@admin_required
def feedback_resolve(request, feedback_id):
    try:
        feedback = Feedback.objects.get(id=feedback_id)
        feedback.is_resolved = True
        feedback.save()
        
        # Recalculate unresolved count
        unresolved_count = Feedback.objects.filter(is_resolved=False).count()
        return JsonResponse({
            'status': 'success',
            'message': 'تم تحديد الشكوى/الاقتراح كمحلول!',
            'feedback_id': feedback_id,
            'unresolved_count': unresolved_count
        })
    except Feedback.DoesNotExist:
        return JsonResponse({'status': 'error', 'message': 'الرسالة غير موجودة!'})
    except Exception as e:
        return JsonResponse({'status': 'error', 'message': f'حدث خطأ: {str(e)}'})

@admin_required
def settings_save(request):
    if request.method == 'POST':
        app_name = request.POST.get('APP_NAME', 'Nishan App')
        app_status = request.POST.get('APP_STATUS', 'active')
        zaincash_key = request.POST.get('ZAINCASH_API_KEY', '')
        twilio_key = request.POST.get('TWILIO_SMS_KEY', '')
        support_whatsapp = request.POST.get('SUPPORT_WHATSAPP', '')
        
        app_version = request.POST.get('APP_VERSION', '1.0.0')
        force_update = request.POST.get('FORCE_UPDATE', 'False')
        unity_android_game_id = request.POST.get('UNITY_ANDROID_GAME_ID', '800539745').strip() or '800539745'
        unity_rewarded_id = request.POST.get('UNITY_REWARDED_ID', 'BP_Rewarded_Android').strip() or 'BP_Rewarded_Android'
        unity_interstitial_id = request.POST.get('UNITY_INTERSTITIAL_ID', 'BP_Interstitial_Android').strip() or 'BP_Interstitial_Android'
        unity_test_mode = request.POST.get('UNITY_TEST_MODE', 'True')
        ad_box_target_user = request.POST.get('AD_BOX_TARGET_USER', '').strip()
        mega_username = request.POST.get('MEGA_CENTER_USERNAME', '').strip()
        mega_api_key = request.POST.get('MEGA_CENTER_API_KEY', '').strip()
        mega_relay_url = request.POST.get('MEGA_CENTER_RELAY_URL', '').strip()
        mega_relay_secret = request.POST.get('MEGA_CENTER_RELAY_SECRET', '').strip()
        
        try:
            Setting.objects.update_or_create(key='APP_NAME', defaults={'value': app_name})
            Setting.objects.update_or_create(key='APP_STATUS', defaults={'value': app_status})
            Setting.objects.update_or_create(key='ZAINCASH_API_KEY', defaults={'value': zaincash_key})
            Setting.objects.update_or_create(key='TWILIO_SMS_KEY', defaults={'value': twilio_key})
            Setting.objects.update_or_create(key='SUPPORT_WHATSAPP', defaults={'value': support_whatsapp})
            Setting.objects.update_or_create(key='APP_VERSION', defaults={'value': app_version})
            Setting.objects.update_or_create(key='FORCE_UPDATE', defaults={'value': force_update})
            Setting.objects.update_or_create(key='UNITY_ANDROID_GAME_ID', defaults={'value': unity_android_game_id})
            Setting.objects.update_or_create(key='UNITY_REWARDED_ID', defaults={'value': unity_rewarded_id})
            Setting.objects.update_or_create(key='UNITY_INTERSTITIAL_ID', defaults={'value': unity_interstitial_id})
            Setting.objects.update_or_create(key='UNITY_TEST_MODE', defaults={'value': unity_test_mode})
            Setting.objects.update_or_create(key='AD_BOX_TARGET_USER', defaults={'value': ad_box_target_user})
            if mega_username:
                Setting.objects.update_or_create(key='MEGA_CENTER_USERNAME', defaults={'value': mega_username})
            if mega_api_key:
                Setting.objects.update_or_create(key='MEGA_CENTER_API_KEY', defaults={'value': mega_api_key})
            Setting.objects.update_or_create(key='MEGA_CENTER_RELAY_URL', defaults={'value': mega_relay_url})
            if mega_relay_secret:
                Setting.objects.update_or_create(key='MEGA_CENTER_RELAY_SECRET', defaults={'value': mega_relay_secret})
            
            # Save any other dynamic setting fields
            handled_keys = {
                'csrfmiddlewaretoken', 'APP_NAME', 'APP_STATUS', 'ZAINCASH_API_KEY',
                'TWILIO_SMS_KEY', 'SUPPORT_WHATSAPP', 'APP_VERSION', 'FORCE_UPDATE',
                'UNITY_ANDROID_GAME_ID', 'UNITY_REWARDED_ID', 'UNITY_INTERSTITIAL_ID',
                'UNITY_TEST_MODE', 'AD_BOX_TARGET_USER', 'MEGA_CENTER_USERNAME', 'MEGA_CENTER_API_KEY',
                'MEGA_CENTER_RELAY_URL', 'MEGA_CENTER_RELAY_SECRET',
            }
            for key, val in request.POST.items():
                if key not in handled_keys:
                    Setting.objects.update_or_create(key=key, defaults={'value': val})
            
            messages.success(request, 'تم حفظ جميع إعدادات النظام بنجاح!')
        except Exception as e:
            messages.error(request, f'حدث خطأ أثناء حفظ الإعدادات: {str(e)}')
            
        return redirect('dashboard_settings')
            
    messages.error(request, 'طلب غير صالح')
    return redirect('dashboard_settings')

@admin_required
def games_apps_view(request):
    from api.models import Promotion
    from django.core.cache import cache
    
    games = Game.objects.select_related('category').order_by('-created_at')
    categories = Category.objects.annotate(usage_count=Count('games__transactions')).order_by('sort_order')
    packages = Package.objects.select_related('game').all().order_by('game__name', 'price')
    
    # Cache the heavy transaction package usage group_by query
    pkg_usage_map = cache.get('dashboard_pkg_usage_map')
    if pkg_usage_map is None:
        pkg_usage = Transaction.objects.values('game_id', 'package_name').annotate(c=Count('id'))
        pkg_usage_map = {(x['game_id'], x['package_name']): x['c'] for x in pkg_usage}
        cache.set('dashboard_pkg_usage_map', pkg_usage_map, 60)
        
    promos = cache.get('active_promotions_list')
    if promos is None:
        promos = list(Promotion.objects.filter(is_active=True).prefetch_related('categories', 'games', 'packages'))
        cache.set('active_promotions_list', promos, 60)
        
    # Pre-build lookup maps for promotions O(1) checks
    game_promo_map = {}
    package_promo_map = {}
    for promo in promos:
        if promo.target_type == 'game':
            for gm in promo.games.all():
                if gm.id not in game_promo_map:
                    game_promo_map[gm.id] = promo
        elif promo.target_type == 'package':
            for pkg in promo.packages.all():
                if pkg.id not in package_promo_map:
                    package_promo_map[pkg.id] = promo
                    
    games_list = []
    for g in games:
        g_promo = game_promo_map.get(g.id)
                
        games_list.append({
            'id': g.id,
            'name': g.name,
            'name_ar': g.name_ar,
            'name_en': g.name_en,
            'category': g.category.name if g.category else 'غير مصنف',
            'category_id': g.category.id if g.category else None,
            'icon_path': g.icon_path.url if g.icon_path else None,
            'created_at': serialize_datetime(g.created_at),
            'usage_count': getattr(g, 'usage_count', 0),
            'sort_order': g.sort_order,
            'input_type': g.input_type,
            'is_active': bool(g.is_active),
            'promo_active': g_promo is not None,
            'promo_name': g_promo.name if g_promo else '',
            'promo_discount_percent': g_promo.discount_percent if g_promo else 10,
            'promo_end_date': g_promo.end_date.strftime('%Y-%m-%dT%H:%M') if g_promo and g_promo.end_date else '',
        })
        
    categories_list = []
    for c in categories:
        categories_list.append({
            'id': c.id,
            'name': c.name,
            'name_ar': c.name_ar,
            'name_en': c.name_en,
            'is_active': bool(c.is_active),
            'sort_order': c.sort_order,
            'image': c.image.url if getattr(c, 'image', None) and getattr(c.image, 'name', None) else '/media/categories/cat_games.png',
            'usage_count': getattr(c, 'usage_count', 0)
        })
        
    packages_list = []
    for p in packages:
        p_promo = package_promo_map.get(p.id)
                
        packages_list.append({
            'id': p.id,
            'name': p.name,
            'game_name': p.game.name if p.game else 'غير متوفر',
            'game_id': p.game_id,
            'price': p.price,
            'name_ar': p.name_ar,
            'name_en': p.name_en,
            'note': p.note or '',
            'note_ar': p.note_ar or '',
            'note_en': p.note_en or '',
            'image': p.image.url if getattr(p, 'image', None) and getattr(p.image, 'name', None) else '/media/categories/cat_cards.png',
            'usage_count': pkg_usage_map.get((p.game_id, p.name), 0),
            'sort_order': p.sort_order,
            'provider_service_id': p.provider_service_id,
            'is_active': bool(p.is_active),
            'discount_percent': p.resolved_discount_percent,
            'is_on_sale': bool(p.resolved_is_on_sale),
            'promo_active': p_promo is not None,
            'promo_name': p_promo.name if p_promo else '',
            'promo_discount_percent': p_promo.discount_percent if p_promo else 10,
            'promo_end_date': p_promo.end_date.strftime('%Y-%m-%dT%H:%M') if p_promo and p_promo.end_date else '',
        })
        
    from api.models import Promotion
    promotions = Promotion.objects.all().prefetch_related('categories', 'games', 'packages')
    promotions_list = []
    for promo in promotions:
        promotions_list.append({
            'id': promo.id,
            'name': promo.name,
            'discount_percent': promo.discount_percent,
            'target_type': promo.target_type,
            'target_type_display': promo.get_target_type_display(),
            'category_ids': list(promo.categories.values_list('id', flat=True)),
            'category_names': [c.name for c in promo.categories.all()],
            'game_ids': list(promo.games.values_list('id', flat=True)),
            'game_names': [g.name for g in promo.games.all()],
            'package_ids': list(promo.packages.values_list('id', flat=True)),
            'package_names': [p.name for p in promo.packages.all()],
            'min_price': promo.min_price if promo.min_price is not None else '',
            'max_price': promo.max_price if promo.max_price is not None else '',
            'start_date': promo.start_date.strftime('%Y-%m-%dT%H:%M') if promo.start_date else '',
            'end_date': promo.end_date.strftime('%Y-%m-%dT%H:%M') if promo.end_date else '',
            'is_active': bool(promo.is_active)
        })
        
    context = {
        'games_json': json.dumps(games_list),
        'categories_json': json.dumps(categories_list),
        'packages_json': json.dumps(packages_list),
        'promotions_json': json.dumps(promotions_list),
        'active_tab': 'categories', # Default to categories for master-detail
    }
    return render(request, 'dashboard/games_apps.html', context)

@admin_required
def financials_view(request):
    from datetime import timedelta
    from django.db.models import Q
    
    time_filter = request.GET.get('time', 'all')
    source_filter = request.GET.get('source', 'all')
    search_q = request.GET.get('q', '')
    
    now = timezone.now()
    
    t_qs = Transaction.objects.filter(status='Completed')
    p_qs = PointLedger.objects.all()
    
    # Time filter
    if time_filter == 'last_hour':
        t_qs = t_qs.filter(created_at__gte=now - timedelta(hours=1))
        p_qs = p_qs.filter(created_at__gte=now - timedelta(hours=1))
    elif time_filter == 'today':
        t_qs = t_qs.filter(created_at__date=now.date())
        p_qs = p_qs.filter(created_at__date=now.date())
    elif time_filter == 'week':
        t_qs = t_qs.filter(created_at__gte=now - timedelta(days=7))
        p_qs = p_qs.filter(created_at__gte=now - timedelta(days=7))
    elif time_filter == 'month':
        t_qs = t_qs.filter(created_at__gte=now - timedelta(days=30))
        p_qs = p_qs.filter(created_at__gte=now - timedelta(days=30))
        
    # Source filter (Only applies to PointLedgers)
    if source_filter != 'all':
        # Mapped from Arabic to DB value or just check display
        p_qs = p_qs.filter(source=source_filter)
        
    # Search filter
    if search_q:
        p_qs = p_qs.filter(
            Q(user__username__icontains=search_q) |
            Q(id__icontains=search_q.replace('#', '').replace('LED-', '')) |
            Q(description__icontains=search_q)
        )
        
    # Aggregations
    from django.db.models import Sum, Q
    total_sales_amount = t_qs.aggregate(Sum('amount'))['amount__sum'] or 0
    
    p_aggs = p_qs.aggregate(
        total_dist=Sum('amount', filter=Q(amount__gt=0)),
        total_ded=Sum('amount', filter=Q(amount__lt=0)),
        ad_pts=Sum('amount', filter=Q(source='Ad', amount__gt=0)),
        bought_pts=Sum('amount', filter=Q(source='Purchase', amount__gt=0))
    )
    
    total_points_distributed = p_aggs['total_dist'] or 0
    total_points_deducted = p_aggs['total_ded'] or 0
    ad_points = p_aggs['ad_pts'] or 0
    bought_points = p_aggs['bought_pts'] or 0
    
    recent_ledgers = p_qs.select_related('user').order_by('-created_at')[:100]
    ledgers_list = []
    for l in recent_ledgers:
        ledgers_list.append({
            'id': l.id,
            'username': l.user.username,
            'amount': l.amount,
            'source_db': l.source,
            'source': l.get_source_display(),
            'description': l.description or '',
            'created_at': serialize_datetime(l.created_at)
        })
        
    context = {
        'total_sales_amount': float(total_sales_amount),
        'total_points_distributed': total_points_distributed,
        'total_points_deducted': abs(total_points_deducted),
        'ad_points': ad_points,
        'bought_points': bought_points,
        'ledgers': ledgers_list, # Send as context var, not just json
        'active_tab': 'financials',
    }
    
    if request.headers.get('HX-Request') == 'true':
        return render(request, 'dashboard/financials_partial.html', context)
        
    # Also pass json for legacy alpine code if not completely removed
    context['ledgers_json'] = json.dumps(ledgers_list)
    return render(request, 'dashboard/financials.html', context)

@admin_required
def ads_management_view(request):
    from api.models import AdView
    from django.db.models import Count
    from datetime import timedelta
    
    period = request.GET.get('period', 'today')
    today = timezone.now().date()
    
    qs = AdView.objects.all()
    
    if period == 'today':
        qs = qs.filter(viewed_at=today)
    elif period == 'yesterday':
        qs = qs.filter(viewed_at=today - timedelta(days=1))
    elif period == 'week':
        qs = qs.filter(viewed_at__gte=today - timedelta(days=7))
    elif period == 'month':
        qs = qs.filter(viewed_at__gte=today - timedelta(days=30))
    elif period == 'all':
        pass
        
    total_views = qs.count()
    
    # We use python to count types since case might differ, or standard queries
    rewarded_count = qs.filter(ad_type__icontains='Reward').count()
    interstitial_count = qs.filter(ad_type__icontains='Interstitial').count() + qs.filter(ad_type__icontains='بيني').count()
    double_count = qs.filter(ad_type__icontains='Double').count() + qs.filter(ad_type__icontains='Compensation').count() + qs.filter(ad_type__icontains='تعويضي').count()
    
    active_users = qs.values('user').distinct().count()
    
    # Chart data: group by date (limit to 30 days if 'all')
    if period == 'all':
        chart_qs = AdView.objects.filter(viewed_at__gte=today - timedelta(days=30))
    else:
        chart_qs = qs
        
    daily_counts = chart_qs.values('viewed_at').annotate(c=Count('id')).order_by('viewed_at')
    chart_labels = [dc['viewed_at'].strftime('%Y-%m-%d') for dc in daily_counts]
    chart_data = [dc['c'] for dc in daily_counts]
    
    # Recent logs
    recent_logs = qs.select_related('user').order_by('-id')[:50]
    logs_list = []
    for l in recent_logs:
        logs_list.append({
            'username': l.user.username,
            'ad_type': l.ad_type,
            'date': l.viewed_at.strftime('%Y-%m-%d')
        })
        
    context = {
        'period': period,
        'total_views': total_views,
        'rewarded_count': rewarded_count,
        'interstitial_count': interstitial_count,
        'double_count': double_count,
        'active_users': active_users,
        'chart_labels_json': json.dumps(chart_labels),
        'chart_data_json': json.dumps(chart_data),
        'logs_json': json.dumps(logs_list),
        'active_tab': 'ads',
    }
    return render(request, 'dashboard/ads_management.html', context)


@admin_required
def transaction_update(request, tx_id):
    if request.method == 'POST':
        status = request.POST.get('status')
        if status not in ['Completed', 'Failed']:
            return JsonResponse({'status': 'error', 'message': 'حالة غير صالحة'})
            
        try:
            from api.models import Transaction, PointLedger
            from dashboard.models import Notification
            from dashboard.firebase_service import send_push_notification, update_transaction_status_in_firestore
            
            tx = Transaction.objects.get(id=tx_id)
            if tx.status != 'Pending':
                return JsonResponse({'status': 'error', 'message': 'لا يمكن تحديث هذا الطلب لأن حالته تغيرت'})
                
            tx.status = status
            reason = request.POST.get('reason', '').strip()
            
            if status == 'Failed':
                tx.provider_response = reason
                # Refund points
                tx.user.points += tx.amount
                tx.user.save()
                
                # Add to ledger
                PointLedger.objects.create(
                    user=tx.user,
                    amount=tx.amount,
                    source='Refund',
                    description=f"إرجاع نقاط بسبب فشل طلب شحن {tx.game.name}"
                )
                
                body_msg = f'نعتذر، لم يتم تنفيذ طلبك لـ {tx.game.name}. تم إرجاع {tx.amount} نقطة إلى حسابك.'
                if reason:
                    body_msg += f'\nالسبب: {reason}'
                    
                # Notification
                notif = Notification.objects.create(
                    title='فشل طلب الشحن',
                    body=body_msg,
                    target_user=tx.user,
                    notification_type='system',
                    related_id=tx.id
                )
                if tx.user.fcm_token:
                    send_push_notification(tx.user.fcm_token, notif.title, notif.body, {'type': 'system', 'related_id': str(tx.id), 'target_user_id': str(tx.user.id)})
                    
            elif status == 'Completed':
                if tx.game.input_type == 'none':
                    delivery_code = request.POST.get('delivery_code', '').strip()
                    tx.delivery_code = delivery_code if delivery_code else None
                else:
                    tx.delivery_code = None
                    
                note = request.POST.get('note', '').strip()
                tx.provider_response = note
                    
                notif = Notification.objects.create(
                    title='تم تنفيذ الشحن!',
                    body=f'تم تنفيذ طلبك لـ {tx.game.name} بنجاح!',
                    target_user=tx.user,
                    notification_type='system',
                    related_id=tx.id
                )
                if tx.user.fcm_token:
                    send_push_notification(tx.user.fcm_token, notif.title, notif.body, {'type': 'system', 'related_id': str(tx.id), 'target_user_id': str(tx.user.id)})
                    
            tx.save()
            update_transaction_status_in_firestore(tx_id, status, tx.delivery_code, tx.provider_response)
            
            return JsonResponse({'status': 'success', 'message': 'تم تحديث الطلب بنجاح', 'tx_status': status})
            
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': f'حدث خطأ: {str(e)}'})
            
    return JsonResponse({'status': 'error', 'message': 'طلب غير صالح'})

# Deprecated list views (redirect to main dashboard for safety in case direct urls are called)
def users_list(request):
    return redirect('dashboard_home')

@admin_required
def transactions_list(request):
    from api.models import Transaction
    from django.utils import timezone
    from datetime import timedelta
    from django.db.models import Q
    import re
    
    status_filter = request.GET.get('status', 'all')
    time_filter = request.GET.get('time', 'today')
    query = request.GET.get('q', '').strip()
    
    context = {
        'status_filter': status_filter,
        'time_filter': time_filter,
        'query': query,
        'active_tab': 'transactions',
    }
    
    # Fast initial load
    if not request.headers.get('HX-Request'):
        return render(request, 'dashboard/transactions.html', context)
    
    transactions = Transaction.objects.select_related('user', 'game').order_by('-created_at')
    
    # 1. Status Filter
    if status_filter == 'completed':
        transactions = transactions.filter(status='Completed')
    elif status_filter == 'pending':
        transactions = transactions.filter(status='Pending')
    elif status_filter == 'failed':
        transactions = transactions.filter(status='Failed')
        
    # 2. Time Filter
    now = timezone.now()
    start_date = None
    end_date = now
    
    if time_filter == 'all':
        start_date = None
    elif time_filter == 'last_hour':
        start_date = now - timedelta(hours=1)
    elif time_filter == 'today':
        start_date = now.replace(hour=0, minute=0, second=0, microsecond=0)
    elif time_filter == 'week':
        start_date = now - timedelta(days=7)
    elif time_filter == 'last_month' or time_filter == 'month':
        start_date = now - timedelta(days=30)
    elif time_filter.startswith('month_'):
        try:
            m = int(time_filter.split('_')[1])
            start_date = now.replace(month=m, day=1, hour=0, minute=0, second=0)
            if m == 12:
                end_date = now.replace(year=now.year+1, month=1, day=1, hour=0, minute=0, second=0) - timedelta(seconds=1)
            else:
                end_date = now.replace(month=m+1, day=1, hour=0, minute=0, second=0) - timedelta(seconds=1)
        except Exception:
            start_date = now.replace(hour=0, minute=0, second=0, microsecond=0)

    if start_date and end_date and time_filter != 'all':
        transactions = transactions.filter(created_at__range=(start_date, end_date))
    elif start_date:
        transactions = transactions.filter(created_at__gte=start_date)
        
    # 3. Search Filter
    if query:
        # Check if query is an order ID by extracting digits (e.g. #ORD-123 or just 123)
        query_id = re.sub(r'\D', '', query)
        if query_id:
            transactions = transactions.filter(
                Q(id=query_id) |
                Q(user__username__icontains=query) |
                Q(player_identifier__icontains=query) |
                Q(game__name__icontains=query)
            )
        else:
            transactions = transactions.filter(
                Q(user__username__icontains=query) |
                Q(player_identifier__icontains=query) |
                Q(game__name__icontains=query)
            )
            
    # Pagination
    from django.core.paginator import Paginator
    page_number = request.GET.get('page', 1)
    paginator = Paginator(transactions, 30)
    page_obj = paginator.get_page(page_number)

    # Sync visible pending Mega Center transactions via unified atomic TopupService
    from api.services.topup_service import TopupService
    for tx in page_obj:
        if tx.status == 'Pending':
            try:
                synced = TopupService.sync_transaction(tx.id)
                if synced:
                    tx.status = synced.status
                    tx.delivery_code = synced.delivery_code
                    tx.provider_response = synced.provider_response
            except Exception as e:
                logger.error(f"Dashboard sync_transaction failed for tx {tx.id}: {e}")
        
    context['transactions'] = page_obj
    context['page_obj'] = page_obj
    context['total_transactions'] = paginator.count

    return render(request, 'dashboard/transactions_list_partial.html', context)

def marketing_view(request):
    return redirect('dashboard_home')

def feedback_view(request):
    return redirect('dashboard_home')

@admin_required
def settings_view(request):
    defaults_map = {
        'APP_NAME': 'Nishan App',
        'APP_STATUS': 'active',
        'ZAINCASH_API_KEY': '',
        'TWILIO_SMS_KEY': '',
        'SUPPORT_WHATSAPP': '',
        'APP_VERSION': '1.0.0',
        'FORCE_UPDATE': 'False',
        'UNITY_ANDROID_GAME_ID': '800539745',
        'UNITY_REWARDED_ID': 'BP_Rewarded_Android',
        'UNITY_INTERSTITIAL_ID': 'BP_Interstitial_Android',
        'UNITY_TEST_MODE': 'True',
        'AD_BOX_TARGET_USER': '',
    }
    standard_keys = list(defaults_map.keys())
    for key, default_val in defaults_map.items():
        if not Setting.objects.filter(key=key).exists():
            Setting.objects.create(key=key, value=default_val)
            
    settings_dict = {}
    standard_settings = Setting.objects.filter(key__in=standard_keys)
    for s in standard_settings:
        settings_dict[s.key] = s.value
        
    other_settings = Setting.objects.exclude(
        key__in=standard_keys + [
            'MEGA_CENTER_USERNAME', 'MEGA_CENTER_API_KEY',
            'MEGA_CENTER_RELAY_URL', 'MEGA_CENTER_RELAY_SECRET',
        ]
    )

    from api.services.mega_center_service import MegaCenterService
    active_mega_user, active_mega_key, _ = MegaCenterService._get_credentials(use_cache=False)
    active_relay_url, active_relay_secret, _ = MegaCenterService._get_transport_config(use_cache=False)
    mega_health = MegaCenterService.check_connection_health()
    
    context = {
        'settings_dict': settings_dict,
        'other_settings': other_settings,
        'mega_username_effective': active_mega_user,
        'mega_has_key': bool(active_mega_key),
        'mega_relay_url': active_relay_url,
        'mega_has_relay_secret': bool(active_relay_secret),
        'mega_health': mega_health,
        'active_tab': 'settings'
    }
    return render(request, 'dashboard/settings.html', context)

@admin_required
def support_tickets_view(request):
    from django.db.models import Count
    from datetime import timedelta
    from django.utils import timezone
    
    period = request.GET.get('summary_period', 'all')
    now = timezone.now()
    
    tickets = SupportTicket.objects.select_related('user').prefetch_related('messages').order_by('-created_at')
    
    # --- AI Summary Logic ---
    all_tickets = SupportTicket.objects.all()
    if period == 'today':
        all_tickets = all_tickets.filter(created_at__gte=now - timedelta(days=1))
    elif period == 'week':
        all_tickets = all_tickets.filter(created_at__gte=now - timedelta(days=7))
    elif period == 'month':
        all_tickets = all_tickets.filter(created_at__gte=now - timedelta(days=30))
        
    total_tickets = all_tickets.count()
    unread_count = all_tickets.filter(status__in=['Unread', 'Open']).count()
    read_count = all_tickets.filter(status='Read').count()
    replied_count = all_tickets.filter(status__in=['Replied', 'Closed']).count()
    
    top_complaints = list(all_tickets.filter(ticket_type='Complaint').values('subject').annotate(count=Count('id')).order_by('-count')[:5])
    top_suggestions = list(all_tickets.filter(ticket_type='Suggestion').values('subject').annotate(count=Count('id')).order_by('-count')[:5])
    
    if total_tickets > 0:
        satisfaction = max(0, 100 - (all_tickets.filter(ticket_type='Complaint').count() / total_tickets * 100))
    else:
        satisfaction = 100
        
    ai_summary = {
        'total': total_tickets,
        'unread': unread_count,
        'read': read_count,
        'replied': replied_count,
        'satisfaction': f"{satisfaction:.1f}%",
        'top_complaints': top_complaints,
        'top_suggestions': top_suggestions,
        'period': period
    }
    # ------------------------
    
    tickets_list = []
    for t in tickets:
        msgs = t.messages.all()
        last_msg = msgs.last()
        tickets_list.append({
            'id': t.id,
            'username': t.user.username,
            'user_id': t.user.id,
            'user_account_id': t.user.account_id if t.user.account_id else str(t.user.id),
            'user_email': t.user.email or 'لا يوجد',
            'user_phone': t.user.phone_number if hasattr(t.user, 'phone_number') and t.user.phone_number else 'لا يوجد',
            'user_points': t.user.points,
            'user_balance': float(t.user.balance),
            'user_avatar': t.user.avatar.url if t.user.avatar else None,
            'user_joined': t.user.created_at.strftime('%Y-%m-%d'),
            'status': t.status,
            'ticket_type': t.ticket_type,
            'subject': t.subject,
            'created_at': serialize_datetime(t.created_at),
            'last_message': last_msg.message if last_msg else '',
            'messages': [
                {
                    'id': m.id,
                    'message': m.message,
                    'image': m.image.url if m.image else None,
                    'is_admin_reply': m.is_admin_reply,
                    'created_at': serialize_datetime(m.created_at)
                } for m in msgs
            ]
        })
        
    context = {
        'tickets_json': json.dumps(tickets_list),
        'active_tab': 'support',
        'ai_summary': ai_summary,
    }
    return render(request, 'dashboard/support.html', context)

@admin_required
def support_fetch(request):
    from api.models import SupportTicket
    tickets = SupportTicket.objects.select_related('user').prefetch_related('messages').order_by('-created_at')
    
    tickets_list = []
    for t in tickets:
        msgs = t.messages.all()
        last_msg = msgs.last()
        tickets_list.append({
            'id': t.id,
            'username': t.user.username,
            'user_id': t.user.id,
            'user_account_id': t.user.account_id if t.user.account_id else str(t.user.id),
            'user_email': t.user.email or 'لا يوجد',
            'user_phone': t.user.phone_number if hasattr(t.user, 'phone_number') and t.user.phone_number else 'لا يوجد',
            'user_points': t.user.points,
            'user_balance': float(t.user.balance),
            'user_avatar': t.user.avatar.url if t.user.avatar else None,
            'user_joined': t.user.created_at.strftime('%Y-%m-%d'),
            'status': t.status,
            'ticket_type': t.ticket_type,
            'subject': t.subject,
            'created_at': serialize_datetime(t.created_at),
            'last_message': last_msg.message if last_msg else '',
            'messages': [
                {
                    'id': m.id,
                    'message': m.message,
                    'image': m.image.url if m.image else None,
                    'is_admin_reply': m.is_admin_reply,
                    'created_at': serialize_datetime(m.created_at)
                } for m in msgs
            ]
        })
    return JsonResponse({'status': 'success', 'tickets': tickets_list})

@admin_required
def support_reply(request, ticket_id):
    if request.method == 'POST':
        message_text = request.POST.get('message', '')
        image_file = request.FILES.get('image') if request.FILES else None
        
        try:
            ticket = SupportTicket.objects.get(id=ticket_id)
            if message_text or image_file:
                msg = SupportMessage.objects.create(
                    ticket=ticket,
                    message=message_text,
                    image=image_file,
                    is_admin_reply=True
                )
                if ticket.status in ['Unread', 'Read', 'Closed', 'Open']:
                    ticket.status = 'Replied'
                    ticket.save()
                # Create a Notification for the user
                from dashboard.models import Notification
                notif = Notification.objects.create(
                    title='رد جديد من الدعم الفني',
                    body='تلقيت رداً جديداً على تذكرتك: ' + ticket.subject,
                    target_user=ticket.user,
                    notification_type='support',
                    related_id=ticket.id
                )
                from dashboard.firebase_service import send_push_notification
                if ticket.user.fcm_token:
                    send_push_notification(ticket.user.fcm_token, notif.title, notif.body, {'type': 'support', 'related_id': str(ticket.id), 'target_user_id': str(ticket.user.id)})
                    
                image_url = msg.image.url if msg.image else None
                return JsonResponse({
                    'status': 'success',
                    'image_url': image_url
                })
        except SupportTicket.DoesNotExist:
            return JsonResponse({'status': 'error', 'message': 'التذكرة غير موجودة'})
    return JsonResponse({'status': 'error'})

@admin_required
def support_mark_read(request, ticket_id):
    from api.models import SupportTicket
    try:
        ticket = SupportTicket.objects.get(id=ticket_id)
        if ticket.status in ['Unread', 'Open']:
            ticket.status = 'Read'
            ticket.save()
        return JsonResponse({'status': 'success'})
    except SupportTicket.DoesNotExist:
        return JsonResponse({'status': 'error', 'message': 'التذكرة غير موجودة'})

@admin_required
def support_close_admin(request, ticket_id):
    try:
        ticket = SupportTicket.objects.get(id=ticket_id)
        ticket.status = 'Closed'
        ticket.save()
        return JsonResponse({'status': 'success'})
    except SupportTicket.DoesNotExist:
        return JsonResponse({'status': 'error', 'message': 'التذكرة غير موجودة'})

@admin_required
def notifications_admin(request):
    from dashboard.models import Notification
    from api.models import User
    
    if request.method == 'POST':
        notif_id = request.POST.get('notif_id')
        title = request.POST.get('title')
        body = request.POST.get('body')
        notif_type = request.POST.get('type', 'system')
        target_users_raw = request.POST.get('target_user', '')
        
        if title and body:
            from dashboard.firebase_service import send_push_notification
            
            # Helper to send push
            def send_push(u):
                if u.fcm_token:
                    send_push_notification(u.fcm_token, title, body, {'type': notif_type})

            target_usernames = [x.strip() for x in target_users_raw.split(',') if x.strip()]
            
            if notif_id:
                # Edit and Resend
                try:
                    existing_notif = Notification.objects.get(id=notif_id)
                    existing_notif.title = title
                    existing_notif.body = body
                    existing_notif.notification_type = notif_type
                    existing_notif.save()
                    
                    if target_usernames:
                        users = User.objects.filter(username__in=target_usernames)
                        for u in users:
                            send_push(u)
                        messages.success(request, f'تم تعديل الإشعار وإعادة إرساله لـ {users.count()} مستخدم.')
                    else:
                        users = User.objects.filter(is_admin=False)
                        for u in users:
                            send_push(u)
                        messages.success(request, f'تم تعديل الإشعار وإعادة إرساله للجميع.')
                except Notification.DoesNotExist:
                    messages.error(request, 'الإشعار غير موجود.')
            else:
                # Create New
                if target_usernames:
                    users = User.objects.filter(username__in=target_usernames)
                    for u in users:
                        notif = Notification.objects.create(
                            title=title, body=body, target_user=u, notification_type=notif_type
                        )
                        send_push(u)
                    messages.success(request, f'تم إرسال الإشعار لـ {users.count()} مستخدم بنجاح.')
                else:
                    users = User.objects.filter(is_admin=False)
                    notifs = [Notification(title=title, body=body, target_user=u, notification_type=notif_type) for u in users]
                    Notification.objects.bulk_create(notifs)
                    
                    for u in users:
                        send_push(u)
                        
                    messages.success(request, f'تم إرسال الإشعار للجميع ({users.count()} مستخدم) بنجاح.')
                    
            return redirect('dashboard_notifications')
            
    recent_notifications = Notification.objects.order_by('-created_at')[:50]
    
    context = {
        'recent_notifications': recent_notifications,
        'active_tab': 'notifications',
    }
    return render(request, 'dashboard/notifications.html', context)

@admin_required
def notification_delete(request, notif_id):
    from dashboard.models import Notification
    if request.method == 'POST':
        try:
            notif = Notification.objects.get(id=notif_id)
            notif.delete()
            return JsonResponse({'status': 'success'})
        except Notification.DoesNotExist:
            return JsonResponse({'status': 'error', 'message': 'الإشعار غير موجود.'})
    return JsonResponse({'status': 'error'})

@admin_required
def search_users_json(request):
    query = request.GET.get('q', '').strip()
    if query:
        from django.db.models import Q
        users = User.objects.filter(Q(username__icontains=query) | Q(account_id__icontains=query), is_admin=False).order_by('-created_at')[:20]
    else:
        users = User.objects.filter(is_admin=False).order_by('-created_at')[:20]
    
    results = []
    for u in users:
        results.append({
            'id': u.id,
            'account_id': u.account_id if u.account_id else str(u.id),
            'username': u.username,
            'email': u.email if u.email else 'لا يوجد',
        })
    return JsonResponse({'status': 'success', 'users': results})
@admin_required
def dashboard_user_details(request, user_id):
    user = get_object_or_404(User, id=user_id)
    filter_val = request.GET.get('filter', 'all_time')
    now = timezone.now()
    start_date = None
    end_date = now
    
    time_label = "كل الأوقات"
    
    if filter_val == 'today':
        start_date = now.replace(hour=0, minute=0, second=0, microsecond=0)
        time_label = "اليوم"
    elif filter_val == 'last_week':
        start_date = now - timezone.timedelta(days=7)
        time_label = "آخر أسبوع"
    elif filter_val == 'last_month':
        start_date = now - timezone.timedelta(days=30)
        time_label = "آخر 30 يوم"
    elif filter_val.startswith('month_'):
        try:
            m = int(filter_val.split('_')[1])
            start_date = now.replace(month=m, day=1, hour=0, minute=0, second=0)
            if m == 12:
                end_date = now.replace(year=now.year+1, month=1, day=1, hour=0, minute=0, second=0) - timezone.timedelta(seconds=1)
            else:
                end_date = now.replace(month=m+1, day=1, hour=0, minute=0, second=0) - timezone.timedelta(seconds=1)
            months_ar = ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]
            time_label = f"شهر {months_ar[m-1]}"
        except Exception:
            pass

    def filter_kwargs(prefix='created_at'):
        if start_date and end_date and filter_val != 'all_time':
            return {f"{prefix}__range": (start_date, end_date)}
        elif start_date:
            return {f"{prefix}__gte": start_date}
        return {}

    date_kw = filter_kwargs('created_at')
    view_kw = filter_kwargs('viewed_at')
    login_kw = filter_kwargs('login_date')
    if 'login_date__range' in login_kw:
        login_kw['login_date__range'] = (start_date.date(), end_date.date())
    elif 'login_date__gte' in login_kw:
        login_kw['login_date__gte'] = start_date.date()

    # User Metrics
    points_earned = PointLedger.objects.filter(user=user, amount__gt=0, **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    ads_watched = AdView.objects.filter(user=user, **view_kw).count()
    purchase_points_count = PointLedger.objects.filter(user=user, source='Purchase', **date_kw).count()
    
    successful_tx = Transaction.objects.filter(user=user, status='Completed', **date_kw).count()
    failed_tx = Transaction.objects.filter(user=user, status='Failed', **date_kw).count()
    pending_tx = Transaction.objects.filter(user=user, status='Pending', **date_kw).count()
    
    top_game = Transaction.objects.filter(user=user, status='Completed', **date_kw).values('game__name').annotate(total=Count('id')).order_by('-total').first()
    top_package = Transaction.objects.filter(user=user, status='Completed', **date_kw).values('package_name').annotate(total=Count('id')).order_by('-total').first()
    
    # Minigame metrics
    tickets_earned = PointLedger.objects.filter(user=user, source='Ticket', amount__gt=0, **date_kw).aggregate(Sum('amount'))['amount__sum'] or 0
    top_minigame = PointLedger.objects.filter(user=user, source='Game', **date_kw).values('description').annotate(total=Count('id')).order_by('-total').first()
    if top_minigame:
        top_minigame['name'] = top_minigame['description'].replace('مكافأة لعبة: ', '')
        
    app_logins = user.login_logs.filter(**login_kw).count()
    from api.models import SupportTicket, PromoCodeUsage
    support_tickets = SupportTicket.objects.filter(user=user).order_by('-created_at')
    promo_usage = PromoCodeUsage.objects.filter(user=user).select_related('promo_code').first()

    context = {
        'u': user,
        'filter_val': filter_val,
        'time_label': time_label,
        'points_earned': points_earned,
        'ads_watched': ads_watched,
        'purchase_points_count': purchase_points_count,
        'successful_tx': successful_tx,
        'failed_tx': failed_tx,
        'pending_tx': pending_tx,
        'top_game': top_game['game__name'] if top_game else None,
        'top_package': top_package['package_name'] if top_package else None,
        'tickets_earned': tickets_earned,
        'top_minigame': top_minigame,
        'app_logins': app_logins,
        'support_tickets': support_tickets,
        'promo_usage': promo_usage,
    }
    return render(request, 'dashboard/user_details_partial.html', context)
    
@admin_required
def dashboard_user_action(request, user_id):
    if request.method != 'POST':
        return JsonResponse({'status': 'error', 'message': 'Invalid method'}, status=405)
        
    user = get_object_or_404(User, id=user_id)
    action = request.POST.get('action')
    
    if action == 'add_balance':
        amount = float(request.POST.get('amount', 0))
        user.balance += amount
        user.save()
        PointLedger.objects.create(user=user, amount=0, source='Admin', description=f'شحن رصيد نقدي: ${amount}')
    elif action == 'deduct_points':
        points = int(request.POST.get('points', 0))
        reason = request.POST.get('reason', 'خصم نقاط من الإدارة')
        if points > 0 and user.points >= points:
            user.points -= points
            user.save()
            PointLedger.objects.create(user=user, amount=-points, source='Admin', description=reason)
            
            # Send Notification
            from dashboard.models import Notification
            notif = Notification.objects.create(title='خصم نقاط', body=f'تم خصم {points} نقطة من حسابك. السبب: {reason}', target_user=user, notification_type='system')
            from dashboard.firebase_service import send_push_notification
            if user.fcm_token:
                send_push_notification(user.fcm_token, notif.title, notif.body, {'type': 'system'})
                
        else:
            return JsonResponse({'status': 'error', 'message': 'نقاط غير كافية'})
    elif action == 'add_points':
        points = int(request.POST.get('points', 0))
        reason = request.POST.get('reason', 'إضافة نقاط من الإدارة')
        if points > 0:
            user.points += points
            user.save()
            PointLedger.objects.create(user=user, amount=points, source='Admin', description=reason)
            
            # Send Notification
            from dashboard.models import Notification
            notif = Notification.objects.create(title='إضافة نقاط', body=f'تمت إضافة {points} نقطة إلى حسابك. السبب: {reason}', target_user=user, notification_type='system')
            from dashboard.firebase_service import send_push_notification
            if user.fcm_token:
                send_push_notification(user.fcm_token, notif.title, notif.body, {'type': 'system'})
        else:
            return JsonResponse({'status': 'error', 'message': 'يجب أن تكون النقاط أكبر من 0'})
    elif action == 'ban':
        days = int(request.POST.get('days', 0))
        reason = request.POST.get('reason', 'مخالفة شروط الاستخدام')
        user.is_banned = True
        user.ban_reason = reason
        if days > 0:
            user.banned_until = timezone.now() + timezone.timedelta(days=days)
        else:
            user.banned_until = None # permanent
        user.save()
        
        # Send Notification
        from dashboard.models import Notification
        notif = Notification.objects.create(title='حظر حساب', body=f'تم حظر حسابك. السبب: {reason}', target_user=user, notification_type='system')
        from dashboard.firebase_service import send_push_notification
        if user.fcm_token:
            send_push_notification(user.fcm_token, notif.title, notif.body, {'type': 'system'})
            
    elif action == 'unban':
        user.is_banned = False
        user.banned_until = None
        user.save()
    elif action == 'reset_password':
        import random, string
        new_password = ''.join(random.choices(string.ascii_letters + string.digits, k=8))
        user.set_password(new_password)
        user.save()
        return JsonResponse({'status': 'success', 'new_password': new_password})
        
    return JsonResponse({'status': 'success'})

@admin_required
def game_add(request):
    if request.method == 'POST':
        from api.models import Game, Category
        game_id = request.POST.get('id')
        name = request.POST.get('name')
        name_ar = request.POST.get('name_ar')
        name_en = request.POST.get('name_en')
        category_id = request.POST.get('category_id')
        sort_order = request.POST.get('sort_order', 0)
        input_type = request.POST.get('input_type', 'id')
        is_active = request.POST.get('is_active') == 'true'
        icon = request.FILES.get('icon')
        
        if not game_id or not name:
            return JsonResponse({'status': 'error', 'message': 'يرجى إدخال المعرف والاسم'})
            
        if Game.objects.filter(id=game_id).exists():
            return JsonResponse({'status': 'error', 'message': 'هذا المعرف موجود مسبقاً'})
            
        category = Category.objects.filter(id=category_id).first() if category_id else None
        
        game = Game(id=game_id, name=name, name_ar=name_ar, name_en=name_en, category=category, input_type=input_type, is_active=is_active)
        try:
            game.sort_order = int(sort_order)
        except ValueError:
            game.sort_order = 0
            
        if icon:
            game.icon_path = icon
        game.save()
        
        return JsonResponse({'status': 'success', 'message': 'تم إضافة البرنامج بنجاح', 'id': game.id})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def game_edit(request, game_id):
    if request.method == 'POST':
        from api.models import Game, Category
        game = Game.objects.filter(id=game_id).first()
        if not game:
            return JsonResponse({'status': 'error', 'message': 'البرنامج غير موجود'})
            
        name = request.POST.get('name')
        name_ar = request.POST.get('name_ar')
        name_en = request.POST.get('name_en')
        category_id = request.POST.get('category_id')
        sort_order = request.POST.get('sort_order')
        input_type = request.POST.get('input_type')
        is_active_str = request.POST.get('is_active')
        icon = request.FILES.get('icon')
        
        if name:
            game.name = name
        if name_ar is not None:
            game.name_ar = name_ar
        if name_en is not None:
            game.name_en = name_en
            
        if category_id is not None:
            if category_id == '':
                game.category = None
            else:
                game.category = Category.objects.filter(id=category_id).first()
                
        if sort_order is not None:
            try:
                game.sort_order = int(sort_order)
            except ValueError:
                pass
            
        if input_type is not None:
            game.input_type = input_type
            
        if is_active_str is not None:
            game.is_active = (is_active_str == 'true')
            
        if icon:
            game.icon_path = icon
            
        game.save()
        
        # Save inline promotion if provided
        promo_active = request.POST.get('promo_active')
        if promo_active is not None:
            promo_name = request.POST.get('promo_name', 'خصم البرنامج')
            promo_discount = request.POST.get('promo_discount_percent', '10')
            promo_duration = request.POST.get('promo_duration_value', '24')
            promo_duration_unit = request.POST.get('promo_duration_unit', 'hours')
            promo_scope = request.POST.get('promo_target_scope', 'all')
            
            package_ids_raw = request.POST.get('promo_package_ids')
            package_ids = []
            if promo_scope == 'specific' and package_ids_raw:
                try:
                    package_ids = json.loads(package_ids_raw)
                except Exception:
                    package_ids = [int(x.strip()) for x in package_ids_raw.split(',') if x.strip().isdigit()]
                    
            save_inline_promotion(
                target_type='game',
                target_instance=game,
                promo_active=promo_active,
                name=promo_name,
                discount_percent_str=promo_discount,
                duration_val_str=promo_duration,
                duration_unit=promo_duration_unit,
                package_ids=package_ids
            )
            
        return JsonResponse({'status': 'success', 'message': 'تم التعديل بنجاح'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def game_delete(request, game_id):
    if request.method == 'POST':
        from api.models import Game
        game = Game.objects.filter(id=game_id).first()
        if game:
            game.delete()
            return JsonResponse({'status': 'success', 'message': 'تم الحذف بنجاح'})
        return JsonResponse({'status': 'error', 'message': 'البرنامج غير موجود'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def games_bulk_move(request):
    if request.method == 'POST':
        import json
        from django.http import JsonResponse
        try:
            data = json.loads(request.body)
            game_ids = data.get('game_ids', [])
            category_id = data.get('category_id')
            
            if not game_ids:
                return JsonResponse({'status': 'error', 'message': 'يرجى تحديد برامج لنقلها'})
                
            from api.models import Game, Category
            target_category = None
            if category_id and category_id != 'none' and category_id != '':
                target_category = Category.objects.filter(id=category_id).first()
                
            Game.objects.filter(id__in=game_ids).update(category=target_category)
            
            # Clear promotions cache
            from django.core.cache import cache
            cache.delete('active_promotions_list')
            
            return JsonResponse({'status': 'success', 'message': f'تم نقل {len(game_ids)} برنامج بنجاح'})
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': str(e)})
    return JsonResponse({'status': 'error', 'message': 'Invalid request method'}, status=405)

@admin_required
def package_add(request):
    if request.method == 'POST':
        from api.models import Package, Game
        game_id = request.POST.get('game_id')
        name = request.POST.get('name')
        name_ar = request.POST.get('name_ar')
        name_en = request.POST.get('name_en')
        price = request.POST.get('price')
        note = request.POST.get('note', '')
        note_ar = request.POST.get('note_ar', '')
        note_en = request.POST.get('note_en', '')
        sort_order = request.POST.get('sort_order', 0)
        provider_service_id = request.POST.get('provider_service_id', '').strip()
        is_active = request.POST.get('is_active') == 'true'
        discount_percent = request.POST.get('discount_percent', 0)
        is_on_sale = request.POST.get('is_on_sale') == 'true'
        image = request.FILES.get('image')
        
        game = Game.objects.filter(id=game_id).first()
        if not game or not name or not price:
            return JsonResponse({'status': 'error', 'message': 'بيانات غير مكتملة'})
            
        package = Package(
            game=game,
            name=name,
            name_ar=name_ar,
            name_en=name_en,
            price=int(price),
            note=note,
            note_ar=note_ar,
            note_en=note_en,
            provider_service_id=provider_service_id if provider_service_id else None,
            is_active=is_active,
            discount_percent=int(discount_percent) if discount_percent else 0,
            is_on_sale=is_on_sale
        )
        try:
            package.sort_order = int(sort_order)
        except ValueError:
            package.sort_order = 0
            
        if image:
            package.image = image
        package.save()
        
        return JsonResponse({'status': 'success', 'message': 'تمت إضافة الباقة بنجاح'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def package_edit(request, pkg_id):
    if request.method == 'POST':
        from api.models import Package, Game
        pkg = Package.objects.filter(id=pkg_id).first()
        if not pkg:
            return JsonResponse({'status': 'error', 'message': 'الباقة غير موجودة'})
            
        game_id = request.POST.get('game_id')
        name = request.POST.get('name')
        name_ar = request.POST.get('name_ar')
        name_en = request.POST.get('name_en')
        price = request.POST.get('price')
        note = request.POST.get('note')
        note_ar = request.POST.get('note_ar')
        note_en = request.POST.get('note_en')
        sort_order = request.POST.get('sort_order')
        provider_service_id = request.POST.get('provider_service_id')
        is_active_str = request.POST.get('is_active')
        discount_percent_str = request.POST.get('discount_percent')
        is_on_sale_str = request.POST.get('is_on_sale')
        image = request.FILES.get('image')
        
        if game_id:
            game = Game.objects.filter(id=game_id).first()
            if game:
                pkg.game = game
        if name:
            pkg.name = name
        if name_ar is not None:
            pkg.name_ar = name_ar
        if name_en is not None:
            pkg.name_en = name_en
        if price:
            pkg.price = int(price)
        if note is not None:
            pkg.note = note
        if note_ar is not None:
            pkg.note_ar = note_ar
        if note_en is not None:
            pkg.note_en = note_en
            
        if sort_order is not None:
            try:
                pkg.sort_order = int(sort_order)
            except ValueError:
                pass
            
        if provider_service_id is not None:
            pkg.provider_service_id = provider_service_id.strip() if provider_service_id.strip() else None
            
        if is_active_str is not None:
            pkg.is_active = (is_active_str == 'true')
            
        if discount_percent_str is not None:
            try:
                pkg.discount_percent = int(discount_percent_str)
            except ValueError:
                pass
                
        if is_on_sale_str is not None:
            pkg.is_on_sale = (is_on_sale_str == 'true')
            
        if image:
            pkg.image = image
            
        pkg.save()
        
        # Save inline promotion if provided
        promo_active = request.POST.get('promo_active')
        if promo_active is not None:
            promo_name = request.POST.get('promo_name', 'خصم الباقة')
            promo_discount = request.POST.get('promo_discount_percent', '10')
            promo_duration = request.POST.get('promo_duration_value', '24')
            promo_duration_unit = request.POST.get('promo_duration_unit', 'hours')
            
            save_inline_promotion(
                target_type='package',
                target_instance=pkg,
                promo_active=promo_active,
                name=promo_name,
                discount_percent_str=promo_discount,
                duration_val_str=promo_duration,
                duration_unit=promo_duration_unit
            )
            
        return JsonResponse({'status': 'success', 'message': 'تم تعديل الباقة بنجاح'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def package_delete(request, pkg_id):
    if request.method == 'POST':
        from api.models import Package
        pkg = Package.objects.filter(id=pkg_id).first()
        if pkg:
            pkg.delete()
            return JsonResponse({'status': 'success', 'message': 'تم الحذف بنجاح'})
        return JsonResponse({'status': 'error', 'message': 'الباقة غير موجودة'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def category_add(request):
    if request.method == 'POST':
        from api.models import Category
        name = request.POST.get('name')
        name_ar = request.POST.get('name_ar')
        name_en = request.POST.get('name_en')
        is_active = request.POST.get('is_active') == 'true'
        sort_order = request.POST.get('sort_order', 0)
        image = request.FILES.get('image')
        
        if not name:
            return JsonResponse({'status': 'error', 'message': 'يرجى إدخال اسم الفئة'})
            
        cat = Category(name=name, name_ar=name_ar, name_en=name_en, is_active=is_active, sort_order=int(sort_order))
        if image:
            cat.image = image
        cat.save()
        return JsonResponse({'status': 'success', 'message': 'تم إضافة الفئة بنجاح'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def category_edit(request, cat_id):
    if request.method == 'POST':
        from api.models import Category
        cat = Category.objects.filter(id=cat_id).first()
        if not cat:
            return JsonResponse({'status': 'error', 'message': 'الفئة غير موجودة'})
            
        name = request.POST.get('name')
        name_ar = request.POST.get('name_ar')
        name_en = request.POST.get('name_en')
        if name:
            cat.name = name
        if name_ar is not None:
            cat.name_ar = name_ar
        if name_en is not None:
            cat.name_en = name_en
            
        is_active_str = request.POST.get('is_active')
        if is_active_str is not None:
            cat.is_active = (is_active_str == 'true')
            
        sort_order = request.POST.get('sort_order')
        if sort_order is not None:
            cat.sort_order = int(sort_order)
            
        image = request.FILES.get('image')
        if image:
            cat.image = image
            
        cat.save()
        return JsonResponse({'status': 'success', 'message': 'تم تعديل الفئة بنجاح'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def category_delete(request, cat_id):
    if request.method == 'POST':
        from api.models import Category
        cat = Category.objects.filter(id=cat_id).first()
        if cat:
            cat.delete()
            return JsonResponse({'status': 'success', 'message': 'تم الحذف بنجاح'})
        return JsonResponse({'status': 'error', 'message': 'الفئة غير موجودة'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def users_list(request):
    from django.db.models import Count, Sum, Q
    from django.utils import timezone
    from datetime import timedelta
    
    query = request.GET.get('q', '').strip()
    sort_param = request.GET.get('sort', 'date_desc')
    time_param = request.GET.get('time', 'all')
    status_param = request.GET.get('status', 'all')
    country_param = request.GET.get('country', 'all')
    promo_param = request.GET.get('promo', 'all')
    
    from api.models import PromoCode
    available_countries = User.objects.exclude(country__isnull=True).exclude(country='').values_list('country', flat=True).distinct().order_by('country')
    available_promo_codes = PromoCode.objects.all().order_by('code')
    
    context = {
        'query': query,
        'sort_param': sort_param,
        'time_param': time_param,
        'status_param': status_param,
        'country_param': country_param,
        'promo_param': promo_param,
        'available_countries': available_countries,
        'available_promo_codes': available_promo_codes,
        'active_tab': 'users',
    }
    
    # If not an HTMX request, return the shell immediately (Fast Page Load)
    if not request.headers.get('HX-Request'):
        return render(request, 'dashboard/users.html', context)
        
    # --- HTMX Request: Perform heavy queries ---
    users_qs = User.objects.filter(is_admin=False)
    
    # 1. Status Filter
    if status_param == 'active':
        users_qs = users_qs.filter(is_banned=False)
    elif status_param == 'banned':
        users_qs = users_qs.filter(is_banned=True)
        
    # 2. Time Filter
    now = timezone.now()
    start_date = None
    end_date = now
    
    if time_param == 'all':
        start_date = None
    elif time_param == 'last_hour':
        start_date = now - timedelta(hours=1)
    elif time_param == 'today':
        start_date = now.replace(hour=0, minute=0, second=0, microsecond=0)
    elif time_param == 'week':
        start_date = now - timedelta(days=7)
    elif time_param == 'last_month':
        start_date = now - timedelta(days=30)
    elif time_param.startswith('month_'):
        try:
            m = int(time_param.split('_')[1])
            start_date = now.replace(month=m, day=1, hour=0, minute=0, second=0)
            if m == 12:
                end_date = now.replace(year=now.year+1, month=1, day=1, hour=0, minute=0, second=0) - timedelta(seconds=1)
            else:
                end_date = now.replace(month=m+1, day=1, hour=0, minute=0, second=0) - timedelta(seconds=1)
        except Exception:
            start_date = now.replace(hour=0, minute=0, second=0, microsecond=0)

    if start_date and end_date and time_param != 'all':
        users_qs = users_qs.filter(created_at__range=(start_date, end_date))
    elif start_date:
        users_qs = users_qs.filter(created_at__gte=start_date)
        
    # Country Filter
    if country_param != 'all':
        users_qs = users_qs.filter(country=country_param)
        
    # Promo / Referral Filter
    if promo_param == 'has_promo':
        users_qs = users_qs.filter(promo_usages__isnull=False).distinct()
    elif promo_param == 'no_promo':
        users_qs = users_qs.filter(promo_usages__isnull=True).distinct()
    elif promo_param != 'all':
        users_qs = users_qs.filter(promo_usages__promo_code__code=promo_param).distinct()
        
    # 3. Search Filter
    if query:
        query_filters = Q(username__icontains=query) | Q(email__icontains=query) | Q(account_id__icontains=query) | Q(promo_usages__promo_code__code__icontains=query)
        if query.isdigit():
            query_filters |= Q(id=query)
        users_qs = users_qs.filter(query_filters).distinct()
        
    # 4. Annotations (Optimized with Subqueries)
    from django.db.models import Subquery, OuterRef, IntegerField, Value
    from api.models import UserLoginLog
    
    orders_sq = Transaction.objects.filter(user=OuterRef('pk'), status='Completed').values('user').annotate(count=Count('id')).values('count')
    spent_sq = PointLedger.objects.filter(user=OuterRef('pk'), amount__lt=0).values('user').annotate(total=Sum('amount')).values('total')
    logins_sq = UserLoginLog.objects.filter(user=OuterRef('pk')).values('user').annotate(count=Count('id')).values('count')
    ads_sq = AdView.objects.filter(user=OuterRef('pk')).values('user').annotate(count=Count('id')).values('count')
    
    users_qs = users_qs.annotate(
        orders_count=Coalesce(Subquery(orders_sq[:1]), Value(0), output_field=IntegerField()),
        points_spent_raw=Coalesce(Subquery(spent_sq[:1]), Value(0), output_field=IntegerField()),
        logins_count=Coalesce(Subquery(logins_sq[:1]), Value(0), output_field=IntegerField()),
        ads_watched=Coalesce(Subquery(ads_sq[:1]), Value(0), output_field=IntegerField()),
    )
    
    users_qs = users_qs.prefetch_related('promo_usages__promo_code')
    
    # 5. Sorting
    if sort_param == 'points_desc':
        users_qs = users_qs.order_by('-points', '-created_at')
    elif sort_param == 'points_asc':
        users_qs = users_qs.order_by('points', '-created_at')
    elif sort_param == 'date_asc':
        users_qs = users_qs.order_by('created_at')
    elif sort_param == 'date_desc':
        users_qs = users_qs.order_by('-created_at')
    elif sort_param == 'username_asc':
        users_qs = users_qs.order_by('username', '-created_at')
    elif sort_param == 'username_desc':
        users_qs = users_qs.order_by('-username', '-created_at')
    elif sort_param == 'orders_desc':
        users_qs = users_qs.order_by('-orders_count', '-created_at')
    elif sort_param == 'orders_asc':
        users_qs = users_qs.order_by('orders_count', '-created_at')
    elif sort_param == 'logins_desc':
        users_qs = users_qs.order_by('-logins_count', '-created_at')
    elif sort_param == 'logins_asc':
        users_qs = users_qs.order_by('logins_count', '-created_at')
    else: # Default
        users_qs = users_qs.order_by('-created_at')
        
    # 6. Pagination
    from django.core.paginator import Paginator
    page_number = request.GET.get('page', 1)
    paginator = Paginator(users_qs, 30) # 30 users per page
    page_obj = paginator.get_page(page_number)
    
    # Process points_spent to be absolute ONLY for the current page to save performance
    for u in page_obj:
        u.points_spent = abs(u.points_spent_raw) if u.points_spent_raw else 0
        
    context['users'] = page_obj
    context['page_obj'] = page_obj
    context['total_users_count'] = paginator.count
    
    return render(request, 'dashboard/users_list_partial.html', context)

@admin_required
def export_transactions_csv(request):
    import csv
    from django.http import HttpResponse
    from api.models import Transaction
    
    status_filter = request.GET.get('status', 'all')
    
    if status_filter == 'completed':
        transactions = Transaction.objects.filter(status='Completed').select_related('user', 'game').order_by('-created_at')
    elif status_filter == 'pending':
        transactions = Transaction.objects.filter(status='Pending').select_related('user', 'game').order_by('-created_at')
    elif status_filter == 'failed':
        transactions = Transaction.objects.filter(status='Failed').select_related('user', 'game').order_by('-created_at')
    else:
        transactions = Transaction.objects.select_related('user', 'game').order_by('-created_at')

    response = HttpResponse(content_type='text/csv')
    response['Content-Disposition'] = 'attachment; filename="transactions.csv"'
    response.write(u'\ufeff'.encode('utf8')) # BOM for Arabic Excel
    
    writer = csv.writer(response)
    writer.writerow(['رقم الطلب', 'المستخدم', 'البريد الإلكتروني', 'معرف اللاعب', 'اللعبة', 'المبلغ ($)', 'الحالة', 'تاريخ الطلب', 'ملاحظات/كود التفعيل'])

    for tx in transactions:
        writer.writerow([
            tx.id,
            tx.user.username,
            tx.user.email or '',
            tx.player_identifier,
            tx.game.name if tx.game else '',
            tx.amount,
            tx.status,
            tx.created_at.strftime('%Y-%m-%d %H:%M'),
            tx.delivery_code or ''
        ])

    return response


@admin_required
def promotion_add(request):
    if request.method == 'POST':
        from api.models import Promotion
        import json
        from django.http import JsonResponse
        from django.utils.dateparse import parse_datetime
        try:
            data = json.loads(request.body)
            name = data.get('name')
            discount_percent = int(data.get('discount_percent', 0))
            target_type = data.get('target_type', 'all')
            
            if not name or discount_percent <= 0:
                return JsonResponse({'status': 'error', 'message': 'الرجاء إدخال اسم العرض ونسبة خصم صالحة'})
                
            from django.utils import timezone
            from datetime import timedelta
            
            duration_val = int(data.get('duration_value', 24))
            duration_unit = data.get('duration_unit', 'hours')
            
            start_date = timezone.now()
            if duration_unit == 'hours':
                end_date = start_date + timedelta(hours=duration_val)
            else:
                end_date = start_date + timedelta(days=duration_val)
            
            promo = Promotion.objects.create(
                name=name,
                discount_percent=discount_percent,
                target_type=target_type,
                min_price=int(data.get('min_price')) if data.get('min_price') else None,
                max_price=int(data.get('max_price')) if data.get('max_price') else None,
                start_date=start_date,
                end_date=end_date,
                is_active=bool(data.get('is_active', True))
            )
            
            if target_type == 'category':
                promo.categories.set(data.get('category_ids', []))
            elif target_type == 'game':
                promo.games.set(data.get('game_ids', []))
            elif target_type == 'package':
                promo.packages.set(data.get('package_ids', []))
                
            trigger_promotion_notification(promo)
                
            return JsonResponse({'status': 'success', 'message': 'تم إنشاء العرض بنجاح'})
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': str(e)})
    return JsonResponse({'status': 'error', 'message': 'Invalid request method'})


@admin_required
def promotion_edit(request, promo_id):
    if request.method == 'POST':
        from api.models import Promotion
        import json
        from django.http import JsonResponse
        from django.utils.dateparse import parse_datetime
        try:
            promo = Promotion.objects.get(id=promo_id)
            data = json.loads(request.body)
            
            # If toggle only
            if 'is_active' in data and len(data) == 1:
                promo.is_active = bool(data['is_active'])
                promo.save()
                return JsonResponse({'status': 'success', 'message': 'تم تحديث حالة العرض بنجاح'})
                
            name = data.get('name')
            discount_percent = int(data.get('discount_percent', 0))
            target_type = data.get('target_type', 'all')
            
            if not name or discount_percent <= 0:
                return JsonResponse({'status': 'error', 'message': 'الرجاء إدخال اسم العرض ونسبة خصم صالحة'})
                
            promo.name = name
            promo.discount_percent = discount_percent
            promo.target_type = target_type
            promo.min_price = int(data.get('min_price')) if data.get('min_price') else None
            promo.max_price = int(data.get('max_price')) if data.get('max_price') else None
            
            from django.utils import timezone
            from datetime import timedelta
            
            duration_val = int(data.get('duration_value', 24))
            duration_unit = data.get('duration_unit', 'hours')
            
            start_date = timezone.now()
            if duration_unit == 'hours':
                end_date = start_date + timedelta(hours=duration_val)
            else:
                end_date = start_date + timedelta(days=duration_val)
                
            promo.start_date = start_date
            promo.end_date = end_date
            
            promo.is_active = bool(data.get('is_active', True))
            promo.save()
            
            # Clear previous targets
            promo.categories.clear()
            promo.games.clear()
            promo.packages.clear()
            
            if target_type == 'category':
                promo.categories.set(data.get('category_ids', []))
            elif target_type == 'game':
                promo.games.set(data.get('game_ids', []))
            elif target_type == 'package':
                promo.packages.set(data.get('package_ids', []))
                
            trigger_promotion_notification(promo)
                
            return JsonResponse({'status': 'success', 'message': 'تم تحديث العرض بنجاح'})
        except Promotion.DoesNotExist:
            return JsonResponse({'status': 'error', 'message': 'العرض غير موجود'})
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': str(e)})
    return JsonResponse({'status': 'error', 'message': 'Invalid request method'})


@admin_required
def promotion_delete(request, promo_id):
    if request.method == 'POST':
        from api.models import Promotion
        from django.http import JsonResponse
        try:
            promo = Promotion.objects.get(id=promo_id)
            promo.delete()
            return JsonResponse({'status': 'success', 'message': 'تم حذف العرض بنجاح'})
        except Promotion.DoesNotExist:
            return JsonResponse({'status': 'error', 'message': 'العرض غير موجود'})
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': str(e)})
    return JsonResponse({'status': 'error', 'message': 'Invalid request method'})


def landing_page(request):
    from django.shortcuts import redirect
    from api.services.multi_game_check_service import MultiGameCheckService
    legacy_section = (request.GET.get('section') or '').strip().lower()
    if legacy_section == 'privacy':
        return redirect('privacy_policy')
    if legacy_section == 'terms':
        return redirect('terms_page')
    if legacy_section == 'about':
        return redirect('about_page')
    return render(request, 'dashboard/landing.html', {
        'active_nav': 'home',
        'games': MultiGameCheckService.SUPPORTED_GAMES,
    })


def about_page(request):
    return render(request, 'dashboard/public_about.html', {'active_nav': 'about'})


def privacy_page(request):
    return render(request, 'dashboard/public_privacy.html', {'active_nav': 'privacy'})


def terms_page(request):
    return render(request, 'dashboard/public_terms.html', {'active_nav': 'terms'})


def free_fire_check_view(request):
    from urllib.parse import urlencode
    from django.shortcuts import redirect
    params = {'game': 'free_fire'}
    initial_id = (request.GET.get('id') or request.GET.get('q') or '').strip()
    region = (request.GET.get('region') or '').strip()
    if initial_id:
        params['id'] = initial_id
    if region:
        params['region'] = region
    return redirect(f"/check/?{urlencode(params)}")


def game_checker_hub_view(request):
    from api.services.multi_game_check_service import MultiGameCheckService
    initial_game = (request.GET.get('game') or 'free_fire').strip().lower()
    initial_id = (request.GET.get('id') or request.GET.get('q') or '').strip()
    initial_region = (request.GET.get('region') or '').strip().lower()
    return render(request, 'dashboard/game_checker_hub.html', {
        'active_nav': 'check',
        'games': MultiGameCheckService.SUPPORTED_GAMES,
        'games_json': json.dumps(MultiGameCheckService.SUPPORTED_GAMES, ensure_ascii=False),
        'initial_game': initial_game,
        'initial_id': initial_id,
        'initial_region': initial_region,
    })


def game_lookup_api(request):
    from api.services.multi_game_check_service import MultiGameCheckService
    game_key = request.GET.get('game') or request.POST.get('game', '')
    query = request.GET.get('q') or request.GET.get('id') or request.POST.get('q') or request.POST.get('id', '')
    region = request.GET.get('region') or request.POST.get('region', '')
    result = MultiGameCheckService.lookup(game_key, query, region=region)
    return JsonResponse(result)


def free_fire_lookup_api(request):
    from api.services.free_fire_check_service import FreeFireCheckService
    player_id = request.GET.get('id') or request.POST.get('id', '')
    region = request.GET.get('region') or request.POST.get('region', '')
    result = FreeFireCheckService.lookup_player(player_id, region)
    return JsonResponse(result)


def free_fire_compare_api(request):
    from api.services.free_fire_check_service import FreeFireCheckService
    from api.services.gemini_ai_service import GeminiAIService
    id1 = request.GET.get('id1') or request.POST.get('id1', '')
    id2 = request.GET.get('id2') or request.POST.get('id2', '')
    region = request.GET.get('region') or request.POST.get('region', '')

    p1 = FreeFireCheckService.lookup_player(id1, region)
    p2 = FreeFireCheckService.lookup_player(id2, region)

    ai_verdict = None
    if p1.get('status') == 'success' and p2.get('status') == 'success':
        ai_verdict = GeminiAIService.generate_compare_verdict(p1, p2)

    return JsonResponse({
        'status': 'success',
        'p1': p1,
        'p2': p2,
        'ai_verdict': ai_verdict
    })


@admin_required
def promo_code_list(request):
    from api.models import PromoCode
    codes = PromoCode.objects.all().order_by('-created_at')
    
    # Calculate usage count for each (already has current_uses, but just in case)
    return render(request, 'dashboard/promo_code_list.html', {
        'promo_codes': codes,
        'page_title': 'الأكواد الترويجية والإحالات'
    })


@admin_required
def promo_code_create(request):
    if request.method == 'POST':
        from api.models import PromoCode, User
        from django.http import JsonResponse
        from django.utils.dateparse import parse_datetime
        try:
            code = request.POST.get('code', '').strip()
            reward_points = int(request.POST.get('reward_points', 0))
            max_uses = int(request.POST.get('max_uses', 100))
            expires_at_str = request.POST.get('expires_at')
            advertiser_name = request.POST.get('advertiser_name', '').strip()
            
            advertiser_reward = int(request.POST.get('advertiser_reward', 0))
            advertiser_username = request.POST.get('advertiser_username', '').strip()
            
            is_active = request.POST.get('is_active') == 'true'
            
            if not code:
                return JsonResponse({'status': 'error', 'message': 'يجب إدخال الكود'})
                
            expires_at = None
            if expires_at_str:
                expires_at = parse_datetime(expires_at_str)
                
            advertiser_user = None
            if advertiser_username:
                try:
                    advertiser_user = User.objects.get(username__iexact=advertiser_username)
                except User.DoesNotExist:
                    try:
                        advertiser_user = User.objects.get(account_id__iexact=advertiser_username)
                    except User.DoesNotExist:
                        return JsonResponse({'status': 'error', 'message': f'الحساب "{advertiser_username}" غير موجود في التطبيق.'})
                
            PromoCode.objects.create(
                code=code,
                reward_points=reward_points,
                advertiser_reward=advertiser_reward,
                advertiser_user=advertiser_user,
                max_uses=max_uses,
                expires_at=expires_at,
                advertiser_name=advertiser_name,
                is_active=is_active
            )
            return JsonResponse({'status': 'success', 'message': 'تم إنشاء الكود بنجاح'})
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': str(e)})
    return render(request, 'dashboard/promo_code_form.html', {'is_edit': False})


@admin_required
def promo_code_update(request, pk):
    from api.models import PromoCode, User
    from django.shortcuts import get_object_or_404
    promo = get_object_or_404(PromoCode, pk=pk)
    
    if request.method == 'POST':
        from django.http import JsonResponse
        from django.utils.dateparse import parse_datetime
        try:
            promo.code = request.POST.get('code', '').strip()
            promo.reward_points = int(request.POST.get('reward_points', 0))
            promo.advertiser_reward = int(request.POST.get('advertiser_reward', 0))
            promo.max_uses = int(request.POST.get('max_uses', 100))
            
            advertiser_username = request.POST.get('advertiser_username', '').strip()
            
            if advertiser_username:
                try:
                    promo.advertiser_user = User.objects.get(username__iexact=advertiser_username)
                except User.DoesNotExist:
                    try:
                        promo.advertiser_user = User.objects.get(account_id__iexact=advertiser_username)
                    except User.DoesNotExist:
                        return JsonResponse({'status': 'error', 'message': f'الحساب "{advertiser_username}" غير موجود.'})
            else:
                promo.advertiser_user = None
                
            expires_at_str = request.POST.get('expires_at')
            if expires_at_str:
                promo.expires_at = parse_datetime(expires_at_str)
            else:
                promo.expires_at = None
                
            promo.advertiser_name = request.POST.get('advertiser_name', '').strip()
            promo.is_active = request.POST.get('is_active') == 'true'
            
            promo.save()
            return JsonResponse({'status': 'success', 'message': 'تم التحديث بنجاح'})
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': str(e)})
            
    return render(request, 'dashboard/promo_code_form.html', {'is_edit': True, 'promo': promo})


@admin_required
def promo_code_delete(request, pk):
    if request.method == 'POST':
        from api.models import PromoCode
        from django.http import JsonResponse
        try:
            promo = PromoCode.objects.get(pk=pk)
            promo.delete()
            return JsonResponse({'status': 'success', 'message': 'تم حذف الكود بنجاح'})
        except PromoCode.DoesNotExist:
            return JsonResponse({'status': 'error', 'message': 'الكود غير موجود'})
        except Exception as e:
            return JsonResponse({'status': 'error', 'message': str(e)})
    from django.http import JsonResponse
    return JsonResponse({'status': 'error', 'message': 'Invalid request method'})