import random
import logging
from ..models import OTPVerification
from django.core.mail import send_mail
from django.conf import settings

logger = logging.getLogger(__name__)

class EmailService:
    @staticmethod
    def generate_otp():
        """Generate a 6-digit numeric OTP code"""
        return str(random.randint(100000, 999999))

    @staticmethod
    def send_otp(email):
        """
        Sends an OTP code via Email.
        In development: Prints the code to the console for testing.
        In production: Sends an actual email using Django's email backend.
        """
        email = str(email or '').strip().lower()
        if not email:
            return {'status': 'error', 'message': 'يرجى إدخال بريد إلكتروني صحيح'}
        code = EmailService.generate_otp()
        
        # Save or update verification record in DB
        otp_record, created = OTPVerification.objects.update_or_create(
            email=email,
            defaults={'code': code}
        )

        # ----------------- DEVELOPMENT SIMULATION -----------------
        msg = f"\n" \
              f"====================================================\n" \
              f"📧 [EMAIL GATEWAY SIMULATOR] Sending OTP to: {email}\n" \
              f"💬 Message: Your verification code for NISHAN is: {code}\n" \
              f"====================================================\n"
        logger.info(f"Email OTP generated for {email}")
        # -----------------------------------------------------------

        # ----------------- PRODUCTION INTEGRATIONS (BREVO API) -----------------
        try:
            import os
            import requests
            from django.conf import settings
            api_key = os.environ.get("BREVO_API_KEY") or getattr(settings, "CONFIG", {}).get("BREVO_API_KEY", "")
            if not api_key:
                raise Exception("BREVO_API_KEY is not configured")
            brevo_url = "https://api.brevo.com/v3/smtp/email"
            headers = {
                "accept": "application/json",
                "content-type": "application/json",
                "api-key": api_key
            }
            payload = {
                "sender": {
                    "name": "Nishan App",
                    "email": "nyshan999999@gmail.com"
                },
                "to": [
                    {
                        "email": email
                    }
                ],
                "subject": "رمز التحقق الخاص بك لـ NISHAN",
                "htmlContent": f"""
                <div style="direction: rtl; text-align: right; font-family: sans-serif; padding: 20px; background-color: #f4f4f4; border-radius: 8px;">
                    <h2 style="color: #58a6ff; margin-top: 0;">مرحباً بك في نيشان!</h2>
                    <p style="font-size: 16px; color: #333;">رمز التحقق الخاص بك لتفعيل الحساب هو:</p>
                    <div style="background-color: #ffffff; padding: 15px; border-radius: 4px; display: inline-block; font-size: 24px; font-weight: bold; color: #d4af37; border: 1px solid #ddd; letter-spacing: 2px;">
                        {code}
                    </div>
                    <p style="font-size: 14px; color: #666; margin-top: 20px;">يرجى عدم مشاركة هذا الرمز مع أي شخص.</p>
                </div>
                """
            }
            res = requests.post(brevo_url, json=payload, headers=headers, timeout=15)
            res_data = res.json()
            if res.status_code not in [200, 201, 202]:
                raise Exception(res_data.get('message', 'Failed to send email via Brevo API'))
        except Exception as e:
            logger.error(f"Failed to send email via Brevo to {email}: {e}")
            return {
                'status': 'error',
                'message': 'تعذر إرسال رمز التحقق حالياً، يرجى المحاولة بعد قليل أو استخدام تسجيل الدخول بحساب Google.'
            }
        
        return {
            'status': 'success',
            'message': 'Verification code sent successfully'
        }

    @staticmethod
    def verify_otp(email, code):
        """Verify if the code entered matches the email"""
        try:
            clean_email = str(email or '').strip().lower()
            record = OTPVerification.objects.filter(email__iexact=clean_email).first()
            if not record:
                return False
            if record.code == str(code).strip():
                # Delete after verification to prevent replay attacks
                record.delete()
                return True
        except OTPVerification.DoesNotExist:
            return False
        return False
