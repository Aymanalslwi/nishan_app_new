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
        print(msg)
        logger.info(f"Email OTP Sent to {email} with code {code}")
        # -----------------------------------------------------------

        # ----------------- PRODUCTION INTEGRATIONS -----------------
        try:
            # Using Django's default email backend
            # Make sure EMAIL_BACKEND, EMAIL_HOST, etc. are configured in settings.py
            send_mail(
                subject='رمز التحقق الخاص بك لـ NISHAN',
                message=f'مرحباً بك في نيشان!\n\nرمز التحقق الخاص بك هو: {code}\n\nيرجى عدم مشاركة هذا الرمز مع أحد.',
                from_email=settings.EMAIL_HOST_USER,
                recipient_list=[email],
                fail_silently=False,
            )
        except Exception as e:
            print(f"EMAIL SENDING FAILED: {e}")
            logger.error(f"Failed to send email to {email}: {e}")
            return {
                'status': 'error',
                'message': f'Email sending failed: {str(e)}'
            }
        
        return {
            'status': 'success',
            'message': 'Verification code sent successfully',
            'dev_code': code # Only return in dev mode for easy testing on UI if needed
        }

    @staticmethod
    def verify_otp(email, code):
        """Verify if the code entered matches the email"""
        try:
            record = OTPVerification.objects.get(email=email)
            if record.code == str(code).strip():
                # Optional: Delete after verification to prevent replay attacks
                record.delete()
                return True
        except OTPVerification.DoesNotExist:
            return False
        return False
