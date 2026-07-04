import os
import re

file_path = r"lib\screens\settings_screen.dart"

with open(file_path, "r", encoding="utf-8") as f:
    content = f.read()

replacements = {
    "'الإعدادات'": "context.tr('settings_title')",
    "'الحساب'": "context.tr('account_section')",
    "'الرصيد'": "context.tr('balance_section')",
    "'المظهر'": "context.tr('appearance_section')",
    "'اللغة'": "context.tr('language_section')",
    "'معلومات'": "context.tr('info_section')",
    "'خروج'": "context.tr('logout_section')",
    "'تعديل الملف الشخصي'": "context.tr('edit_profile')",
    "'تغيير كلمة المرور'": "context.tr('change_password')",
    "'شراء تذاكر'": "context.tr('buy_tickets')",
    "'الوضع الليلي'": "context.tr('dark_mode')",
    "'لغة الواجهة'": "context.tr('app_language')",
    "'عن التطبيق'": "context.tr('about_app')",
    "'الاقتراحات والشكاوي'": "context.tr('feedback_complaints')",
    "'تسجيل الخروج'": "context.tr('logout')",
    "'رصيد النقاط'": "context.tr('points_balance')",
    "'رصيد التذاكر'": "context.tr('tickets_balance')",
    "'تذكرة'": "context.tr('ticket_suffix')",
    "'نقطة'": "context.tr('point_suffix')",
    "'نسخ المعرف'": "context.tr('copy_id')",
    "'معرف المستخدم'": "context.tr('user_id_label')",
    "'تم نسخ المعرف بنجاح'": "context.tr('id_copied_success')",
    "'مرحباً بك في تطبيق نيشان.\\n\\n'": "context.tr('terms_intro')",
    "'١. جميع النقاط والتذاكر المحسوبة تخضع لسياسة التحقق التابعة لإدارة التطبيق.\\n'": "context.tr('term_1')",
    "'٢. يمنع منعًا باتًا محاولة التلاعب بقيم الألعاب أو استخدام برامج الطرف الثالث.\\n'": "context.tr('term_2')",
    "'٣. يحق للإدارة تجميد أو حظر أي حساب يخالف شروط الاستخدام دون سابق إنذار.\\n'": "context.tr('term_3')",
    "'٤. الجوائز والمكافآت تعتمد على توفرها في المخزون وقد تتغير قيمتها في أي وقت.\\n'": "context.tr('term_4')",
    "'٥. باستخدامك للتطبيق أنت توافق على جميع هذه الشروط.'": "context.tr('term_5')",
    "'الشروط والأحكام'": "context.tr('terms_conditions')",
    "'هل أنت متأكد من تسجيل الخروج؟'": "context.tr('logout_confirmation')",
    "'إلغاء'": "context.tr('cancel')",
    "'تأكيد'": "context.tr('confirm')",
    "'العربية 🌐'": "context.tr('arabic_lang')",
    "'English 🌐'": "context.tr('english_lang')",
    "'إصدار'": "context.tr('version_label')",
    "'يساعدك تطبيق نيشان على جمع النقاط وتحويلها إلى جوائز قيمة ضمن تجربة لعب ممتعة ومثيرة.'": "context.tr('about_app_desc')",
    "'نحن نستمع إليك! أرسل لنا اقتراحاتك أو مشاكلك عبر البريد الإلكتروني:'": "context.tr('feedback_desc')",
    "'أو تواصل معنا عبر وسائل التواصل الاجتماعي.'": "context.tr('feedback_social_desc')"
}

for old, new in replacements.items():
    content = content.replace(old, new)

# Special fixes
content = content.replace("Text('مرحباً،،،'", "Text(context.tr('welcome_comma')")
content = content.replace("Text('زائر'", "Text(context.tr('guest_user')")

if "import '../l10n/app_translations.dart';" not in content:
    content = content.replace("import '../utils/notifications.dart';", "import '../utils/notifications.dart';\nimport '../l10n/app_translations.dart';")

with open(file_path, "w", encoding="utf-8") as f:
    f.write(content)

print("Settings screen translation completed.")
