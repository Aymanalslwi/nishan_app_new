import os
import re

files_to_replace = {
    r"lib\widgets\points_success_dialog.dart": {
        "'نقطة'": "context.tr('point_suffix')",
        "'مضاعفة الجائزة (شاهد إعلان)'": "context.tr('double_reward_ad')",
        "'شاهد إعلان لربح 1 نقطة'": "context.tr('watch_ad_1_point')",
        "'متابعة'": "context.tr('continue_button')",
        "'تم الحصول على النقاط بنجاح'": "context.tr('points_obtained_success')",
        "'خطأ في الاتصال، تعذر الحصول على المكافأة'": "context.tr('connection_error_reward')",
        "'عجلة الحظ'": "context.tr('lucky_wheel_title')",
        "'تحدي الأبطال'": "context.tr('head_soccer_title')",
        "'إكس أو'": "context.tr('tic_tac_toe_title')",
        "'بطاقة الخدش'": "context.tr('scratch_card_title')"
    },
    r"lib\utils\notifications.dart": {
        "'نجاح'": "context.tr('success_title')",
        "'تنبيه'": "context.tr('warning_title')",
        "'معلومات'": "context.tr('info_title')",
        "'خطأ'": "context.tr('error_title')"
    }
}

for file_path, replacements in files_to_replace.items():
    if not os.path.exists(file_path):
        continue
        
    with open(file_path, "r", encoding="utf-8") as f:
        content = f.read()
        
    for old, new in replacements.items():
        content = content.replace(old, new)
        
    if "import '../l10n/app_translations.dart';" not in content:
        content = content.replace("import '../utils/app_theme.dart';", "import '../utils/app_theme.dart';\nimport '../l10n/app_translations.dart';")
        content = content.replace("import 'app_theme.dart';", "import 'app_theme.dart';\nimport '../l10n/app_translations.dart';")
        
    with open(file_path, "w", encoding="utf-8") as f:
        f.write(content)

print("Utils translation completed.")
