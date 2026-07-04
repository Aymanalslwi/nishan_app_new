import os
import re

def smart_replace(file_path, replacements):
    if not os.path.exists(file_path):
        print(f"File not found: {file_path}")
        return

    with open(file_path, 'r', encoding='utf-8') as f:
        content = f.read()

    original_content = content
    replaced_count = 0

    for ar_str, key in replacements.items():
        # Escape the arabic string for regex but allow flexible quotes
        escaped_ar = re.escape(ar_str)
        # Match single or double quotes around the arabic string
        pattern = r"['\"]" + escaped_ar + r"['\"]"
        
        # Function to return the replacement string
        def repl(match):
            nonlocal replaced_count
            replaced_count += 1
            return f"context.tr('{key}')"
            
        content = re.sub(pattern, repl, content)

    # Special handling for strings with variables
    special_replacements = {
        r"['\"]تم إرسال رمز التحقق للبريد الإلكتروني\['\"] \+ devInfo": "context.tr('otp_sent_success') + devInfo",
        r"['\"] \(رمز التجربة: \$\{result\['dev_code'\]\}\)['\"]": "context.tr('dev_code_prefix').replace('{code}', str(result['dev_code']))",
        r"['\"]مرحباً، \$\{user\?\.username \?\? \"مستخدم\"\} 👋['\"]": "context.tr('welcome_user').replaceAll('{user}', user?.username ?? context.tr('default_user'))",
        r"['\"]\$\{NumberFormat\.decimalPattern\(\)\.format\(user\?\.points \?\? 0\)\} نقطة['\"]": "'${NumberFormat.decimalPattern().format(user?.points ?? 0)} ${context.tr('point_suffix')}'",
        r"['\"]\$_countdown ث['\"]": "'$_countdown ${context.tr('seconds_short')}'",
        r"Text\(['\"]مرحباً،،،['\"]": "Text(context.tr('welcome_comma')",
        r"Text\(['\"]زائر['\"]": "Text(context.tr('guest_user')",
    }

    for pattern, replacement in special_replacements.items():
        def repl_special(match):
            nonlocal replaced_count
            replaced_count += 1
            return replacement
        content = re.sub(pattern, repl_special, content)

    if content != original_content:
        # Add import if needed
        if "import '../l10n/app_translations.dart';" not in content and "import '../../l10n/app_translations.dart';" not in content:
            # Simple heuristic: put it after material.dart
            content = content.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport '../l10n/app_translations.dart';")
            
        with open(file_path, 'w', encoding='utf-8') as f:
            f.write(content)
        print(f"Updated {file_path} ({replaced_count} replacements)")
    else:
        print(f"No changes made to {file_path}")

auth_replacements = {
    'الرجاء إدخال بريد إلكتروني صحيح أولاً': 'enter_valid_email_first',
    'فشل إرسال الرمز': 'otp_send_failed',
    'فشل تسجيل الدخول': 'login_failed',
    'كلمتا المرور غير متطابقتين': 'passwords_do_not_match',
    'الرجاء الضغط على زر (إرسال) لاستلام رمز التحقق أولاً': 'please_send_otp_first',
    'فشل إنشاء الحساب': 'register_failed',
    'فشل تسجيل الدخول بواسطة جوجل': 'google_sign_in_failed',
    'مرحباً بك في نيشان 👋': 'welcome_to_nishan',
    'أنشئ حسابك وابدأ الآن': 'create_account_start_now',
    'اسم المستخدم أو البريد الإلكتروني': 'username_or_email',
    'اسم المستخدم': 'username',
    'هذا الحقل مطلوب': 'field_required',
    'البريد الإلكتروني': 'email',
    'البريد الإلكتروني مطلوب': 'email_required',
    'يرجى إدخال بريد إلكتروني صحيح': 'enter_valid_email',
    'رمز التحقق (المرسل للإيميل)': 'otp_code_label',
    'مطلوب': 'required',
    'إعادة إرسال': 'resend',
    'إرسال': 'send',
    'كلمة المرور': 'password',
    'الرجاء إدخال كلمة المرور': 'password_required',
    'تأكيد كلمة المرور': 'confirm_password',
    'الرجاء تأكيد كلمة المرور': 'confirm_password_required',
    'تسجيل الدخول': 'login_button',
    'إنشاء حساب': 'register_button',
    'أو المتابعة بواسطة': 'or_continue_with',
    'ليس لديك حساب؟  إنشاء حساب': 'no_account_register',
    'لديك حساب بالفعل؟  تسجيل الدخول': 'have_account_login',
    'تخطي كزائر': 'continue_as_guest',
}

home_replacements = {
    'الرئيسية': 'home_nav',
    'السجل': 'history_nav',
    'المكافآت': 'rewards_nav',
    'حسابي': 'profile_nav',
    'الأقسام': 'categories_title',
    'مرحباً، زائر 👋': 'welcome_guest',
    'سجل دخولك لجمع النقاط': 'login_to_collect_points',
    'لا توجد أقسام متاحة': 'no_categories_available',
    'الرجاء تسجيل الدخول لإتمام عملية الشحن': 'login_to_topup',
}

