from django.urls import path
from . import views

from . import admin_views

urlpatterns = [
    # Health & Config
    path('health', views.health_check, name='health'),
    path('config', views.get_config, name='get_config'),
    
    # Auth
    path('auth/send-otp', views.send_otp, name='send_otp'),
    path('auth/register', views.register, name='register'),
    path('auth/login', views.login, name='login'),
    path('auth/google', views.google_auth, name='google_auth'),
    path('auth/guest', views.guest_mode, name='guest'),
    
    # User
    path('user/profile', views.get_profile, name='profile'),
    path('user/update', views.update_user, name='update_user'),
    path('user/change-password', views.change_password, name='change_password'),
    path('user/delete', views.delete_account, name='delete_account'),
    
    path('games', views.get_games, name='games'),
    path('debug-mega/<str:order_id>', views.debug_mega_center, name='debug_mega_center'),
    path('debug-txs', views.debug_txs, name='debug_txs'),
    
    # Marketing & Referrals
    path('marketing/apply-code', views.apply_promo_code, name='apply_promo_code'),
    # Categories
    path('categories', views.get_categories, name='categories'),
    
    # Transactions
    path('transactions', views.get_transactions, name='get_transactions'),
    path('transactions/<int:tx_id>/status', views.get_transaction_status, name='get_transaction_status'),
    path('transactions/create', views.create_transaction, name='create_transaction'),
    
    # Rewards
    path('rewards/ad-config', views.ad_config, name='ad_config'),
    path('rewards/status', views.rewards_hub_status, name='rewards_hub_status'),
    path('rewards/leaderboard', views.weekly_leaderboard, name='weekly_leaderboard'),
    path('rewards/session/start', views.start_game_session, name='start_game_session'),
    path('rewards/session/win', views.record_game_win, name='record_game_win'),
    path('rewards/session/claim', views.claim_game_session, name='claim_game_session'),
    path('rewards/claim-daily-bonus', views.claim_daily_20_bonus, name='claim_daily_20_bonus'),
    path('rewards/track-interstitial', views.track_interstitial_ad, name='track_interstitial_ad'),
    path('rewards/tickets-status', views.tickets_status, name='tickets_status'),
    path('rewards/claim-ticket', views.claim_ticket, name='claim_ticket'),
    path('rewards/claim-bonus-tickets', views.claim_bonus_tickets, name='claim_bonus_tickets'),
    path('rewards/play-game', views.play_game, name='play_game'),
    path('rewards/claim-streak', views.claim_streak, name='claim_streak'),
    path('rewards/convert', views.convert_points, name='convert_points'),
    path('rewards/point-transactions', views.get_point_transactions, name='point_transactions'),
    
    # Debug
    path('debug/state', views.debug_state, name='debug_state'),
    
    # Support
    path('support/tickets', views.support_tickets_list, name='support_tickets_list'),
    path('support/tickets/create', views.support_create_ticket, name='support_create_ticket'),
    path('support/chat/<int:ticket_id>', views.support_chat, name='support_chat'),
    path('support/send/<int:ticket_id>', views.support_send, name='support_send'),
    path('support/close/<int:ticket_id>', views.support_close, name='support_close'),
    path('support/delete/<int:ticket_id>', views.support_delete, name='support_delete'),
    
    # Notifications
    path('notifications', views.get_notifications, name='get_notifications'),
    path('notifications/<int:notification_id>/read', views.mark_notification_read, name='mark_notification_read'),
    path('notifications/<int:notification_id>/delete', views.delete_notification, name='delete_notification'),
    path('update_fcm_token/', views.update_fcm_token, name='update_fcm_token'),
    
    # Admin APIs (Token Auth)
    path('admin/stats', admin_views.admin_stats, name='api_admin_stats'),
    path('admin/users', admin_views.admin_users, name='api_admin_users'),
    path('admin/users/<int:target_user_id>/action', admin_views.admin_user_action, name='api_admin_user_action'),
    path('admin/games', admin_views.admin_games, name='api_admin_games'),
    path('admin/games/save', admin_views.admin_games_save, name='api_admin_games_save'),
    path('admin/notify', admin_views.admin_notify, name='api_admin_notify'),
    path('admin/financials', admin_views.admin_financials, name='api_admin_financials'),
    path('admin/ads', admin_views.admin_ads, name='api_admin_ads'),
    path('admin/support', admin_views.admin_support, name='api_admin_support'),
    path('admin/settings', admin_views.admin_settings, name='api_admin_settings'),
    path('admin/orders', admin_views.admin_orders, name='api_admin_orders'),
    path('admin/orders/<int:order_id>/action', admin_views.admin_order_action, name='api_admin_order_action'),
    
    # Sync prices webhook
    path('sync-prices', views.sync_prices_webhook, name='sync_prices_webhook'),
    
    # Ad Networks Webhooks
    path('webhooks/ironsource/', views.ironsource_webhook, name='ironsource_webhook'),
]
