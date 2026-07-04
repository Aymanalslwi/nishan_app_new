import os

auth_file = r"lib\screens\auth_screen.dart"

with open(auth_file, "r", encoding="utf-8") as f:
    content = f.read()

replacements = {
    "'الرجاء إدخال بريد إلكتروني صحيح أولاً'": "context.tr('enter_valid_email_first')",
    "'تم إرسال رمز التحقق للبريد الإلكتروني\$devInfo'": "context.tr('otp_sent_success') + devInfo",
    "'(رمز التجربة: \${result['dev_code']})'": "context.tr('dev_code_prefix').replace('{code}', str(result['dev_code']))",
    "'فشل إرسال الرمز'": "context.tr('otp_send_failed')",
    "'فشل تسجيل الدخول'": "context.tr('login_failed')",
    "'كلمتا المرور غير متطابقتين'": "context.tr('passwords_do_not_match')",
    "'الرجاء الضغط على زر (إرسال) لاستلام رمز التحقق أولاً'": "context.tr('please_send_otp_first')",
    "'فشل إنشاء الحساب'": "context.tr('register_failed')",
    "'فشل تسجيل الدخول بواسطة جوجل'": "context.tr('google_sign_in_failed')",
    "'مرحباً بك في نيشان 👋'": "context.tr('welcome_to_nishan')",
    "'أنشئ حسابك وابدأ الآن'": "context.tr('create_account_start_now')",
    "'اسم المستخدم أو البريد الإلكتروني'": "context.tr('username_or_email')",
    "'اسم المستخدم'": "context.tr('username')",
    "'هذا الحقل مطلوب'": "context.tr('field_required')",
    "'البريد الإلكتروني'": "context.tr('email')",
    "'البريد الإلكتروني مطلوب'": "context.tr('email_required')",
    "'يرجى إدخال بريد إلكتروني صحيح'": "context.tr('enter_valid_email')",
    "'رمز التحقق (المرسل للإيميل)'": "context.tr('otp_code_label')",
    "'مطلوب'": "context.tr('required')",
    "'$_countdown ث'": "'$_countdown ${context.tr('seconds_short')}'",
    "'إعادة إرسال'": "context.tr('resend')",
    "'إرسال'": "context.tr('send')",
    "'كلمة المرور'": "context.tr('password')",
    "'الرجاء إدخال كلمة المرور'": "context.tr('password_required')",
    "'تأكيد كلمة المرور'": "context.tr('confirm_password')",
    "'الرجاء تأكيد كلمة المرور'": "context.tr('confirm_password_required')",
    "'تسجيل الدخول'": "context.tr('login_button')",
    "'إنشاء حساب'": "context.tr('register_button')",
    "'أو المتابعة بواسطة'": "context.tr('or_continue_with')",
    "'ليس لديك حساب؟  إنشاء حساب'": "context.tr('no_account_register')",
    "'لديك حساب بالفعل؟  تسجيل الدخول'": "context.tr('have_account_login')",
    "'تخطي كزائر'": "context.tr('continue_as_guest')"
}

# Special fix for the devInfo part
content = content.replace(" ' (رمز التجربة: ${result['dev_code']})'", " ' ${context.tr('dev_code_prefix')} ${result['dev_code']}'")

for old, new in replacements.items():
    content = content.replace(old, new)

if "import '../l10n/app_translations.dart';" not in content:
    content = content.replace("import '../utils/notifications.dart';", "import '../utils/notifications.dart';\nimport '../l10n/app_translations.dart';")

with open(auth_file, "w", encoding="utf-8") as f:
    f.write(content)

print("Auth screen translation completed.")
