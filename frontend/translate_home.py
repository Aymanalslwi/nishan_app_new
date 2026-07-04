import os

home_file = r"lib\screens\home_screen.dart"

with open(home_file, "r", encoding="utf-8") as f:
    content = f.read()

replacements = {
    "'الرئيسية'": "context.tr('home_nav')",
    "'السجل'": "context.tr('history_nav')",
    "'المكافآت'": "context.tr('rewards_nav')",
    "'حسابي'": "context.tr('profile_nav')",
    "'الأقسام'": "context.tr('categories_title')",
    "'مرحباً، زائر 👋'": "context.tr('welcome_guest')",
    "'مرحباً، ${user?.username ?? \"مستخدم\"} 👋'": "context.tr('welcome_user').replace('{user}', user?.username ?? context.tr('default_user'))",
    "'${NumberFormat.decimalPattern().format(user?.points ?? 0)} نقطة'": "'${NumberFormat.decimalPattern().format(user?.points ?? 0)} ${context.tr('points_suffix')}'",
    "'سجل دخولك لجمع النقاط'": "context.tr('login_to_collect_points')",
    "'لا توجد أقسام متاحة'": "context.tr('no_categories_available')",
    "'الرجاء تسجيل الدخول لإتمام عملية الشحن'": "context.tr('login_to_topup')"
}

for old, new in replacements.items():
    content = content.replace(old, new)

if "import '../l10n/app_translations.dart';" not in content:
    content = content.replace("import '../utils/notifications.dart';", "import '../utils/notifications.dart';\nimport '../l10n/app_translations.dart';")

with open(home_file, "w", encoding="utf-8") as f:
    f.write(content)

print("Home screen translation completed.")
