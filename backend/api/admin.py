from django.contrib import admin
from django.utils.html import format_html
from .models import User, Game, Transaction, AdView, Setting, Category, Package, OfferwallTransaction, GameRewardSession, WeeklyLeaderboardCycle, WeeklyLeaderboardEntry


@admin.register(User)
class UserAdmin(admin.ModelAdmin):
    list_display = ['id', 'username', 'avatar_preview', 'email', 'balance', 'points', 'is_admin', 'created_at']
    list_filter = ['is_admin', 'created_at']
    search_fields = ['username', 'email']
    readonly_fields = ['avatar_preview']

    def avatar_preview(self, obj):
        if not obj.avatar:
            return ''
        try:
            return format_html('<img src="{}" style="height:48px;border-radius:4px;" />', obj.avatar.url)
        except Exception:
            return ''

    avatar_preview.short_description = 'Avatar'


@admin.register(Game)
class GameAdmin(admin.ModelAdmin):
    list_display = ['id', 'name', 'category', 'icon_preview', 'input_type', 'is_active', 'created_at']
    list_filter = ['is_active', 'category', 'input_type']
    search_fields = ['id', 'name']
    readonly_fields = ['icon_preview']
    inlines = []

    def icon_preview(self, obj):
        if not obj.icon_path:
            return ''
        try:
            return format_html('<img src="{}" style="height:48px;"/>', obj.icon_path.url)
        except Exception:
            return ''

    icon_preview.short_description = 'Icon'


# Inline for packages to edit packages directly on Game admin page
class PackageInline(admin.TabularInline):
    model = Package
    extra = 1
    fields = ['name', 'name_ar', 'name_en', 'price', 'is_active', 'provider_service_id', 'note', 'note_ar', 'note_en', 'sort_order']

# attach inline to GameAdmin
GameAdmin.inlines = [PackageInline]


@admin.register(Category)
class CategoryAdmin(admin.ModelAdmin):
    list_display = ['id', 'name', 'image_preview', 'is_active', 'sort_order']
    list_filter = ['is_active']
    search_fields = ['name']
    readonly_fields = ['image_preview']

    def image_preview(self, obj):
        if not obj.image:
            return ''
        try:
            return format_html('<img src="{}" style="height:48px;"/>', obj.image.url)
        except Exception:
            return ''

    image_preview.short_description = 'Image'


@admin.register(Transaction)
class TransactionAdmin(admin.ModelAdmin):
    list_display = ['id', 'user', 'game', 'player_identifier', 'amount', 'status', 'created_at']
    list_filter = ['status', 'created_at', 'game']
    search_fields = ['user__username', 'player_identifier']

    def save_model(self, request, obj, form, change):
        if change:
            old_obj = Transaction.objects.get(pk=obj.pk)
            if old_obj.status == 'Pending' and obj.status == 'Failed':
                # Refund points
                obj.user.points += obj.amount
                obj.user.save()
                
                # Send push notification
                from dashboard.models import Notification
                from dashboard.firebase_service import send_push_notification, update_transaction_status_in_firestore
                
                notif = Notification.objects.create(
                    title='فشل طلب الشحن',
                    body=f'نعتذر، لم يتم تنفيذ طلبك لـ {obj.game.name}. تم إرجاع {obj.amount} نقطة إلى حسابك.',
                    target_user=obj.user,
                    notification_type='system',
                    related_id=obj.id
                )
                if obj.user.fcm_token:
                    send_push_notification(obj.user.fcm_token, notif.title, notif.body, {'type': 'system', 'related_id': str(obj.id), 'target_user_id': str(obj.user.id)})
                    
            elif old_obj.status == 'Pending' and obj.status == 'Completed':
                from dashboard.models import Notification
                from dashboard.firebase_service import send_push_notification, update_transaction_status_in_firestore
                
                notif = Notification.objects.create(
                    title='تم تنفيذ الشحن!',
                    body=f'تم تنفيذ طلبك لـ {obj.game.name} بنجاح!',
                    target_user=obj.user,
                    notification_type='system',
                    related_id=obj.id
                )
                if obj.user.fcm_token:
                    send_push_notification(obj.user.fcm_token, notif.title, notif.body, {'type': 'system', 'related_id': str(obj.id), 'target_user_id': str(obj.user.id)})
                    
            if change and old_obj and old_obj.status != obj.status:
                from dashboard.firebase_service import update_transaction_status_in_firestore
                update_transaction_status_in_firestore(obj.id, obj.status, obj.delivery_code)
                    
        super().save_model(request, obj, form, change)


@admin.register(AdView)
class AdViewAdmin(admin.ModelAdmin):
    list_display = ['id', 'user', 'viewed_at']
    list_filter = ['viewed_at']
    search_fields = ['user__username']


@admin.register(Setting)
class SettingAdmin(admin.ModelAdmin):
    list_display = ['key', 'value']
    search_fields = ['key']

@admin.register(OfferwallTransaction)
class OfferwallTransactionAdmin(admin.ModelAdmin):
    list_display = ('user', 'amount', 'event_id', 'created_at')
    search_fields = ('user__username', 'event_id')


@admin.register(GameRewardSession)
class GameRewardSessionAdmin(admin.ModelAdmin):
    list_display = ('user', 'game_key', 'status', 'score', 'leaderboard_points', 'reward_points', 'started_at')
    list_filter = ('status', 'game_key')
    search_fields = ('user__username', 'session_token')


@admin.register(WeeklyLeaderboardCycle)
class WeeklyLeaderboardCycleAdmin(admin.ModelAdmin):
    list_display = ('week_key', 'ends_at', 'prize_1st', 'prize_2nd', 'prize_3rd', 'settled', 'settled_at')
    list_filter = ('settled',)


@admin.register(WeeklyLeaderboardEntry)
class WeeklyLeaderboardEntryAdmin(admin.ModelAdmin):
    list_display = ('week_key', 'user', 'score', 'wins_count', 'updated_at')
    list_filter = ('week_key',)
    search_fields = ('user__username',)
