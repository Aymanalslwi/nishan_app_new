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
    def _get_cached_settings(keys, cache_prefix, use_cache=True):
        from django.core.cache import cache
        from ..cache_utils import get_config_version

        try:
            cache_key = f"{cache_prefix}_v{get_config_version()}"
            cached = cache.get(cache_key) if use_cache else None
            if cached is None:
                from ..models import Setting
                cached = {
                    s.key: (s.value or '').strip()
                    for s in Setting.objects.filter(key__in=keys)
                }
                cache.set(cache_key, cached, timeout=15)
            return cached
        except Exception:
            return {}

    @classmethod
    def _get_credentials(cls, use_cache=True):
        rows = cls._get_cached_settings(['MEGA_CENTER_USERNAME', 'MEGA_CENTER_API_KEY'], 'mega_creds', use_cache=use_cache)
        db_user = rows.get('MEGA_CENTER_USERNAME', '')
        db_key = rows.get('MEGA_CENTER_API_KEY', '')

        env_user = (os.environ.get("MEGA_CENTER_USERNAME") or "").strip()
        env_key = (os.environ.get("MEGA_CENTER_API_KEY") or "").strip()
        mock_mode_str = os.environ.get("MOCK_MODE")

        config = {}
        config_path = os.path.join(settings.BASE_DIR, 'config.json')
        if os.path.exists(config_path):
            try:
                with open(config_path, 'r', encoding='utf-8') as f:
                    config = json.load(f)
            except Exception:
                pass

        username = db_user or env_user or str(config.get("MEGA_CENTER_USERNAME") or "").strip()
        api_key = db_key or env_key or str(config.get("MEGA_CENTER_API_KEY") or "").strip()
        if env_user and env_key:
            mock_mode = mock_mode_str.lower() == 'true' if mock_mode_str else False
        else:
            mock_mode = mock_mode_str.lower() == 'true' if mock_mode_str else bool(config.get("MOCK_MODE", True))
        return username, api_key, mock_mode

    @classmethod
    def _get_transport_config(cls, use_cache=True):
        """Return optional (relay_url, relay_secret, proxy_url) from DB Setting or env."""
        keys = ['MEGA_CENTER_RELAY_URL', 'MEGA_CENTER_RELAY_SECRET', 'MEGA_CENTER_PROXY_URL']
        rows = cls._get_cached_settings(keys, 'mega_transport', use_cache=use_cache)

        def _pick(key):
            if key in rows:
                return rows[key]
            return (os.environ.get(key) or '').strip()

        relay_url = _pick('MEGA_CENTER_RELAY_URL')
        if relay_url and not relay_url.startswith(('https://', 'http://')):
            relay_url = ''
        relay_secret = _pick('MEGA_CENTER_RELAY_SECRET')
        proxy_url = _pick('MEGA_CENTER_PROXY_URL')
        if proxy_url and not proxy_url.startswith(('https://', 'http://')):
            proxy_url = ''
        return relay_url, relay_secret, proxy_url

    @classmethod
    def _post_rest(cls, payload, username, api_key, timeout=15, use_cache=True):
        """Send a REST request to Mega Center directly, via secure Relay, or via HTTP Proxy."""
        headers = cls._build_headers(username, api_key)
        relay_url, relay_secret, proxy_url = cls._get_transport_config(use_cache=use_cache)
        if relay_url:
            if relay_secret:
                headers['X-Relay-Secret'] = relay_secret
            return requests.post(relay_url, data=payload, headers=headers, timeout=timeout)
        if proxy_url:
            return requests.post(
                'https://megatec-center.com/api/rest.php',
                data=payload,
                headers=headers,
                proxies={'http': proxy_url, 'https': proxy_url},
                timeout=timeout,
            )
        return requests.post(
            'https://megatec-center.com/api/rest.php',
            data=payload,
            headers=headers,
            timeout=timeout,
        )

    @staticmethod
    def get_outbound_ip(timeout=3.5):
        """Fetch this server's current public IPv4 outbound IP address."""
        for url in ('https://api4.ipify.org', 'https://ipv4.icanhazip.com', 'https://ifconfig.me/ip'):
            try:
                r = requests.get(url, headers={'User-Agent': 'curl/8.0'}, timeout=timeout)
                if r.status_code == 200:
                    ip = r.text.strip()
                    if re.match(r'^(\d{1,3}\.){3}\d{1,3}$', ip):
                        return ip
            except Exception:
                continue
        return ''

    @classmethod
    def check_connection_health(cls, timeout=6):
        """Return live Mega Center API status, balance, HTTP status, outbound IP, and transport mode."""
        outbound_ip = cls.get_outbound_ip(timeout=3.5)
        relay_url, _, proxy_url = cls._get_transport_config(use_cache=False)
        transport_mode = 'relay' if relay_url else ('proxy' if proxy_url else 'direct')
        username, api_key, mock_mode = cls._get_credentials(use_cache=False)
        if mock_mode:
            return {'ok': False, 'mock_mode': True, 'status_code': None, 'balance': 0.0, 'outbound_ip': outbound_ip, 'transport_mode': transport_mode, 'message': 'وضع التجربة نشط (MOCK_MODE=True)'}
        if not username or not api_key:
            return {'ok': False, 'mock_mode': False, 'status_code': None, 'balance': 0.0, 'outbound_ip': outbound_ip, 'transport_mode': transport_mode, 'message': 'بيانات MEGA_CENTER_USERNAME أو MEGA_CENTER_API_KEY مفقودة'}
        try:
            response = cls._post_rest({'request': 'balance'}, username, api_key, timeout=timeout, use_cache=False)
            resp_json = {}
            try:
                resp_json = response.json()
            except Exception:
                pass
            if response.status_code == 200 and resp_json.get('status') is True:
                return {
                    'ok': True,
                    'mock_mode': False,
                    'status_code': 200,
                    'balance': float(resp_json.get('balance', 0.0)),
                    'outbound_ip': outbound_ip,
                    'transport_mode': transport_mode,
                    'message': 'متصل بميجا سنتر بنجاح',
                }
            msg = str(resp_json.get('message') or response.text[:160] or f'HTTP {response.status_code}').strip()
            return {
                'ok': False,
                'mock_mode': False,
                'status_code': response.status_code,
                'balance': 0.0,
                'outbound_ip': outbound_ip,
                'transport_mode': transport_mode,
                'message': msg,
            }
        except Exception as e:
            return {'ok': False, 'mock_mode': False, 'status_code': None, 'balance': 0.0, 'outbound_ip': outbound_ip, 'transport_mode': transport_mode, 'message': str(e)}

    @staticmethod
    def _classify_api_error(raw_msg, status_code=200):
        """Map Mega Center JSON or HTTP failure into an actionable, honest Arabic message."""
        raw_clean = str(raw_msg or '').strip()
        raw_lower = raw_clean.lower()
        if status_code in (401, 403) or any(tok in raw_lower for tok in ('invalid  user', 'invalid user', 'unauthorized', 'invalid key', 'user / key', 'ip')):
            return 'خطأ مصادقة مزود الشحن (Invalid User/Key أو تقييد IP) — تم إرجاع النقاط تلقائياً.'
        if 'balance' in raw_lower or 'رصيد' in raw_clean or 'insufficient' in raw_lower:
            return 'عذراً، الخدمة غير متوفرة مؤقتاً (رصيد المزود غير كافٍ)، يرجى المحاولة لاحقاً.'
        if any(tok in raw_lower for tok in ('id', 'player', 'parameter', 'wrong', 'معرف', 'حساب')):
            return 'معرف اللاعب غير صحيح، يرجى التحقق من البيانات المدخلة.'
        if status_code != 200:
            return f'حدث خطأ مؤقت من مزود الخدمة (HTTP {status_code}). يرجى المحاولة لاحقاً.'
        return 'عذراً، تعذر معالجة الطلب من مزود الخدمة حالياً، يرجى التواصل مع الدعم.'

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
            response = cls._post_rest({'request': 'balance'}, username, api_key, timeout=10)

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
    def _resolve_contact_mobile(cls, user_phone=None):
        """Resolve a valid contact mobile number for Mega Center services requiring an auxiliary mobile field."""
        raw = re.sub(r'[^\d+]+', '', str(user_phone or '').strip())
        if len(re.sub(r'\D+', '', raw)) >= 8:
            return raw
        rows = cls._get_cached_settings(['SUPPORT_WHATSAPP'], 'mega_contact')
        fallback = re.sub(r'[^\d+]+', '', str(rows.get('SUPPORT_WHATSAPP') or '').strip())
        if len(re.sub(r'\D+', '', fallback)) >= 8:
            return fallback
        return '967770622872'

    @classmethod
    def _build_order_payload(cls, package, player_identifier, reference_id, user_phone=None):
        """Build Mega Center neworder payload matching live Requires fields for every game."""
        payload = {
            'request': 'neworder',
            'service': package.provider_service_id,
            'reference': reference_id,
        }

        game_id = str(getattr(package.game, 'id', '') or '').strip().lower()
        input_type = getattr(package.game, 'input_type', 'id') or 'id'
        clean_ident = str(player_identifier or '').strip()

        if input_type == 'none':
            # Digital Card / PIN — Mega Center expects no player_id
            return payload

        if game_id == 'tiktok_coins':
            # App accepts 2+ char TikTok username or phone; Mega Center expects 'mobile'
            if clean_ident:
                payload['mobile'] = clean_ident
                payload['player_id'] = clean_ident
        elif input_type == 'phone':
            payload['mobile'] = clean_ident
        elif input_type == 'email':
            # Supercell games (Clash of Clans, Boom Beach, Hay Day) require both email + mobile
            payload['email'] = clean_ident
            payload['mobile'] = cls._resolve_contact_mobile(user_phone)
        else:
            payload['player_id'] = clean_ident
            if game_id == 'lords_mobile':
                payload['mobile'] = cls._resolve_contact_mobile(user_phone)
        return payload

    @classmethod
    def place_order(cls, package, player_identifier, reference_id, user_phone=None):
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
            payload = cls._build_order_payload(package, player_identifier, reference_id, user_phone=user_phone)

            response = cls._post_rest(payload, username, api_key, timeout=25)

            resp_json = {}
            try:
                resp_json = response.json()
            except Exception:
                pass

            if response.status_code == 200 and isinstance(resp_json, dict) and resp_json:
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

            raw_msg = str(resp_json.get('message') or response.text[:250] or '') if isinstance(resp_json, dict) else response.text[:250]
            logger.error(
                f"MegaCenter place_order rejected HTTP {response.status_code} service={package.provider_service_id}: {raw_msg}"
            )
            return {
                'status': 'error',
                'message': cls._classify_api_error(raw_msg, status_code=response.status_code),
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

            response = cls._post_rest(payload, username, api_key, timeout=15)

            resp_json = {}
            try:
                resp_json = response.json()
            except Exception:
                pass

            if response.status_code == 200 and isinstance(resp_json, dict) and resp_json:
                result = cls._classify_order_response(resp_json, clean_order_id, is_neworder=False)
                if result['status'] == 'Pending':
                    logger.warning(f"MegaCenter order {clean_order_id} still Pending. Raw: {response.text[:500]}")
                else:
                    logger.info(f"MegaCenter order {clean_order_id} -> {result['status']}")
                return result
            raw_err = str(resp_json.get('message') or response.text[:200]) if isinstance(resp_json, dict) else response.text[:200]
            logger.error(f"MegaCenter check_order_status HTTP {response.status_code} for {clean_order_id}: {raw_err}")
            return {
                'status': 'Pending',
                'lookup_error': True,
                'message': f'HTTP {response.status_code}: {raw_err}'
            }
        except Exception as e:
            logger.error(f"MegaCenter check_order_status error for {clean_order_id}: {e}")
            return {
                'status': 'Pending',
                'lookup_error': True,
                'message': str(e)
            }
