import requests
import base64
import json
import os
import logging
from django.conf import settings

logger = logging.getLogger(__name__)

class MegaCenterService:
    @staticmethod
    def _get_credentials():
        username = os.environ.get("MEGA_CENTER_USERNAME")
        api_key = os.environ.get("MEGA_CENTER_API_KEY")
        mock_mode_str = os.environ.get("MOCK_MODE")
        
        if username and api_key:
            mock_mode = mock_mode_str.lower() == 'true' if mock_mode_str else False
            return username, api_key, mock_mode

        config_path = os.path.join(settings.BASE_DIR, 'config.json')
        config = {}
        if os.path.exists(config_path):
            try:
                with open(config_path, 'r', encoding='utf-8') as f:
                    config = json.load(f)
            except Exception:
                pass
        return config.get("MEGA_CENTER_USERNAME"), config.get("MEGA_CENTER_API_KEY"), config.get("MOCK_MODE", True)

    @classmethod
    def get_balance(cls):
        username, api_key, mock_mode = cls._get_credentials()
        if mock_mode or not username or not api_key:
            return 0.0

        try:
            auth_str = f"{username}:{api_key}"
            auth_bytes = auth_str.encode('utf-8')
            auth_b64 = base64.b64encode(auth_bytes).decode('utf-8')

            headers = {
                'Authorization': f'Basic {auth_b64}',
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                'Accept': 'application/json, text/plain, */*'
            }

            payload = {
                'request': 'balance'
            }

            response = requests.post(
                'https://megatec-center.com/api/rest.php',
                data=payload,
                headers=headers,
                timeout=10
            )

            if response.status_code == 200:
                resp_json = response.json()
                if resp_json.get('status') is True:
                    return float(resp_json.get('balance', 0.0))
            return 0.0
        except Exception as e:
            logger.error(f"MegaCenter get_balance error: {e}")
            return 0.0

    @classmethod
    def place_order(cls, package, player_identifier, reference_id):
        username, api_key, mock_mode = cls._get_credentials()
        if mock_mode or not username or not api_key:
            return {
                'status': 'success',
                'order_id': f'MOCK-{reference_id}',
                'message': 'تم شحن الطلب تجريبياً بنجاح (وضع التجربة نشط)',
                'delivery_code': 'MOCK-CODE-987654321',
                'is_mock': True
            }

        if not package.provider_service_id:
            return {
                'status': 'error',
                'message': 'هذه الباقة غير مرتبطة بمعرف خدمة صالح في ميجا سنتر'
            }

        try:
            auth_str = f"{username}:{api_key}"
            auth_bytes = auth_str.encode('utf-8')
            auth_b64 = base64.b64encode(auth_bytes).decode('utf-8')

            headers = {
                'Authorization': f'Basic {auth_b64}',
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                'Accept': 'application/json, text/plain, */*'
            }

            payload = {
                'request': 'neworder',
                'service': package.provider_service_id,
                'reference': reference_id,
            }

            # Map the input type based on game configuration
            input_type = package.game.input_type
            if input_type == 'id':
                payload['player_id'] = player_identifier
            elif input_type == 'phone':
                payload['mobile'] = player_identifier
            elif input_type == 'email':
                payload['email'] = player_identifier
            else:
                if player_identifier:
                    payload['player_id'] = player_identifier

            response = requests.post(
                'https://megatec-center.com/api/rest.php',
                data=payload,
                headers=headers,
                timeout=25
            )

            if response.status_code == 200:
                resp_json = response.json()
                if resp_json.get('status') is True:
                    order_id = resp_json.get('id') or resp_json.get('order_id')
                    return {
                        'status': 'success',
                        'order_id': str(order_id) if order_id else '',
                        'message': resp_json.get('message', 'تم إرسال الطلب لميجا سنتر بنجاح'),
                        'raw_response': response.text
                    }
                else:
                    raw_msg = resp_json.get('message', '')
                    raw_msg_lower = raw_msg.lower()
                    if 'balance' in raw_msg_lower or 'رصيد' in raw_msg or 'insufficient' in raw_msg_lower:
                        friendly_msg = 'عذراً، الخدمة غير متوفرة مؤقتاً، يرجى المحاولة لاحقاً.'
                    elif 'id' in raw_msg_lower or 'player' in raw_msg_lower or 'parameter' in raw_msg_lower or 'wrong' in raw_msg_lower or 'معرف' in raw_msg or 'حساب' in raw_msg:
                        friendly_msg = 'معرف اللاعب غير صحيح، يرجى التحقق من البيانات المدخلة.'
                    else:
                        friendly_msg = 'عذراً، تعذر معالجة الطلب من مزود الخدمة حالياً، يرجى التواصل مع الدعم.'
                    return {
                        'status': 'error',
                        'message': friendly_msg,
                        'raw_response': response.text
                    }
            else:
                return {
                    'status': 'error',
                    'message': 'حدث خطأ في الاتصال بالخادم. يرجى المحاولة لاحقاً.',
                    'raw_response': response.text
                }
        except Exception as e:
            logger.error(f"MegaCenter place_order error: {e}")
            return {
                'status': 'error',
                'message': 'حدث خطأ أثناء الاتصال بمزود الخدمة. يرجى المحاولة لاحقاً.'
            }

    @classmethod
    def check_order_status(cls, order_id):
        username, api_key, mock_mode = cls._get_credentials()
        if mock_mode or not username or not api_key:
            return {
                'status': 'Pending',
                'message': 'وضع التجربة نشط'
            }

        try:
            auth_str = f"{username}:{api_key}"
            auth_bytes = auth_str.encode('utf-8')
            auth_b64 = base64.b64encode(auth_bytes).decode('utf-8')

            headers = {
                'Authorization': f'Basic {auth_b64}',
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                'Accept': 'application/json, text/plain, */*'
            }

            payload = {
                'request': 'orderstatus',
                'id': order_id
            }

            response = requests.post(
                'https://megatec-center.com/api/rest.php',
                data=payload,
                headers=headers,
                timeout=15
            )

            if response.status_code == 200:
                resp_json = response.json()
                if resp_json.get('status') is True:
                    state_raw = str(resp_json.get('order_status', '')).lower() or str(resp_json.get('status_name', '')).lower()
                    
                    if any(x in state_raw for x in ['complete', 'done', 'success', 'مكتمل', 'تم ', 'تفعيل']):
                        return {
                            'status': 'Completed',
                            'delivery_code': resp_json.get('code') or resp_json.get('serial') or resp_json.get('pin') or resp_json.get('cards'),
                            'message': resp_json.get('message', 'تم تنفيذ الطلب بنجاح')
                        }
                    elif any(x in state_raw for x in ['fail', 'cancel', 'refuse', 'ملغي', 'مرفوض', 'خطأ']):
                        return {
                            'status': 'Failed',
                            'message': resp_json.get('message', 'تم إلغاء الطلب من المزود')
                        }
                    else:
                        return {
                            'status': 'Pending',
                            'message': resp_json.get('message', 'الطلب قيد المعالجة')
                        }
                else:
                    return {
                        'status': 'Pending',
                        'message': resp_json.get('message', 'فشل الاستعلام من المزود')
                    }
            return {
                'status': 'Pending',
                'message': f'HTTP Error {response.status_code}'
            }
        except Exception as e:
            logger.error(f"MegaCenter check_order_status error: {e}")
            return {
                'status': 'Pending',
                'message': str(e)
            }
