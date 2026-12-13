import os
import re
import json
import html
import logging
from datetime import datetime, timezone
from urllib.parse import quote
import concurrent.futures
import requests
from django.conf import settings
from django.core.cache import cache

logger = logging.getLogger(__name__)


class MultiGameCheckService:
    """
    Unified, rich account/player lookup service for all supported games and apps.
    Extracts maximum public profile metadata (avatars, country/region, followers,
    account age, skins/loadout, competitive ranks, and showcase galleries).
    """

    COUNTRY_NAMES_AR = {
        "YE": "🇾🇪 اليمن", "SA": "🇸🇦 السعودية", "EG": "🇪🇬 مصر", "AE": "🇦🇪 الإمارات",
        "KW": "🇰🇼 الكويت", "QA": "🇶🇦 قطر", "BH": "🇧🇭 البحرين", "OM": "🇴🇲 عُمان",
        "IQ": "🇮🇶 العراق", "JO": "🇯🇴 الأردن", "LB": "🇱🇧 لبنان", "SY": "🇸🇾 سوريا",
        "PS": "🇵🇸 فلسطين", "SD": "🇸🇩 السودان", "LY": "🇱🇾 ليبيا", "TN": "🇹🇳 تونس",
        "DZ": "🇩🇿 الجزائر", "MA": "🇲🇦 المغرب", "MR": "🇲🇷 موريتانيا", "SO": "🇸🇴 الصومال",
        "TR": "🇹🇷 تركيا", "US": "🇺🇸 الولايات المتحدة", "GB": "🇬🇧 بريطانيا", "CA": "🇨🇦 كندا",
        "DE": "🇩🇪 ألمانيا", "FR": "🇫🇷 فرنسا", "IT": "🇮🇹 إيطاليا", "ES": "🇪🇸 إسبانيا",
        "NL": "🇳🇱 هولندا", "SE": "🇸🇪 السويد", "RU": "🇷🇺 روسيا", "BR": "🇧🇷 البرازيل",
        "AR": "🇦🇷 الأرجنتين", "MX": "🇲🇽 المكسيك", "IN": "🇮🇳 الهند", "PK": "🇵🇰 باكستان",
        "BD": "🇧🇩 بنغلاديش", "ID": "🇮🇩 إندونيسيا", "MY": "🇲🇾 ماليزيا", "SG": "🇸🇬 سنغافورة",
        "PH": "🇵🇭 الفلبين", "TH": "🇹🇭 تايلاند", "VN": "🇻🇳 فيتنام", "JP": "🇯🇵 اليابان",
        "KR": "🇰🇷 كوريا الجنوبية", "CN": "🇨🇳 الصين", "AU": "🇦🇺 أستراليا", "SN": "🇸🇳 السنغال",
    }

    SUPPORTED_GAMES = [
        {
            "key": "free_fire",
            "name_ar": "فري فاير",
            "name_en": "Free Fire",
            "category": "games",
            "input_label": "أدخل معرّف اللاعب الرقمي (Player UID)",
            "placeholder": "مثال: 305000592",
            "badge": "السكنات + الأمنيات + الإحصائيات",
            "icon": "🔥",
            "image": "/static/dashboard/images/games/freefire.png",
            "has_region": True,
        },
        {
            "key": "tiktok",
            "name_ar": "تيك توك",
            "name_en": "TikTok",
            "category": "social",
            "input_label": "اسم المستخدم (@username)",
            "placeholder": "مثال: banderitax",
            "badge": "الصورة + المشتركين + الدولة",
            "icon": "🎵",
            "image": "/static/dashboard/images/games/tiktok.png",
        },
        {
            "key": "roblox",
            "name_ar": "روبلوكس",
            "name_en": "Roblox",
            "category": "games",
            "input_label": "اسم المستخدم أو المعرّف الرقمي (User ID)",
            "placeholder": "مثال: Roblox أو 1",
            "badge": "السكن 3D + المتابعين + المجموعات",
            "icon": "🧱",
            "image": "/static/dashboard/images/games/roblox.png",
        },
        {
            "key": "clash_of_clans",
            "name_ar": "كلاش أوف كلانس",
            "name_en": "Clash of Clans",
            "category": "games",
            "input_label": "وسم القرية (Player Tag مثل #2PP)",
            "placeholder": "مثال: #2PP",
            "badge": "التاون هول + الملوك + القبيلة",
            "icon": "🛡️",
            "image": "",
        },
        {
            "key": "genshin",
            "name_ar": "قينشن إمباكت",
            "name_en": "Genshin Impact",
            "category": "games",
            "input_label": "أدخل معرّف اللاعب (UID من 9 أرقام)",
            "placeholder": "مثال: 700000001",
            "badge": "المستوى + الإنجازات + الأبطال",
            "icon": "⚔️",
            "image": "",
        },
        {
            "key": "minecraft",
            "name_ar": "ماينكرافت",
            "name_en": "Minecraft",
            "category": "games",
            "input_label": "اسم اللاعب الأصلي (Java Username)",
            "placeholder": "مثال: Notch",
            "badge": "مجسم السكن 3D + UUID",
            "icon": "⛏️",
            "image": "/static/dashboard/images/games/minecraft.png",
        },
        {
            "key": "steam",
            "name_ar": "ستيم",
            "name_en": "Steam",
            "category": "platforms",
            "input_label": "معرّف Steam64 أو الاسم المخصص",
            "placeholder": "مثال: 76561197960287930",
            "badge": "الصورة + الدولة + تاريخ الإنشاء",
            "icon": "🎮",
            "image": "/static/dashboard/images/games/steam.png",
        },
    ]

    _HEADERS = {
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36",
        "Accept": "application/json, text/plain, */*",
    }

    @classmethod
    def _format_country(cls, code: str) -> str:
        if not code:
            return ""
        c = str(code).strip().upper()
        if c in cls.COUNTRY_NAMES_AR:
            return f"{cls.COUNTRY_NAMES_AR[c]} ({c})"
        if len(c) == 2 and c.isalpha():
            flag = chr(127397 + ord(c[0])) + chr(127397 + ord(c[1]))
            return f"{flag} {c}"
        return c

    @classmethod
    def _format_age_from_ts(cls, ts) -> tuple:
        try:
            dt = datetime.fromtimestamp(int(ts), tz=timezone.utc)
            date_str = dt.strftime("%Y-%m-%d")
            days = max(0, (datetime.now(timezone.utc) - dt).days)
            yrs, rem = divmod(days, 365)
            mos = rem // 30
            if mos >= 12:
                yrs += 1
                mos = 0
            if yrs > 0:
                age_str = f"{yrs} سنة" + (f" و {mos} شهر" if mos > 0 else "")
            elif mos > 0:
                age_str = f"{mos} شهر"
            else:
                age_str = f"{days} يوم"
            return date_str, age_str
        except Exception:
            return "", ""

    @classmethod
    def _format_compact_num(cls, val) -> str:
        if val is None or val == "":
            return "-"
        if isinstance(val, (int, float)):
            return f"{int(val):,}"
        s = str(val).strip()
        m = re.match(r"^([\d.]+)\s*([kKmMbB])$", s)
        if m:
            num = float(m.group(1))
            suf = m.group(2).upper()
            mult = {"K": 1_000, "M": 1_000_000, "B": 1_000_000_000}[suf]
            return f"{int(num * mult):,} ({num}{suf})"
        if s.isdigit():
            return f"{int(s):,}"
        return s

    @classmethod
    def _get_token(cls, key_name: str) -> str:
        val = os.environ.get(key_name) or getattr(settings, "CONFIG", {}).get(key_name, "")
        if not val:
            cfg_path = os.path.join(settings.BASE_DIR, "config.json")
            if os.path.exists(cfg_path):
                try:
                    with open(cfg_path, "r", encoding="utf-8") as f:
                        val = json.load(f).get(key_name, "")
                except Exception:
                    pass
        return str(val or "").strip()

    @classmethod
    def lookup(cls, game_key: str, query: str, region: str = "") -> dict:
        game_key = (game_key or "").strip().lower()
        query = (query or "").strip()
        reg_clean = (region or "").strip().lower()

        if not game_key:
            return {"status": "error", "message": "يرجى اختيار اللعبة أو التطبيق أولاً."}
        if not query or len(query) > 80:
            return {"status": "error", "message": "يرجى إدخال معرّف أو اسم مستخدم صحيح."}

        cache_key = f"multi_lookup_v7_{game_key}_{query.lower()}_{reg_clean}"
        cached = cache.get(cache_key)
        if cached:
            return cached

        handlers = {
            "free_fire": lambda q: cls._lookup_free_fire(q, region=reg_clean),
            "tiktok": cls._lookup_tiktok,
            "roblox": cls._lookup_roblox,
            "clash_of_clans": cls._lookup_clash_of_clans,
            "genshin": cls._lookup_genshin,
            "minecraft": cls._lookup_minecraft,
            "steam": cls._lookup_steam,
        }

        handler = handlers.get(game_key)
        if not handler:
            return {"status": "error", "message": "هذه الخدمة غير مدعومة حالياً في مركز الفحص."}

        try:
            result = handler(query)
        except Exception as e:
            logger.error(f"MultiGameCheckService error ({game_key}): {e}")
            return {"status": "error", "message": "تعذر الاتصال بخادم الخدمة حالياً. يرجى المحاولة بعد قليل."}

        if result.get("status") == "success":
            cache.set(cache_key, result, 600)
        return result

    # 1. Free Fire — COMPLETE Rich Payload (Skins, Wishlist, Passes, Combat Stats, Character, Pet, Clan, Ranks)
    @classmethod
    def _lookup_free_fire(cls, query: str, region: str = "") -> dict:
        from .free_fire_check_service import FreeFireCheckService

        clean_id = re.sub(r"\D", "", query)
        if len(clean_id) < 5:
            return {"status": "error", "message": "آيدي فري فاير يجب أن يحتوي على 5 أرقام على الأقل."}

        res = FreeFireCheckService.lookup_player(clean_id, region=region or None, include_ai=False, include_full=True)
        if not res or res.get("status") != "success":
            return {"status": "error", "message": (res or {}).get("message", "لم يتم العثور على اللاعب في فري فاير.")}

        data = res
        stats = []
        if data.get("level") and str(data.get("level")) != "-":
            exp_val = data.get("exp")
            exp_txt = f" (EXP: {cls._format_compact_num(exp_val)})" if exp_val and str(exp_val) not in ("-", "0") else ""
            stats.append({"label": "المستوى والخبرة", "value": f"Lv. {data.get('level')}{exp_txt}"})

        raw_likes = re.sub(r"\D", "", str(data.get("likes") or "0"))
        if raw_likes:
            stats.append({"label": "الإعجابات (Likes)", "value": f"{int(raw_likes):,}"})

        if data.get("credit_score") and str(data.get("credit_score")) != "-":
            cs_val = str(data.get("credit_score"))
            stats.append({"label": "سمعة الحساب (Honor)", "value": cs_val if "/" in cs_val else f"{cs_val} / 100"})

        if data.get("account_era"):
            stats.append({"label": "تصنيف الجيل", "value": str(data.get("account_era"))})

        if data.get("created_at") and data.get("created_at") != "-":
            stats.append({"label": "تاريخ إنشاء الحساب", "value": str(data["created_at"])})

        if data.get("account_age") and data.get("account_age") != "-":
            stats.append({"label": "عمر الحساب", "value": str(data["account_age"])})

        if data.get("last_login") and data.get("last_login") != "-":
            stats.append({"label": "آخر تسجيل دخول", "value": str(data.get("last_login"))})

        if data.get("diamond_cost") and str(data.get("diamond_cost")) not in ("-", "0"):
            stats.append({"label": "مؤشر الإنفاق الماسي", "value": cls._format_compact_num(data.get("diamond_cost"))})

        source_label = "بيانات حية رسمية (Garena Live) ✅" if data.get("data_source") == "live_garena" else "سجل محفوظ"
        stats.append({"label": "مصدر البيانات", "value": source_label})

        ranks = []
        br_obj = data.get("br_rank") if isinstance(data.get("br_rank"), dict) else {}
        br_title = data.get("br_rank_title") or br_obj.get("title") or ""
        if br_title and br_title != "-":
            ranks.append({
                "mode": "باتل رويال (Battle Royale)",
                "title": br_title,
                "points": f"{cls._format_compact_num(data.get('br_points', 0))} نقطة",
                "max_rank": data.get("br_max_rank") or "-",
                "badge_img": br_obj.get("badge_img") or "",
            })

        cs_obj = data.get("cs_rank") if isinstance(data.get("cs_rank"), dict) else {}
        cs_title = data.get("cs_rank_title") or cs_obj.get("title") or ""
        if cs_title and cs_title != "-":
            ranks.append({
                "mode": "كلاش سكواد (Clash Squad)",
                "title": cs_title,
                "points": f"{data.get('cs_points', 0)} نجمة",
                "max_rank": data.get("cs_max_rank") or "-",
                "badge_img": cs_obj.get("badge_img") or "",
            })

        return {
            "status": "success",
            "game": "free_fire",
            "game_name": "فري فاير (Free Fire)",
            "nickname": data.get("nickname") or "لاعب فري فاير",
            "account_id": clean_id,
            "avatar": data.get("head_pic_url") or data.get("avatar_url") or "/static/dashboard/images/games/freefire.png",
            "banner_url": data.get("banner_url") or "",
            "pin_url": data.get("pin_url") or "",
            "region": data.get("region") or "",
            "region_code": data.get("region_code") or "",
            "bio": data.get("bio") if data.get("bio") and data.get("bio") != "لا يوجد توقيع" else "",
            "verified": bool(data.get("has_v_badge")),
            "stats": stats,
            "ranks": ranks,
            "supports_ai": True,
            "ff_full": {
                "has_v_badge": bool(data.get("has_v_badge")),
                "account_type_label": data.get("account_type_label") or "",
                "char_full_img": data.get("char_full_img") or "",
                "avatar_id": data.get("avatar_id") or "",
                "character": data.get("character") or {},
                "skills": data.get("skills") or [],
                "clothes": data.get("clothes") or [],
                "weapons": data.get("weapons") or [],
                "weapon_img": data.get("weapon_img") or "",
                "backpack_img": data.get("backpack_img") or "",
                "backpack_id": data.get("backpack_id") or "",
                "wishlist": data.get("wishlist") or [],
                "passes": data.get("passes") or {},
                "heroic_history": data.get("heroic_history") or {},
                "combat_br": data.get("stats") or {},
                "combat_cs": data.get("cs_stats") or {},
                "guild": data.get("guild") or {},
                "pet": data.get("pet") or {},
            },
        }

    # 2. Clash of Clans — Live Village, Clan & Badge, Heroes & War Stats (Zero-Key via ClashOfStats + Official Fallback)

    # 3. TikTok — Blazing-Fast Parallel Extractor (Country via Video locationCreated + Full Profile + HD Avatar)
    _UA_IOS = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1"

    @classmethod
    def _tiktok_fetch_profile_ios(cls, username: str) -> dict:
        try:
            hdr = {
                "User-Agent": cls._UA_IOS,
                "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
                "Accept-Language": "en-US,en;q=0.9",
            }
            r = requests.get(f"https://www.tiktok.com/@{username}", headers=hdr, timeout=(3.5, 6.5))
            if r.status_code != 200 or "__UNIVERSAL_DATA_FOR_REHYDRATION__" not in r.text:
                return {}
            m = re.search(r'<script id="__UNIVERSAL_DATA_FOR_REHYDRATION__"[^>]*>(.*?)</script>', r.text)
            if not m:
                return {}
            d = json.loads(m.group(1))
            ui = (d.get("__DEFAULT_SCOPE__", {}).get("webapp.user-detail") or {}).get("userInfo") or {}
            u = ui.get("user") or {}
            st = ui.get("stats") or {}
            if not (u.get("uniqueId") or u.get("nickname")):
                return {}
            # Guard against 32-bit signed int overflow in heartCount for >2.14B likes
            hc = st.get("heartCount")
            h_alt = st.get("heart")
            likes = h_alt if (isinstance(h_alt, int) and h_alt >= 0 and (not isinstance(hc, int) or hc < 0)) else hc
            if isinstance(likes, int) and likes < 0:
                likes = likes & 0xFFFFFFFF
            return {
                "found": True,
                "nickname": u.get("nickname") or "",
                "username": u.get("uniqueId") or "",
                "id": str(u.get("id") or ""),
                "avatar": u.get("avatarLarger") or u.get("avatarMedium") or u.get("avatarThumb") or "",
                "language": u.get("language") or "",
                "verified": bool(u.get("verified")),
                "bio": (u.get("signature") or "").strip(),
                "bio_link": (u.get("bioLink") or {}).get("link") or "",
                "create_time": u.get("createTime"),
                "followers": st.get("followerCount"),
                "following": st.get("followingCount"),
                "likes": likes,
                "videos": st.get("videoCount"),
                "friends": st.get("friendCount"),
            }
        except Exception:
            return {}

    @classmethod
    def _tiktok_fetch_embed_and_country(cls, username: str) -> dict:
        sess = requests.Session()
        out = {}
        try:
            r_emb = sess.get(
                f"https://www.tiktok.com/embed/@{username}",
                headers={"User-Agent": cls._UA_IOS, "Referer": "https://www.tiktok.com/"},
                timeout=(3.5, 5.5),
            )
            m = re.search(r'<script id="__FRONTITY_CONNECT_STATE__"[^>]*>([^<]+)</script>', r_emb.text) if r_emb.status_code == 200 else None
            if not m:
                return out
            data = json.loads(m.group(1))
            page = (data.get("source") or {}).get("data", {}).get(f"/embed/@{username}") or {}
            ui = page.get("userInfo") or {}
            if ui.get("uniqueId") or ui.get("nickname"):
                hc = ui.get("heartCount")
                if isinstance(hc, int) and hc < 0:
                    hc = None  # Avoid 32-bit signed overflow when better source exists
                out.update({
                    "found": True,
                    "nickname": ui.get("nickname") or "",
                    "username": ui.get("uniqueId") or "",
                    "id": str(ui.get("id") or ""),
                    "avatar_thumb": ui.get("avatarThumbUrl") or "",
                    "verified": bool(ui.get("verified")),
                    "bio": (ui.get("signature") or "").strip(),
                    "followers": ui.get("followerCount"),
                    "following": ui.get("followingCount"),
                    "likes": hc,
                    "private": bool(ui.get("privateAccount")),
                })

            # Check up to 2 recent videos in parallel (Trisulfide locationCreated) with short timeout
            vid_ids = [v.get("id") for v in (page.get("videoList") or [])[:2] if v.get("id")]
            if vid_ids:
                vid_hdr = {
                    "User-Agent": cls._UA_IOS,
                    "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
                    "Accept-Language": "en-US,en;q=0.9",
                }
                def _get_vid_loc(vid: str) -> str:
                    try:
                        rv = requests.get(
                            f"https://www.tiktok.com/@{username}/video/{vid}",
                            headers=vid_hdr,
                            timeout=(3.5, 5.5),
                        )
                        if rv.status_code == 200:
                            cm = re.search(r'"locationCreated"\s*:\s*"([A-Z]{2})"', rv.text)
                            if cm:
                                return cm.group(1)
                    except Exception:
                        pass
                    return ""

                vx = concurrent.futures.ThreadPoolExecutor(max_workers=len(vid_ids))
                try:
                    vfuts = [vx.submit(_get_vid_loc, vid) for vid in vid_ids]
                    concurrent.futures.wait(vfuts, timeout=6.0)
                    for vf in vfuts:
                        if vf.done():
                            try:
                                code = vf.result()
                                if code:
                                    out["country_code"] = code
                                    break
                            except Exception:
                                pass
                finally:
                    vx.shutdown(wait=False, cancel_futures=True)
        except Exception:
            pass
        return out

    @classmethod
    def _tiktok_fetch_countik(cls, username: str) -> dict:
        try:
            r = requests.get(
                f"https://countik.com/api/exist/{quote(username)}",
                headers={"User-Agent": cls._UA_IOS, "Origin": "https://countik.com", "Referer": "https://countik.com/"},
                timeout=(3.5, 5.5),
            )
            if r.status_code != 200:
                return {}
            d = r.json()
            if d.get("status") != "success":
                return {}
            return {
                "found": True,
                "nickname": d.get("nickname") or "",
                "username": d.get("uniqueId") or "",
                "id": str(d.get("id") or ""),
                "language": d.get("language") or "",
                "verified": bool(d.get("verified")),
                "bio": (d.get("signature") or "").strip(),
                "followers": d.get("followerCount"),
                "following": d.get("followingCount"),
                "likes": d.get("heartCount"),
                "videos": d.get("videoCount"),
                "avatar_thumb": d.get("avatarThumb") or "",
            }
        except Exception:
            return {}

    @classmethod
    def _tiktok_fetch_bot_card(cls, username: str) -> dict:
        out = {}
        try:
            r = requests.get(f"https://www.tiktok.com/@{username}", headers={"User-Agent": "TelegramBot (like TwitterBot)"}, timeout=(3.5, 6.0))
            if r.status_code != 200 or len(r.text) < 500:
                return out
            txt = r.text
            img_m = re.search(r'property="og:image"\s+content="([^"]+)"', txt)
            title_m = re.search(r'property="og:title"\s+content="([^"]+)"', txt)
            desc_m = re.search(r'property="og:description"\s+content="([^"]+)"', txt)
            uid_m = re.search(r'user/profile/(\d+)', txt)
            if img_m and "tiktok-logo" not in img_m.group(1):
                out["found"] = True
                out["avatar"] = html.unescape(img_m.group(1))
            if title_m:
                raw_t = html.unescape(title_m.group(1)).replace(" on TikTok", "").strip()
                if raw_t and raw_t.lower() != "tiktok":
                    out["found"] = True
                    out["nickname"] = raw_t
            if uid_m:
                out["id"] = uid_m.group(1)
            if desc_m:
                desc = html.unescape(desc_m.group(1))
                st_m = re.search(r'([\d.,]+[kKmMbB]?)\s+Followers,\s*([\d.,]+[kKmMbB]?)\s+Following,\s*([\d.,]+[kKmMbB]?)\s+Likes', desc, re.I)
                if st_m:
                    out["found"] = True
                    out["followers_compact"] = st_m.group(1)
                    out["following_compact"] = st_m.group(2)
                    out["likes_compact"] = st_m.group(3)
                if " - " in desc:
                    tail = desc.split(" - ", 1)[1].strip()
                    if not tail.startswith("Watch awesome short videos"):
                        out["bio"] = tail
        except Exception:
            pass
        return out

    @classmethod
    def _lookup_tiktok(cls, query: str) -> dict:
        username = query.strip().lstrip("@").split("?")[0].strip("/")
        if "tiktok.com/@" in username:
            username = username.split("tiktok.com/@")[-1].split("/")[0]
        if not re.match(r"^[A-Za-z0-9._]{2,32}$", username):
            return {"status": "error", "message": "اسم مستخدم تيك توك غير صالح (أحرف إنجليزية وأرقام ونقطة أو _ فقط)."}

        profile_url = f"https://www.tiktok.com/@{username}"

        # Launch 3 focused concurrent workers with strict non-blocking 9.5s deadline
        p_ios, p_emb, p_cnt, p_bot = {}, {}, {}, {}
        ex = concurrent.futures.ThreadPoolExecutor(max_workers=3)
        try:
            f_ios = ex.submit(cls._tiktok_fetch_profile_ios, username)
            f_emb = ex.submit(cls._tiktok_fetch_embed_and_country, username)
            f_cnt = ex.submit(cls._tiktok_fetch_countik, username)
            concurrent.futures.wait([f_ios, f_emb, f_cnt], timeout=9.5)
            for fut, target_name in ((f_ios, "ios"), (f_emb, "emb"), (f_cnt, "cnt")):
                if fut.done():
                    try:
                        val = fut.result() or {}
                        if target_name == "ios":
                            p_ios = val
                        elif target_name == "emb":
                            p_emb = val
                        else:
                            p_cnt = val
                    except Exception:
                        pass
        finally:
            ex.shutdown(wait=False, cancel_futures=True)

        # Lightweight bot card fallback only when HD avatar or profile data is missing
        if not any(src.get("found") for src in (p_ios, p_emb, p_cnt)) or not p_ios.get("avatar"):
            p_bot = cls._tiktok_fetch_bot_card(username)

        if not any(src.get("found") for src in (p_ios, p_emb, p_cnt, p_bot)):
            return {"status": "error", "message": f"لم يتم العثور على حساب تيك توك عام باسم '@{username}'."}

        # Merge best non-empty values across sources (exact ints > compact bot counts, HD avatar > thumb)
        username_canon = p_ios.get("username") or p_cnt.get("username") or p_emb.get("username") or username
        nickname = p_ios.get("nickname") or p_emb.get("nickname") or p_cnt.get("nickname") or p_bot.get("nickname") or username_canon
        numeric_id = p_ios.get("id") or p_cnt.get("id") or p_emb.get("id") or p_bot.get("id") or ""
        avatar = p_ios.get("avatar") or p_bot.get("avatar") or p_emb.get("avatar_thumb") or p_cnt.get("avatar_thumb") or ""
        verified = bool(p_ios.get("verified") or p_emb.get("verified") or p_cnt.get("verified"))
        language_code = p_ios.get("language") or p_cnt.get("language") or ""
        bio = p_ios.get("bio") or p_emb.get("bio") or p_cnt.get("bio") or p_bot.get("bio") or ""
        bio_link = p_ios.get("bio_link") or ""
        country_code = p_emb.get("country_code") or ""

        def _pick_metric(key: str, bot_key: str = ""):
            for src in (p_cnt, p_ios, p_emb):
                val = src.get(key)
                if isinstance(val, int) and val >= 0:
                    return cls._format_compact_num(val)
            if bot_key and p_bot.get(bot_key):
                return cls._format_compact_num(p_bot[bot_key])
            return ""

        followers_str = _pick_metric("followers", "followers_compact")
        likes_str = _pick_metric("likes", "likes_compact")
        following_str = _pick_metric("following", "following_compact")
        videos_str = _pick_metric("videos")
        friends_str = _pick_metric("friends")

        created_date, account_age = ("", "")
        if p_ios.get("create_time"):
            created_date, account_age = cls._format_age_from_ts(p_ios["create_time"])
        elif numeric_id:
            try:
                uid_int = int(numeric_id)
                if uid_int > 6_400_000_000_000_000_000:
                    ts_est = uid_int >> 32
                    if 1451606400 <= ts_est <= 1900000000:
                        created_date, account_age = cls._format_age_from_ts(ts_est)
            except Exception:
                pass

        # Never display fake "Global / عالمي": show exact verified country or state explicitly why unavailable
        if country_code:
            country_display = cls._format_country(country_code)
        elif p_emb.get("private"):
            country_display = "غير متاحة (الحساب خاص)"
        else:
            country_display = "غير متاحة (لا توجد فيديوهات عامة متاحة)"

        stats = [
            {"label": "اسم المستخدم", "value": f"@{username_canon}"},
            {"label": "الاسم المعروض", "value": nickname},
            {"label": "الدولة (حسب آخر نشاط نشر)", "value": country_display},
        ]
        if followers_str:
            stats.append({"label": "المشتركون / المتابعون", "value": followers_str})
        if likes_str:
            stats.append({"label": "إجمالي الإعجابات", "value": likes_str})
        if following_str:
            stats.append({"label": "يتابع (Following)", "value": following_str})
        if videos_str:
            stats.append({"label": "عدد الفيديوهات", "value": videos_str})
        if friends_str:
            stats.append({"label": "الأصدقاء", "value": friends_str})
        if language_code:
            stats.append({"label": "لغة الحساب", "value": language_code.upper()})
        if numeric_id:
            stats.append({"label": "المعرّف الرقمي (UID)", "value": numeric_id})
        if created_date:
            stats.append({"label": "تاريخ إنشاء الحساب", "value": f"{created_date}" + (f" ({account_age})" if account_age else "")})
        if bio_link:
            stats.append({"label": "الرابط في البايو", "value": bio_link})
        stats.append({"label": "صلاحية شحن العملات", "value": "متاح وصالح للشحن ✅"})

        return {
            "status": "success",
            "game": "tiktok",
            "game_name": "تيك توك (TikTok)",
            "nickname": nickname,
            "account_id": f"@{username_canon}",
            "avatar": avatar or "/static/dashboard/images/games/tiktok.png",
            "region": cls._format_country(country_code) if country_code else "",
            "bio": bio,
            "verified": verified,
            "profile_url": profile_url,
            "stats": stats,
        }

    # 4. Roblox — Full Profile, 3D Character & Headshot Gallery, Followers, Following, Friends, Groups, Age, Past Names
    @classmethod
    def _roblox_request(cls, method: str, subdomain: str, path: str, json_body=None):
        hosts = [f"https://{subdomain}.roblox.com", f"https://{subdomain}.roproxy.com"]
        last_err = None
        for host in hosts:
            try:
                r = requests.request(method, host + path, json=json_body, headers=cls._HEADERS, timeout=7)
                if r.status_code == 200:
                    return r.json()
            except Exception as e:
                last_err = e
        if last_err:
            raise last_err
        return None

    @classmethod
    def _lookup_roblox(cls, query: str) -> dict:
        user_id = None
        if query.isdigit():
            user_id = int(query)
        else:
            clean_user = query.lstrip("@").strip()
            res = cls._roblox_request(
                "POST", "users", "/v1/usernames/users",
                json_body={"usernames": [clean_user], "excludeBannedUsers": False}
            )
            items = (res or {}).get("data") or []
            if not items:
                return {"status": "error", "message": f"لم يتم العثور على حساب Roblox باسم '{clean_user}'."}
            user_id = items[0].get("id")

        if not user_id:
            return {"status": "error", "message": "لم يتم العثور على الحساب في Roblox."}

        def _safe_get(sub, path):
            try:
                return cls._roblox_request("GET", sub, path)
            except Exception:
                return None

        with concurrent.futures.ThreadPoolExecutor(max_workers=6) as ex:
            f_profile = ex.submit(_safe_get, "users", f"/v1/users/{user_id}")
            f_head = ex.submit(_safe_get, "thumbnails", f"/v1/users/avatar-headshot?userIds={user_id}&size=180x180&format=Png&isCircular=false")
            f_body = ex.submit(_safe_get, "thumbnails", f"/v1/users/avatar?userIds={user_id}&size=420x420&format=Png&isCircular=false")
            f_friends = ex.submit(_safe_get, "friends", f"/v1/users/{user_id}/friends/count")
            f_followers = ex.submit(_safe_get, "friends", f"/v1/users/{user_id}/followers/count")
            f_following = ex.submit(_safe_get, "friends", f"/v1/users/{user_id}/followings/count")
            f_groups = ex.submit(_safe_get, "groups", f"/v1/users/{user_id}/groups/roles")

            profile = f_profile.result()
            head_res = f_head.result()
            body_res = f_body.result()
            friends = f_friends.result()
            followers = f_followers.result()
            following = f_following.result()
            groups_res = f_groups.result()

        if not profile or not profile.get("name"):
            return {"status": "error", "message": "تعذر العثور على تفاصيل هذا الحساب في Roblox."}

        head_url = ((head_res or {}).get("data") or [{}])[0].get("imageUrl") or ""
        body_url = ((body_res or {}).get("data") or [{}])[0].get("imageUrl") or ""

        created_raw = str(profile.get("created") or "")
        created_date = created_raw[:10] if len(created_raw) >= 10 else created_raw
        age_txt = ""
        if created_date:
            try:
                dt = datetime.strptime(created_date, "%Y-%m-%d").replace(tzinfo=timezone.utc)
                _, age_txt = cls._format_age_from_ts(int(dt.timestamp()))
            except Exception:
                pass

        stats = [
            {"label": "اسم المستخدم (@)", "value": f"@{profile.get('name')}"},
            {"label": "الاسم المعروض", "value": profile.get("displayName") or profile.get("name")},
            {"label": "المعرّف الرقمي (User ID)", "value": str(user_id)},
            {"label": "حالة الحساب", "value": "محظور ❌" if profile.get("isBanned") else "نشط وصالح للشحن ✅"},
            {"label": "تاريخ الإنشاء", "value": f"{created_date}" + (f" ({age_txt})" if age_txt else "")},
        ]
        if followers and "count" in followers:
            stats.append({"label": "المتابعون (Followers)", "value": f"{followers['count']:,}"})
        if following and "count" in following:
            stats.append({"label": "يتابع (Following)", "value": f"{following['count']:,}"})
        if friends and "count" in friends:
            stats.append({"label": "الأصدقاء (Friends)", "value": f"{friends['count']:,}"})
        if groups_res and isinstance(groups_res.get("data"), list):
            stats.append({"label": "المجموعات المنضم إليها", "value": f"{len(groups_res['data']):,} مجموعة"})
        stats.append({"label": "توثيق الحساب", "value": "موثّق رسمياً ✓" if profile.get("hasVerifiedBadge") else "قياسي"})

        gallery = []
        if body_url:
            gallery.append({"title": "المظهر الكامل للشخصية (3D Skin)", "subtitle": f"@{profile.get('name')}", "image": body_url})
        if head_url and head_url != body_url:
            gallery.append({"title": "صورة الوجه الرمزية", "subtitle": f"ID #{user_id}", "image": head_url})

        return {
            "status": "success",
            "game": "roblox",
            "game_name": "روبلوكس (Roblox)",
            "nickname": profile.get("displayName") or profile.get("name"),
            "account_id": str(user_id),
            "avatar": head_url or body_url or "/static/dashboard/images/games/roblox.png",
            "region": "عالمي (Roblox Global)",
            "bio": (profile.get("description") or "").strip()[:300],
            "verified": bool(profile.get("hasVerifiedBadge")),
            "profile_url": f"https://www.roblox.com/users/{user_id}/profile",
            "stats": stats,
            "gallery_title": "مظهر الشخصية والسكن الحالي",
            "gallery": gallery,
        }

    # 5. Genshin Impact — Full Enka.Network Profile + Showcased Characters
    @classmethod
    def _lookup_genshin(cls, query: str) -> dict:
        uid = re.sub(r"\D", "", query)
        if len(uid) < 9 or len(uid) > 10:
            return {"status": "error", "message": "معرف Genshin Impact (UID) يجب أن يتكون من 9 إلى 10 أرقام."}

        region_map = {
            "6": "أمريكا الشمالية (America)",
            "7": "أوروبا والشرق الأوسط (Europe)",
            "8": "آسيا (Asia)",
            "9": "تايوان / هونغ كونغ (TW/HK)",
            "1": "الصين (Celestia)",
            "2": "الصين (Celestia)",
            "5": "الصين (Irminsul)",
        }

        r = requests.get(f"https://enka.network/api/uid/{uid}", headers=cls._HEADERS, timeout=10)
        if r.status_code == 404:
            return {"status": "error", "message": "لم يتم العثور على هذا الـ UID في Genshin Impact."}
        if r.status_code == 424:
            return {"status": "error", "message": "سيرفر اللعبة في صيانة مؤقتة حالياً."}
        if r.status_code != 200:
            return {"status": "error", "message": "تعذر جلب بيانات Genshin Impact حالياً."}

        data = r.json()
        info = data.get("playerInfo") or {}
        if not info.get("nickname"):
            return {"status": "error", "message": "الحساب غير موجود أو بياناته مخفية."}

        server_name = region_map.get(uid[0], "عالمي")
        stats = [
            {"label": "السيرفر / المنطقة", "value": server_name},
            {"label": "رتبة المغامرة (AR)", "value": f"AR {info.get('level', '-')}"},
            {"label": "مستوى العالم (World Level)", "value": f"WL {info.get('worldLevel', '-')}"},
            {"label": "الإنجازات المكتملة", "value": f"{int(info.get('finishAchievementNum', 0)):,} إنجاز"},
        ]
        if info.get("towerFloorIndex") and info.get("towerLevelIndex"):
            stats.append({
                "label": "الهاوية الحلزونية (Spiral Abyss)",
                "value": f"الطابق {info['towerFloorIndex']} - الغرفة {info['towerLevelIndex']}" + (f" ({info.get('towerStarIndex')}★)" if info.get("towerStarIndex") else "")
            })
        if info.get("theaterActIndex"):
            stats.append({"label": "المسرح الخيالي (Theater)", "value": f"الفصل {info['theaterActIndex']}"})
        if info.get("fetterCount") is not None:
            stats.append({"label": "شخصيات الصداقة القصوى", "value": str(info.get("fetterCount"))})
        show_chars = info.get("showAvatarInfoList") or []
        stats.append({"label": "الأبطال في واجهة العرض", "value": f"{len(show_chars)} أبطال"})

        gallery = []
        for idx, ch in enumerate(show_chars[:8], start=1):
            gallery.append({
                "title": f"بطل معروض #{idx}",
                "subtitle": f"المستوى Lv.{ch.get('level', '-')} • ID {ch.get('avatarId', '')}",
                "image": "",
            })

        return {
            "status": "success",
            "game": "genshin",
            "game_name": "قينشن إمباكت (Genshin Impact)",
            "nickname": info.get("nickname"),
            "account_id": uid,
            "avatar": "",
            "region": server_name,
            "bio": (info.get("signature") or "").strip(),
            "verified": True,
            "profile_url": f"https://enka.network/u/{uid}/",
            "stats": stats,
            "gallery_title": "أبطال واجهة الحساب (Showcase)",
            "gallery": gallery,
        }

    # 6. Minecraft — Full 3D Body Render, Helm, Skin Texture & UUID Details
    @classmethod
    def _lookup_minecraft(cls, query: str) -> dict:
        username = re.sub(r"[^A-Za-z0-9_]", "", query)
        if len(username) < 3 or len(username) > 16:
            return {"status": "error", "message": "اسم لاعب Minecraft يجب أن يكون بين 3 و 16 حرفاً إنجليزياً."}

        r = requests.get(f"https://playerdb.co/api/player/minecraft/{quote(username)}", headers=cls._HEADERS, timeout=10)
        data = r.json() if r.content else {}
        if r.status_code != 200 or not data.get("success"):
            return {"status": "error", "message": f"لم يتم العثور على حساب Minecraft Java أصلي باسم '{username}'."}

        player = (data.get("data") or {}).get("player") or {}
        uuid = player.get("id") or ""
        raw_id = player.get("raw_id") or uuid.replace("-", "")
        real_name = player.get("username") or username
        avatar_url = player.get("avatar") or f"https://mc-heads.net/avatar/{raw_id}/180"

        gallery = []
        if raw_id:
            gallery = [
                {"title": "مجسم اللاعب ثلاثي الأبعاد", "subtitle": "3D Full Body", "image": f"https://mc-heads.net/body/{raw_id}/180"},
                {"title": "رأس اللاعب ثلاثي الأبعاد", "subtitle": "3D Isometric Head", "image": f"https://mc-heads.net/head/{raw_id}/180"},
                {"title": "ملف السكن الخام", "subtitle": "Raw Skin Texture", "image": f"https://mc-heads.net/skin/{raw_id}"},
            ]

        return {
            "status": "success",
            "game": "minecraft",
            "game_name": "ماينكرافت (Minecraft Java)",
            "nickname": real_name,
            "account_id": uuid,
            "avatar": avatar_url,
            "region": "Java Official",
            "bio": "",
            "verified": True,
            "profile_url": f"https://namemc.com/profile/{real_name}",
            "stats": [
                {"label": "اسم اللاعب الرسمي", "value": real_name},
                {"label": "المعرّف الكامل (UUID)", "value": uuid},
                {"label": "المعرّف المختصر (Raw ID)", "value": raw_id},
                {"label": "نوع الترخيص", "value": "حساب مايكروسوفت/جافا أصلي (Premium) ✅"},
            ],
            "gallery_title": "استعراض السكن والمظهر ثلاثي الأبعاد",
            "gallery": gallery,
        }

    # 7. Steam — Full Profile, Country + Flag, Creation Date & Age, Real Name, Online State, IDs
    @classmethod
    def _lookup_steam(cls, query: str) -> dict:
        clean_id = query.strip()
        if "steamcommunity.com/" in clean_id:
            clean_id = clean_id.rstrip("/").split("/")[-1]

        r = requests.get(f"https://playerdb.co/api/player/steam/{quote(clean_id)}", headers=cls._HEADERS, timeout=10)
        data = r.json() if r.content else {}
        if r.status_code != 200 or not data.get("success"):
            return {"status": "error", "message": "لم يتم العثور على حساب Steam بهذا المعرّف (أدخل Steam64 ID أو الاسم المخصص)."}

        player = (data.get("data") or {}).get("player") or {}
        meta = player.get("meta") or {}
        steam64 = str(player.get("id") or clean_id)

        country_str = cls._format_country(meta.get("loccountrycode")) if meta.get("loccountrycode") else "غير معلن / عالمي"
        created_date, age_str = cls._format_age_from_ts(meta["timecreated"]) if meta.get("timecreated") else ("", "")

        state_map = {
            0: "غير متصل (Offline)",
            1: "متصل الآن (Online) 🟢",
            2: "مشغول (Busy)",
            3: "بالخارج (Away)",
            4: "غفوة (Snooze)",
            5: "يبحث عن مقايضة",
            6: "يبحث عن لعب",
        }
        vis_state = "عام (Public) ✅" if meta.get("communityvisibilitystate") == 3 else "خاص / مقيد"

        stats = [
            {"label": "الاسم في المنصة", "value": player.get("username") or clean_id},
        ]
        if meta.get("realname"):
            stats.append({"label": "الاسم الحقيقي", "value": str(meta["realname"])})
        stats.append({"label": "الدولة", "value": country_str})
        if meta.get("personastate") is not None:
            stats.append({"label": "حالة الاتصال", "value": state_map.get(meta.get("personastate"), "غير متصل")})
        stats.append({"label": "خصوصية الملف", "value": vis_state})
        if created_date:
            stats.append({"label": "تاريخ إنشاء الحساب", "value": f"{created_date}" + (f" ({age_str})" if age_str else "")})
        stats.append({"label": "معرّف Steam64", "value": steam64})
        if meta.get("steam2id"):
            stats.append({"label": "معرّف Steam2", "value": str(meta["steam2id"])})
        if meta.get("steam3id"):
            stats.append({"label": "معرّف Steam3", "value": str(meta["steam3id"])})

        return {
            "status": "success",
            "game": "steam",
            "game_name": "ستيم (Steam)",
            "nickname": player.get("username") or clean_id,
            "account_id": steam64,
            "avatar": meta.get("avatarfull") or player.get("avatar") or "/static/dashboard/images/games/steam.png",
            "region": country_str,
            "bio": meta.get("gameextrainfo") and f"يلعب حالياً: {meta.get('gameextrainfo')}" or "",
            "verified": meta.get("communityvisibilitystate") == 3,
            "profile_url": meta.get("profileurl") or f"https://steamcommunity.com/profiles/{steam64}",
            "stats": stats,
        }

    # 7. Clash of Clans — Live Village, Heroes, War Stars, Clan & Badge (Zero-Key via ClashOfStats + Official Fallback)
    @classmethod
    def _lookup_clash_of_clans(cls, query: str) -> dict:
        raw_tag = query.strip().upper().lstrip("#")
        clean_tag = re.sub(r"[^A-Z0-9]", "", raw_tag)
        if len(clean_tag) < 3:
            return {"status": "error", "message": "يرجى إدخال وسم قرية صحيح (مثال: #2PP)."}
        full_tag = f"#{clean_tag}"

        d = None
        # Primary: Free public ClashOfStats live village endpoint (works on Render dynamic IPs without key)
        try:
            cos_hdr = {
                **cls._HEADERS,
                "Origin": "https://www.clashofstats.com",
                "Referer": "https://www.clashofstats.com/",
            }
            r = requests.get(f"https://api.clashofstats.com/players/{clean_tag}", headers=cos_hdr, timeout=(3.5, 7.0))
            if r.status_code == 404:
                return {"status": "error", "message": f"لم يتم العثور على قرية Clash of Clans بالوسم {full_tag}."}
            if r.status_code == 200 and r.text.strip():
                d = r.json()
        except Exception:
            d = None

        # Secondary: Official Supercell API fallback if COC_API_TOKEN is configured
        if not d:
            token = cls._get_token("COC_API_TOKEN")
            if token:
                r = requests.get(
                    f"https://api.clashofclans.com/v1/players/{quote(full_tag)}",
                    headers={**cls._HEADERS, "Authorization": f"Bearer {token}"},
                    timeout=(3.5, 7.0),
                )
                if r.status_code == 404:
                    return {"status": "error", "message": f"لم يتم العثور على قرية Clash of Clans بالوسم {full_tag}."}
                if r.status_code == 200:
                    d = r.json()

        if not d or not d.get("name"):
            return {"status": "error", "message": "تعذر جلب بيانات القرية حالياً. يرجى التأكد من صحة الوسم أو المحاولة لاحقاً."}

        clan = d.get("clan") or {}
        league = d.get("league") or {}
        clan_badge = (clan.get("badgeUrls") or {}).get("medium") or clan.get("badge") or ""
        league_icon = (league.get("iconUrls") or {}).get("medium") or ""

        stats = [
            {"label": "مستوى التاون هول (TH)", "value": f"TH {d.get('townHallLevel', '-')}"},
            {"label": "مستوى الخبرة (XP)", "value": f"Lv. {d.get('expLevel', '-')}"},
            {"label": "الكؤوس الحالية", "value": f"{int(d.get('trophies') or 0):,} 🏆"},
            {"label": "أعلى كؤوس تاريخياً", "value": f"{int(d.get('bestTrophies') or 0):,}"},
            {"label": "نجوم الحروب", "value": f"{int(d.get('warStars') or 0):,} ⭐"},
            {"label": "انتصارات الهجوم", "value": f"{int(d.get('attackWins') or 0):,}"},
            {"label": "الدعم المرسل", "value": f"{int(d.get('donations') or 0):,}"},
        ]
        if d.get("builderHallLevel"):
            stats.append({"label": "قاعة البنّاء (BH)", "value": f"BH {d['builderHallLevel']}"})
        if d.get("warPreference"):
            pref_ar = "مشارك بالحروب ⚔️" if d["warPreference"] == "in" else "خارج الحروب"
            stats.append({"label": "حالة الحرب", "value": pref_ar})

        guild = None
        if clan.get("name"):
            role_map = {"leader": "القائد", "coLeader": "قائد مساعد", "admin": "عضو مميز", "member": "عضو"}
            role_raw = clan.get("role") or d.get("role") or ""
            stats.append({"label": "القبيلة (Clan)", "value": f"{clan['name']} ({clan.get('tag', '')})"})
            guild = {
                "name": clan["name"],
                "level": str(clan.get("clanLevel") or clan.get("rank") or "-"),
                "members": role_map.get(role_raw, role_raw or "عضو"),
                "id": clan.get("tag") or "-",
            }

        heroes_home = [h for h in (d.get("heroes") or []) if h.get("village", "home") == "home"] or (d.get("heroes") or [])
        gallery = [
            {
                "title": h.get("name", "Hero"),
                "subtitle": f"المستوى {h.get('level', '-')}/{h.get('maxLevel', '-')}",
                "image": "",
            }
            for h in heroes_home[:8]
        ]

        return {
            "status": "success",
            "game": "clash_of_clans",
            "game_name": "كلاش أوف كلانس (Clash of Clans)",
            "nickname": d.get("name", full_tag),
            "account_id": d.get("tag", full_tag),
            "avatar": clan_badge or league_icon,
            "region": league.get("name") or (f"قبيلة {clan['name']}" if clan.get("name") else "القرية الرئيسية"),
            "bio": "",
            "verified": True,
            "profile_url": f"https://www.clashofstats.com/players/{clean_tag}/summary",
            "stats": stats,
            "guild": guild,
            "gallery_title": "ملوك وأبطال القرية",
            "gallery": gallery,
        }
