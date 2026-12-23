import re
import json
import html
import logging
from datetime import datetime, timezone
from urllib.parse import quote
import concurrent.futures
import requests
from django.core.cache import cache

logger = logging.getLogger(__name__)


class MultiGameCheckService:
    """
    Unified, rich public account/player lookup service for Free Fire and TikTok.
    Extracts maximum public profile metadata (avatars, country/region, followers,
    account age, skins/loadout, wishlist, passes, and competitive stats).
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
    def lookup(cls, game_key: str, query: str, region: str = "") -> dict:
        game_key = (game_key or "").strip().lower()
        query = (query or "").strip()
        reg_clean = (region or "").strip().lower()

        if not game_key:
            return {"status": "error", "message": "يرجى اختيار اللعبة أو التطبيق أولاً."}
        if not query or len(query) > 80:
            return {"status": "error", "message": "يرجى إدخال معرّف أو اسم مستخدم صحيح."}

        cache_key = f"multi_lookup_v9_{game_key}_{query.lower()}_{reg_clean}"
        cached = cache.get(cache_key)
        if cached:
            return cached

        handlers = {
            "free_fire": lambda q: cls._lookup_free_fire(q, region=reg_clean),
            "tiktok": cls._lookup_tiktok,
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

        source_label = "خوادم غارينا المباشرة" if data.get("data_source") == "live_garena" else "سجل محفوظ"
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

    # 2. TikTok — Blazing-Fast Parallel Extractor (Country via Video locationCreated + Full Profile + HD Avatar)
    _UA_IOS = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1"

    @classmethod
    def _tiktok_fetch_profile_ios(cls, username: str) -> dict:
        try:
            hdr = {
                "User-Agent": cls._UA_IOS,
                "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
                "Accept-Language": "en-US,en;q=0.9",
            }
            r = requests.get(f"https://www.tiktok.com/@{username}", headers=hdr, timeout=(4.0, 9.0))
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
                timeout=(4.0, 6.5),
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
                            timeout=(3.0, 4.0),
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
                    concurrent.futures.wait(vfuts, timeout=4.2)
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
            out["_net_err"] = True
        return out

    @classmethod
    def _tiktok_fetch_countik(cls, username: str) -> dict:
        try:
            r = requests.get(
                f"https://countik.com/api/exist/{quote(username)}",
                headers={"User-Agent": cls._UA_IOS, "Origin": "https://countik.com", "Referer": "https://countik.com/"},
                timeout=(4.0, 6.5),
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
            return {"_net_err": True}

    _TIKTOK_GENERIC_TITLES = (
        "visit tiktok", "discover profiles", "make your day", "log in", "sign up",
        "watch, discover", "couldn't find this account", "user not found", "page not available",
        "tiktok",
    )

    @classmethod
    def _is_generic_tiktok_title(cls, title: str) -> bool:
        low = (title or "").strip().lower()
        if not low:
            return True
        return any(low == marker or (len(marker) > 7 and marker in low) for marker in cls._TIKTOK_GENERIC_TITLES)

    @classmethod
    def _tiktok_fetch_bot_card(cls, username: str) -> dict:
        out = {}
        try:
            r = requests.get(f"https://www.tiktok.com/@{username}", headers={"User-Agent": "WhatsApp/2.23.20.0 A"}, timeout=(4.5, 7.5))
            if r.status_code != 200 or len(r.text) < 500:
                return out
            txt = r.text
            img_m = re.search(r'property="og:image"\s+content="([^"]+)"', txt)
            title_m = re.search(r'property="og:title"\s+content="([^"]+)"', txt)
            desc_m = re.search(r'property="og:description"\s+content="([^"]+)"', txt)
            uid_m = re.search(r'user/profile/(\d+)', txt)
            has_real_avatar = False
            if img_m and "tiktok-logo" not in img_m.group(1) and "tiktok_web" not in img_m.group(1):
                has_real_avatar = True
                out["avatar"] = html.unescape(img_m.group(1))
            has_real_name = False
            if title_m:
                raw_t = html.unescape(title_m.group(1)).replace(" on TikTok", "").strip()
                if raw_t and not cls._is_generic_tiktok_title(raw_t):
                    has_real_name = True
                    out["nickname"] = raw_t
            if uid_m:
                out["id"] = uid_m.group(1)
            has_stats = False
            if desc_m:
                desc = html.unescape(desc_m.group(1))
                st_m = re.search(r'([\d.,]+[kKmMbB]?)\s+Followers,\s*([\d.,]+[kKmMbB]?)\s+Following,\s*([\d.,]+[kKmMbB]?)\s+Likes', desc, re.I)
                if st_m:
                    has_stats = True
                    out["followers_compact"] = st_m.group(1)
                    out["following_compact"] = st_m.group(2)
                    out["likes_compact"] = st_m.group(3)
                if " - " in desc:
                    tail = desc.split(" - ", 1)[1].strip()
                    if not tail.startswith("Watch awesome short videos"):
                        out["bio"] = tail
            if not has_real_name and has_stats and has_real_avatar and out.get("id") and title_m:
                raw_t = html.unescape(title_m.group(1)).replace(" on TikTok", "").strip()
                if raw_t:
                    has_real_name = True
                    out["nickname"] = raw_t
            if has_real_name and (has_stats or has_real_avatar or bool(out.get("id"))):
                out["found"] = True
        except Exception:
            out["_net_err"] = True
        return out

    @classmethod
    def _tiktok_fetch_oembed(cls, username: str) -> dict:
        try:
            r = requests.get(
                f"https://www.tiktok.com/oembed?url=https://www.tiktok.com/@{quote(username)}",
                headers={"User-Agent": cls._UA_IOS, "Accept": "application/json"},
                timeout=(4.0, 6.5),
            )
            if r.status_code != 200:
                return {}
            d = r.json()
            author_name = (d.get("author_name") or "").strip()
            author_url = (d.get("author_url") or "").strip()
            if author_name and not cls._is_generic_tiktok_title(author_name):
                canon = author_url.split("/@")[-1].split("?")[0].strip("/") if "/@" in author_url else username
                return {"found": True, "nickname": author_name, "username": canon or username}
        except Exception:
            pass
        return {}

    @classmethod
    def _lookup_tiktok(cls, query: str) -> dict:
        username = query.strip().lstrip("@").split("?")[0].strip("/")
        if "tiktok.com/@" in username:
            username = username.split("tiktok.com/@")[-1].split("/")[0]
        if not re.match(r"^[A-Za-z0-9._]{2,32}$", username):
            return {"status": "error", "message": "اسم مستخدم تيك توك غير صالح (أحرف إنجليزية وأرقام ونقطة أو _ فقط)."}

        profile_url = f"https://www.tiktok.com/@{username}"

        # Run all 4 extractors concurrently and return early once core profile + country arrive
        p_ios, p_emb, p_cnt, p_bot = {}, {}, {}, {}
        net_errors = 0
        ex = concurrent.futures.ThreadPoolExecutor(max_workers=4)
        try:
            fut_map = {
                ex.submit(cls._tiktok_fetch_bot_card, username): "bot",
                ex.submit(cls._tiktok_fetch_embed_and_country, username): "emb",
                ex.submit(cls._tiktok_fetch_countik, username): "cnt",
                ex.submit(cls._tiktok_fetch_oembed, username): "oem",
            }
            try:
                for fut in concurrent.futures.as_completed(fut_map, timeout=11.5):
                    target_name = fut_map[fut]
                    try:
                        val = fut.result() or {}
                        if val.get("_net_err"):
                            net_errors += 1
                        if target_name == "bot":
                            p_bot = val
                        elif target_name == "emb":
                            p_emb = val
                        elif target_name == "cnt":
                            p_cnt = val
                        else:
                            p_ios = val
                    except Exception:
                        net_errors += 1
                    # Return early once embed (stats + country) and bot card/countik have completed
                    if p_emb.get("found") and p_emb.get("country_code") and (p_bot.get("found") or p_cnt.get("found")):
                        break
            except Exception:
                net_errors += 1
        finally:
            ex.shutdown(wait=False, cancel_futures=True)

        if not any(src.get("found") for src in (p_ios, p_emb, p_cnt, p_bot)):
            if net_errors > 0:
                retry_bot = cls._tiktok_fetch_bot_card(username)
                if retry_bot.get("found"):
                    p_bot = retry_bot
                elif retry_bot.get("_net_err"):
                    return {"status": "error", "message": "تعذر التحقق من حساب تيك توك مؤقتاً بسبب بطء أو انقطاع الاتصال بخوادم تيك توك. يمكنك إعادة المحاولة أو الشحن مباشرة."}
        if not any(src.get("found") for src in (p_ios, p_emb, p_cnt, p_bot)):
            return {"status": "error", "message": f"لم يتم العثور على حساب تيك توك باسم '@{username}'. تأكد من كتابة اسم المستخدم بشكل صحيح."}

        # Merge best non-empty values across sources (exact ints > compact bot counts, HD avatar > thumb)
        username_canon = p_ios.get("username") or p_cnt.get("username") or p_emb.get("username") or username
        nickname = p_ios.get("nickname") or p_emb.get("nickname") or p_cnt.get("nickname") or p_bot.get("nickname") or username_canon
        if cls._is_generic_tiktok_title(nickname) and not any(src.get("id") for src in (p_ios, p_emb, p_cnt, p_bot)):
            return {"status": "error", "message": f"لم يتم العثور على حساب تيك توك باسم '@{username}'. تأكد من كتابة اسم المستخدم بشكل صحيح."}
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
        stats.append({"label": "حالة الحساب", "value": "متاح لاستقبال العملات"})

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
