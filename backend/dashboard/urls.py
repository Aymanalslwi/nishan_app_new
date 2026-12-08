from django.urls import path
from . import views

urlpatterns = [
    path('login/', views.admin_login, name='admin_login'),
    path('logout/', views.admin_logout, name='admin_logout'),
    path('', views.dashboard_home, name='dashboard_home'),
    path('overview-partial/', views.dashboard_overview_partial, name='dashboard_overview_partial'),
    path('users/', views.users_list, name='dashboard_users'),
    path('users/<int:user_id>/details/', views.dashboard_user_details, name='dashboard_user_details'),
    path('users/<int:user_id>/action/', views.dashboard_user_action, name='dashboard_user_action'),
    path('users/add/', views.user_add, name='dashboard_user_add'),
    path('users/recharge/', views.user_recharge, name='dashboard_user_recharge'),
    path('users/delete/<int:user_id>/', views.user_delete, name='dashboard_user_delete'),
    
    # Promo Codes
    path('promo-codes/', views.promo_code_list, name='promo_code_list'),
    path('promo-codes/create/', views.promo_code_create, name='promo_code_create'),
    path('promo-codes/<int:pk>/edit/', views.promo_code_update, name='promo_code_update'),
    path('promo-codes/<int:pk>/delete/', views.promo_code_delete, name='promo_code_delete'),

    path('transactions/', views.transactions_list, name='dashboard_transactions'),
    path('transactions/update/<int:tx_id>/', views.transaction_update, name='dashboard_transaction_update'),
    path('transactions/export/', views.export_transactions_csv, name='dashboard_transactions_export'),

    
    path('feedback/', views.feedback_view, name='dashboard_feedback'),
    path('feedback/resolve/<int:feedback_id>/', views.feedback_resolve, name='dashboard_feedback_resolve'),
    
    path('settings/', views.settings_view, name='dashboard_settings'),
    path('settings/save/', views.settings_save, name='dashboard_settings_save'),

    # New Pages
    path('games/', views.games_apps_view, name='dashboard_games'),
    path('games/add/', views.game_add, name='dashboard_game_add'),
    path('games/edit/<str:game_id>/', views.game_edit, name='dashboard_game_edit'),
    path('games/delete/<str:game_id>/', views.game_delete, name='dashboard_game_delete'),
    path('games/bulk-move/', views.games_bulk_move, name='dashboard_games_bulk_move'),
    
    path('packages/add/', views.package_add, name='dashboard_package_add'),
    path('packages/edit/<int:pkg_id>/', views.package_edit, name='dashboard_package_edit'),
    path('packages/delete/<int:pkg_id>/', views.package_delete, name='dashboard_package_delete'),
    
    path('promotions/add/', views.promotion_add, name='dashboard_promotion_add'),
    path('promotions/edit/<int:promo_id>/', views.promotion_edit, name='dashboard_promotion_edit'),
    path('promotions/delete/<int:promo_id>/', views.promotion_delete, name='dashboard_promotion_delete'),
    
    path('categories/add/', views.category_add, name='dashboard_category_add'),
    path('categories/edit/<int:cat_id>/', views.category_edit, name='dashboard_category_edit'),
    path('categories/delete/<int:cat_id>/', views.category_delete, name='dashboard_category_delete'),
    path('financials/', views.financials_view, name='dashboard_financials'),
    path('ads/', views.ads_management_view, name='dashboard_ads'),
    # Support
    path('support/', views.support_tickets_view, name='support_tickets'),
    path('support/fetch/', views.support_fetch, name='support_fetch'),
    path('support/reply/<int:ticket_id>/', views.support_reply, name='support_reply'),
    path('support/close/<int:ticket_id>/', views.support_close_admin, name='dashboard_support_close'),
    path('support/read/<int:ticket_id>/', views.support_mark_read, name='dashboard_support_read'),
    
    # Notifications
    path('notifications/', views.notifications_admin, name='dashboard_notifications'),
    path('notifications/delete/<int:notif_id>/', views.notification_delete, name='dashboard_notification_delete'),
    
    # User Search JSON API
    path('users/search/', views.search_users_json, name='search_users_json'),
]
