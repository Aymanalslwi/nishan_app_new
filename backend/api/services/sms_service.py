import random
import logging
from ..models import OTPVerification

logger = logging.getLogger(__name__)

class SMSService:
    @staticmethod
    def generate_otp():
        """Generate a 6-digit numeric OTP code"""
        return str(random.randint(100000, 999999))

    @staticmethod
    def send_otp(phone_number):
        """
        Sends an OTP code via SMS.
        In development: Prints the code to the console for testing without costing money.
        In production: You can uncomment the Twilio/Unifonic integration code below.
        """
        code = SMSService.generate_otp()
        
        # Save or update verification record in DB
        otp_record, created = OTPVerification.objects.update_or_create(
            phone_number=phone_number,
            defaults={'code': code}
        )

        # ----------------- DEVELOPMENT SIMULATION -----------------
        msg = f"\n" \
              f"====================================================\n" \
              f"📲 [SMS GATEWAY SIMULATOR] Sending OTP to: {phone_number}\n" \
              f"💬 Message: Your verification code for NISHAN is: {code}\n" \
              f"====================================================\n"
        print(msg)
        logger.info(f"SMS Sent to {phone_number} with code {code}")
        # -----------------------------------------------------------

        # ----------------- PRODUCTION INTEGRATIONS -----------------
        # Below are standard ways to send real SMS:
        #
        # OPTION A: Twilio integration
        # try:
        #     from twilio.rest import Client
        #     account_sid = 'YOUR_TWILIO_ACCOUNT_SID'
        #     auth_token = 'YOUR_TWILIO_AUTH_TOKEN'
        #     client = Client(account_sid, auth_token)
        #     message = client.messages.create(
        #         body=f"Your verification code for NISHAN is: {code}",
        #         from_='YOUR_TWILIO_PHONE_NUMBER',
        #         to=phone_number
        #     )
        # except Exception as e:
        #     logger.error(f"Failed to send via Twilio: {e}")
        #
        # OPTION B: Unifonic / Arab local gateway API
        # try:
        #     import requests
        #     requests.post("https://api.unifonic.com/rest/SMS/messages", data={
        #         "AppSid": "YOUR_APPSID",
        #         "Recipient": phone_number,
        #         "Body": f"Your verification code for NISHAN is: {code}"
        #     })
        # except Exception as e:
        #     logger.error(f"Failed to send via Unifonic: {e}")
        
        return {
            'status': 'success',
            'message': 'Verification code sent successfully',
            'dev_code': code # Only return in dev mode for easy testing on UI if needed
        }

    @staticmethod
    def verify_otp(phone_number, code):
        """Verify if the code entered matches the phone number"""
        try:
            record = OTPVerification.objects.get(phone_number=phone_number)
            if record.code == str(code).strip():
                # Optional: Delete after verification to prevent replay attacks
                record.delete()
                return True
        except OTPVerification.DoesNotExist:
            return False
        return False