settings_replacements = {
    'الإعدادات': 'settings_title',
    'الحساب': 'account_section',
    'الرصيد': 'balance_section',
    'المظهر': 'appearance_section',
    'اللغة': 'language_section',
    'معلومات': 'info_section',
    'خروج': 'logout_section',
    'تعديل الملف الشخصي': 'edit_profile',
    'تغيير كلمة المرور': 'change_password',
    'شراء تذاكر': 'buy_tickets',
    'الوضع الليلي': 'dark_mode',
    'لغة الواجهة': 'app_language',
    'عن التطبيق': 'about_app',
    'الاقتراحات والشكاوي': 'feedback_complaints',
    'تسجيل الخروج': 'logout',
    'رصيد النقاط': 'points_balance',
    'رصيد التذاكر': 'tickets_balance',
    'نسخ المعرف': 'copy_id',
    'معرف المستخدم': 'user_id_label',
    'تم نسخ المعرف بنجاح': 'id_copied_success',
    'مرحباً بك في تطبيق نيشان.\\n\\n': 'terms_intro',
    '١. جميع النقاط والتذاكر المحسوبة تخضع لسياسة التحقق التابعة لإدارة التطبيق.\\n': 'term_1',
    '٢. يمنع منعًا باتًا محاولة التلاعب بقيم الألعاب أو استخدام برامج الطرف الثالث.\\n': 'term_2',
    '٣. يحق للإدارة تجميد أو حظر أي حساب يخالف شروط الاستخدام دون سابق إنذار.\\n': 'term_3',
    '٤. الجوائز والمكافآت تعتمد على توفرها في المخزون وقد تتغير قيمتها في أي وقت.\\n': 'term_4',
    '٥. باستخدامك للتطبيق أنت توافق على جميع هذه الشروط.': 'term_5',
    'الشروط والأحكام': 'terms_conditions',
    'هل أنت متأكد من تسجيل الخروج؟': 'logout_confirmation',
    'إلغاء': 'cancel',
    'تأكيد': 'confirm',
    'العربية 🌐': 'arabic_lang',
    'English 🌐': 'english_lang',
    'إصدار': 'version_label',
    'يساعدك تطبيق نيشان على جمع النقاط وتحويلها إلى جوائز قيمة ضمن تجربة لعب ممتعة ومثيرة.': 'about_app_desc',
    'نحن نستمع إليك! أرسل لنا اقتراحاتك أو مشاكلك عبر البريد الإلكتروني:': 'feedback_desc',
    'أو تواصل معنا عبر وسائل التواصل الاجتماعي.': 'feedback_social_desc',
}

games_replacements = {
    'عجلة الحظ': 'lucky_wheel_title',
    'حدث خطأ': 'general_error',
    'ربحت في عجلة الحظ!': 'won_lucky_wheel',
    'حظ أوفر في المرة القادمة': 'better_luck_next_time',
    'لف العجلة': 'spin_wheel_button',
    '1 تذكرة': 'one_ticket_cost',
    'بطاقة الخدش': 'scratch_card_title',
    'ربحت في بطاقة الخدش!': 'won_scratch_card',
    'اخدش هنا': 'scratch_here',
    'امسح البطاقة لتربح': 'scratch_to_win',
    'إكس أو': 'tic_tac_toe_title',
    'انتصار رائع في اللعبة!': 'won_tic_tac_toe',
    'تعادل! محاولة جيدة': 'tie_tic_tac_toe',
    'لقد خسرت، حظاً أوفر!': 'loss_tic_tac_toe',
    'أنت': 'you_player',
    'البوت': 'bot_player',
    'يبدأ البوت باللعب...': 'bot_starts',
    'دورك': 'your_turn',
    'دور البوت': 'bot_turn',
    'انتهت اللعبة': 'game_over',
    'تحدي الأبطال': 'head_soccer_title',
    'حدث خطأ في إضافة النقاط': 'error_adding_points',
    'هدف تاريخي في تحدي الأبطال!': 'won_head_soccer',
    'مباراة قوية وانتهت بالتعادل!': 'tie_head_soccer',
    'غلبك البوت، العب مجدداً': 'loss_head_soccer',
    'تحدي كرة القدم': 'head_soccer_title',
    'بدء التحدي': 'start_challenge_button',
    'تذكرة واحدة': 'one_ticket_cost'
}

utils_replacements = {
    'مضاعفة الجائزة (شاهد إعلان)': 'double_reward_ad',
    'شاهد إعلان لربح 1 نقطة': 'watch_ad_1_point',
    'متابعة': 'continue_button',
    'تم الحصول على النقاط بنجاح': 'points_obtained_success',
    'خطأ في الاتصال، تعذر الحصول على المكافأة': 'connection_error_reward',
    'نجاح': 'success_title',
    'تنبيه': 'warning_title',
    'معلومات': 'info_title',
    'خطأ': 'error_title',
    'نقطة': 'point_suffix',
}

smart_replace(r"lib\screens\auth_screen.dart", auth_replacements)
smart_replace(r"lib\screens\home_screen.dart", home_replacements)
smart_replace(r"lib\screens\settings_screen.dart", settings_replacements)
smart_replace(r"lib\widgets\rewards\lucky_wheel_dialog.dart", games_replacements)
smart_replace(r"lib\widgets\rewards\scratch_card_dialog.dart", games_replacements)
smart_replace(r"lib\widgets\rewards\tic_tac_toe_dialog.dart", games_replacements)
smart_replace(r"lib\widgets\rewards\head_soccer_dialog.dart", games_replacements)
smart_replace(r"lib\widgets\points_success_dialog.dart", utils_replacements)
smart_replace(r"lib\utils\notifications.dart", utils_replacements)

print("Translation replacements completed.")
