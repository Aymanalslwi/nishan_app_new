import requests
import base64
import json
import os
import re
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

    @staticmethod
    def _build_headers(username, api_key):
        auth_str = f"{username}:{api_key}"
        auth_b64 = base64.b64encode(auth_str.encode('utf-8')).decode('utf-8')
        return {
            'Authorization': f'Basic {auth_b64}',
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
            'Accept': 'application/json, text/plain, */*'
        }

    @classmethod
    def get_balance(cls):
        username, api_key, mock_mode = cls._get_credentials()
        if mock_mode or not username or not api_key:
            return 0.0

        try:
            response = requests.post(
                'https://megatec-center.com/api/rest.php',
                data={'request': 'balance'},
                headers=cls._build_headers(username, api_key),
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
    def _extract_order_id(cls, obj, depth=0):
        """Recursively extract a scalar provider order ID without stringifying dicts/lists."""
        if depth > 4 or obj is None:
            return ''
        if isinstance(obj, dict):
            # Prefer explicit order ID keys first
            preferred_keys = ('order_id', 'orderid', 'order', 'id', 'OrderID', 'OrderId', 'ID', 'reference_id')
            for key in preferred_keys:
                if key in obj:
                    val = obj[key]
                    if isinstance(val, (int, str)) and not isinstance(val, bool) and str(val).strip():
                        return str(val).strip()
                    if isinstance(val, dict):
                        nested = cls._extract_order_id(val, depth + 1)
                        if nested:
                            return nested
            # Case-insensitive fallback
            for k, val in obj.items():
                kl = str(k).lower()
                if kl in ('order_id', 'orderid', 'order', 'id'):
                    if isinstance(val, (int, str)) and not isinstance(val, bool) and str(val).strip():
                        return str(val).strip()
                if isinstance(val, (dict, list)):
                    nested = cls._extract_order_id(val, depth + 1)
                    if nested:
                        return nested
        elif isinstance(obj, list):
            for item in obj[:10]:
                nested = cls._extract_order_id(item, depth + 1)
                if nested:
                    return nested
        return ''

    @classmethod
    def place_order(cls, package, player_identifier, reference_id):
        username, api_key, mock_mode = cls._get_credentials()
        if mock_mode or not username or not api_key:
            return {
                'status': 'success',
                'order_id': f'MOCK-{reference_id}',
                'order_status': 'Completed',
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
                headers=cls._build_headers(username, api_key),
                timeout=25
            )

            if response.status_code == 200:
                resp_json = response.json()
                order_id = cls._extract_order_id(resp_json)
                is_ok = (resp_json.get('status') is True) or (bool(order_id) and resp_json.get('status') is not False)
                if is_ok:
                    delivery_code = cls._find_delivery_code(resp_json)
                    classified = cls._classify_order_response(resp_json, order_id, is_neworder=True)
                    immediate_status = classified.get('status', 'Pending')
                    if delivery_code and immediate_status == 'Pending':
                        immediate_status = 'Completed'
                    return {
                        'status': 'success',
                        'order_id': order_id,
                        'order_status': immediate_status,
                        'delivery_code': delivery_code,
                        'message': resp_json.get('message', 'تم إرسال الطلب لميجا سنتر بنجاح'),
                        'raw_response': response.text
                    }
                else:
                    raw_msg = str(resp_json.get('message', ''))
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

    # Explicit order-level status keywords
    _FAIL_WORDS = [
        'fail', 'cancel', 'refuse', 'reject', 'refund', 'declin', 'abort',
        'ملغ', 'مرفوض', 'رفض', 'فشل', 'لم يتم', 'مسترجع', 'مرتجع'
    ]
    _PENDING_WORDS = [
        'pend', 'wait', 'process', 'progress', 'queue', 'hold', 'open', 'in_progress', 'in progress',
        'قيد', 'انتظار', 'معالجة', 'جاري', 'جديد', 'معلق'
    ]
    _SUCCESS_WORDS = [
        'complete', 'done', 'success', 'accept', 'finish', 'deliver', 'approve', 'paid', 'ready',
        'replied', 'sent', 'fulfill', 'active', 'ok',
        'مكتمل', 'تم التنفيذ', 'تم الشحن', 'تم التسليم', 'تم التفعيل', 'تم بنجاح',
        'تفعيل', 'مقبول', 'ناجح', 'نجاح', 'منفذ', 'منجز', 'مشحون', 'تسليم', 'موافق', 'جاهز'
    ]
    # API lookup errors that must NOT falsely mark a real order as Failed/Refunded
    _LOOKUP_ERROR_PHRASES = [
        'inavlid order', 'invalid order', 'not found', 'rate limit', 'too many',
        'timeout', 'temporarily', 'maintenance', 'try again', "can't handle"
    ]
    # Numeric status codes commonly returned by DHRU / MegaTec PHP REST APIs
    _NUMERIC_PENDING = {'0', '1'}
    _NUMERIC_SUCCESS = {'2', '4'}
    _NUMERIC_FAILED = {'3', '5'}

    @classmethod
    def _matches_word(cls, text, word):
        if len(word) <= 3 and word.isascii():
            return re.search(rf'\b{re.escape(word)}\b', text) is not None
        return word in text

    @classmethod
    def _collect_status_values(cls, obj, found, depth=0):
        """Recursively collect (priority, value_str, is_numeric) from status/state/result fields."""
        if depth > 4:
            return
        if isinstance(obj, dict):
            for key, value in obj.items():
                k = str(key).lower()
                # Skip HTTP-level code like {"code": 200} at top level
                if depth == 0 and k == 'code' and str(value) in ('200', '201', '400', '401', '403', '404', '500', '502', '503'):
                    continue
                if any(w in k for w in ('order_status', 'orderstatus', 'order_state', 'state', 'status', 'result')):
                    is_specific = k != 'status' or depth > 0
                    priority = 0 if is_specific else 1
                    if isinstance(value, bool):
                        continue
                    if isinstance(value, int):
                        found.append((priority, str(value), True))
                    elif isinstance(value, str) and value.strip():
                        val_clean = value.strip().lower()
                        found.append((priority, val_clean, val_clean.isdigit()))
                    elif isinstance(value, (dict, list)):
                        cls._collect_status_values(value, found, depth + 1)
                elif isinstance(value, (dict, list)):
                    cls._collect_status_values(value, found, depth + 1)
        elif isinstance(obj, list):
            for item in obj[:20]:
                cls._collect_status_values(item, found, depth + 1)

    @classmethod
    def _find_delivery_code(cls, obj, depth=0):
        if depth > 4:
            return None
        if isinstance(obj, dict):
            for key in ('code', 'serial', 'pin', 'cards', 'card', 'voucher', 'key', 'replay', 'reply', 'delivery_code', 'result_code'):
                v = obj.get(key)
                if v is None or isinstance(v, bool):
                    continue
                # Ignore HTTP status codes like {"code": 200} or {"code": 400}
                if key == 'code' and depth == 0 and str(v).strip() in ('200', '201', '400', '401', '403', '404', '500', '502', '503'):
                    continue
                if isinstance(v, (str, int)) and str(v).strip():
                    val_str = str(v).strip()
                    # Ignore generic status-only words stored in reply/code
                    if val_str.lower() in ('ok', 'true', 'false', 'pending', 'waiting', 'processing', 'none', 'null'):
                        continue
                    return val_str
                if isinstance(v, (list, dict)) and v:
                    return json.dumps(v, ensure_ascii=False)
            for v in obj.values():
                if isinstance(v, (dict, list)):
                    r = cls._find_delivery_code(v, depth + 1)
                    if r:
                        return r
        elif isinstance(obj, list):
            for item in obj[:20]:
                r = cls._find_delivery_code(item, depth + 1)
                if r:
                    return r
        return None

    @classmethod
    def _classify_order_response(cls, resp_json, order_id, is_neworder=False):
        message = ''
        if isinstance(resp_json, dict):
            message = str(resp_json.get('message') or resp_json.get('msg') or '')
            if resp_json.get('status') is False or resp_json.get('error'):
                err_text = str(resp_json.get('message') or resp_json.get('error') or '').strip()
                err_lower = err_text.lower()
                # Do NOT treat API lookup errors (e.g., transient error / invalid ID lookup) as a definitive order failure
                if any(p in err_lower for p in cls._LOOKUP_ERROR_PHRASES):
                    logger.warning(f"MegaCenter lookup error for order {order_id}: {err_text}")
                    return {'status': 'Pending', 'lookup_error': True, 'message': err_text or 'تعذر التحقق من حالة الطلب حالياً'}
                if any(cls._matches_word(err_lower, w) for w in cls._FAIL_WORDS):
                    return {'status': 'Failed', 'message': err_text or 'تم رفض الطلب من المزود'}
                return {'status': 'Pending', 'lookup_error': True, 'message': err_text or 'الطلب قيد المعالجة'}

        found = []
        cls._collect_status_values(resp_json, found)
        # Specific keys (order_status, state, nested status) first; top-level generic 'status' last
        found.sort(key=lambda x: x[0])

        for _priority, text, is_numeric in found:
            if is_numeric:
                if text in cls._NUMERIC_FAILED:
                    return {'status': 'Failed', 'message': message or 'تم إلغاء الطلب من المزود'}
                if text in cls._NUMERIC_PENDING:
                    return {'status': 'Pending', 'message': message or 'الطلب قيد المعالجة'}
                if text in cls._NUMERIC_SUCCESS:
                    return {
                        'status': 'Completed',
                        'delivery_code': cls._find_delivery_code(resp_json),
                        'message': message or 'تم تنفيذ الطلب بنجاح'
                    }
                continue

            if any(cls._matches_word(text, w) for w in cls._FAIL_WORDS):
                return {'status': 'Failed', 'message': message or 'تم إلغاء الطلب من المزود'}
            if any(cls._matches_word(text, w) for w in cls._PENDING_WORDS) or text == 'new':
                return {'status': 'Pending', 'message': message or 'الطلب قيد المعالجة'}
            if any(cls._matches_word(text, w) for w in cls._SUCCESS_WORDS) or 'تم' in text:
                return {
                    'status': 'Completed',
                    'delivery_code': cls._find_delivery_code(resp_json),
                    'message': message or 'تم تنفيذ الطلب بنجاح'
                }

        # Fallback for orderstatus: if no explicit status field matched, inspect delivery code & message
        if not is_neworder:
            delivery_code = cls._find_delivery_code(resp_json)
            if delivery_code:
                return {
                    'status': 'Completed',
                    'delivery_code': delivery_code,
                    'message': message or 'تم تنفيذ الطلب بنجاح'
                }
            msg_lower = message.lower()
            if msg_lower:
                if any(cls._matches_word(msg_lower, w) for w in cls._FAIL_WORDS):
                    return {'status': 'Failed', 'message': message}
                if any(cls._matches_word(msg_lower, w) for w in cls._PENDING_WORDS):
                    return {'status': 'Pending', 'message': message}
                if any(cls._matches_word(msg_lower, w) for w in cls._SUCCESS_WORDS):
                    return {'status': 'Completed', 'delivery_code': None, 'message': message}

        return {'status': 'Pending', 'message': message or 'الطلب قيد المعالجة'}

    @classmethod
    def check_order_status(cls, order_id):
        username, api_key, mock_mode = cls._get_credentials()
        if mock_mode or not username or not api_key:
            return {
                'status': 'Pending',
                'message': 'وضع التجربة نشط'
            }

        clean_order_id = str(order_id).strip()
        if not clean_order_id:
            return {'status': 'Pending', 'lookup_error': True, 'message': 'معرف الطلب فارغ'}

        # Recover order_id if raw JSON was previously stored in provider_response
        if clean_order_id.startswith('{'):
            try:
                parsed_raw = json.loads(clean_order_id)
                recovered = cls._extract_order_id(parsed_raw)
                if recovered:
                    clean_order_id = recovered
            except Exception:
                pass

        try:
            payload = {
                'request': 'orderstatus',
                'id': clean_order_id,
            }

            response = requests.post(
                'https://megatec-center.com/api/rest.php',
                data=payload,
                headers=cls._build_headers(username, api_key),
                timeout=15
            )

            if response.status_code == 200:
                resp_json = response.json()
                result = cls._classify_order_response(resp_json, clean_order_id, is_neworder=False)
                if result['status'] == 'Pending':
                    logger.warning(f"MegaCenter order {clean_order_id} still Pending. Raw: {response.text[:500]}")
                else:
                    logger.info(f"MegaCenter order {clean_order_id} -> {result['status']}")
                return result
            return {
                'status': 'Pending',
                'lookup_error': True,
                'message': f'HTTP Error {response.status_code}'
            }
        except Exception as e:
            logger.error(f"MegaCenter check_order_status error for {clean_order_id}: {e}")
            return {
                'status': 'Pending',
                'lookup_error': True,
                'message': str(e)
            }
