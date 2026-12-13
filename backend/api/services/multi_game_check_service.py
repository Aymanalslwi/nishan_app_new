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
            "key": "pubg",
            "name_ar": "ببجي",
            "name_en": "PUBG",
            "category": "games",
            "input_label": "آيدي ببجي موبايل (UID) أو اسم حساب PUBG (PC/Console)",
            "placeholder": "مثال: 5130737717 أو shroud",
            "badge": "الاسم + الرتبة + الإحصائيات",
            "icon": "🪖",
            "image": "/static/dashboard/images/games/pubg.png",
        },
        {
            "key": "tiktok",
            "name_ar": "تيك توك",
            "name_en": "TikTok",
            "category": "social",
            "input_label": "اسم المستخدم (@username)",
            "placeholder": "مثال: khaby.lame",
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
        {
            "key": "xbox",
            "name_ar": "إكس بوكس",
            "name_en": "Xbox Live",
            "category": "platforms",
            "input_label": "اسم اللاعب (Gamertag)",
            "placeholder": "مثال: Major Nelson",
            "badge": "الصورة + النقاط + الفئة",
            "icon": "🟢",
            "image": "/static/dashboard/images/games/xbox.png",
        },
        {
            "key": "clash_of_clans",
            "name_ar": "كلاش أوف كلانس",
            "name_en": "Clash of Clans",
            "category": "games",
            "input_label": "وسم اللاعب (Player Tag يبدأ بـ #)",
            "placeholder": "مثال: #2PP",
            "badge": "القرية + الملوك + الكلان",
            "icon": "🛡️",
            "image": "",
        },
        {
            "key": "brawl_stars",
            "name_ar": "براول ستارز",
            "name_en": "Brawl Stars",
            "category": "games",
            "input_label": "وسم اللاعب (Player Tag يبدأ بـ #)",
            "placeholder": "مثال: #2PP",
            "badge": "الكؤوس + الانتصارات + الأبطال",
            "icon": "⭐",
            "image": "",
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
            if yrs > 0:
                age_str = f"{yrs} سنة و {mos} شهر"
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

        cache_key = f"multi_lookup_v6_{game_key}_{query.lower()}_{reg_clean}"
        cached = cache.get(cache_key)
        if cached:
            return cached

        handlers = {
            "free_fire": lambda q: cls._lookup_free_fire(q, region=reg_clean),
            "pubg": cls._lookup_pubg,
            "tiktok": cls._lookup_tiktok,
            "roblox": cls._lookup_roblox,
            "genshin": cls._lookup_genshin,
            "minecraft": cls._lookup_minecraft,
            "steam": cls._lookup_steam,
            "xbox": cls._lookup_xbox,
            "clash_of_clans": cls._lookup_clash_of_clans,
            "brawl_stars": cls._lookup_brawl_stars,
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

    # 2. PUBG — Mobile (via Midasbuy/UID checker env config) + PC/Console (Free Krafton API / OP.GG full combat stats & clan)
    @classmethod
    def _lookup_pubg_mobile(cls, uid: str) -> dict:
        if not (8 <= len(uid) <= 11 and uid[0] in ("5", "6")):
            return {
                "status": "error",
                "message": "معرّف ببجي موبايل غير صالح. يبدأ آيدي ببجي موبايل عادةً بالرقم 5 أو 6 ويتكون من 9 إلى 11 رقماً."
            }

        checker_url = cls._get_token("PUBGM_CHECKER_URL") or cls._get_token("MIDASBUY_API_URL")
        checker_key = cls._get_token("PUBGM_CHECKER_KEY") or cls._get_token("MIDASBUY_API_KEY")

        if not checker_url:
            return {
                "status": "error",
                "message": (
                    "شركة Tencent تغلق بيانات وإحصائيات ببجي موبايل (PUBG Mobile) برمجياً ولا توفر API مجانياً مفتوحاً مثل فري فاير؛ "
                    "ولجلب اسم اللاعب الحقيقي من Midasbuy يجب إضافة متغيّري البيئة PUBGM_CHECKER_URL و PUBGM_CHECKER_KEY في إعدادات السيرفر. "
                    "أما لحسابات PUBG للكمبيوتر والمنصات، أدخل اسم اللاعب بالإنجليزية (مع مفتاح PUBG_API_KEY المجاني من developer.pubg.com)."
                ),
            }

        req_headers = {**cls._HEADERS}
        if checker_key:
            req_headers["x-key"] = checker_key
            req_headers["Authorization"] = f"Bearer {checker_key}"

        data = {}
        try:
            url_resolved = checker_url.replace("{uid}", uid).replace("{id}", uid)
            if "{uid}" in checker_url or "{id}" in checker_url:
                resp = requests.get(url_resolved, headers=req_headers, timeout=(3.5, 6.0))
            else:
                resp = requests.post(url_resolved, json={"player_id": uid, "uid": uid}, headers=req_headers, timeout=(3.5, 6.0))
            if resp.status_code == 200:
                data = resp.json() or {}
        except Exception as e:
            logger.warning(f"PUBGM checker gateway failed for {uid}: {e}")
            return {"status": "error", "message": "تعذر الاتصال ببوابة فحص أسماء ببجي موبايل حالياً."}

        payload = data.get("data") if isinstance(data.get("data"), dict) else data
        nickname = (
            payload.get("nickname")
            or payload.get("nickName")
            or payload.get("charac_name")
            or payload.get("name")
            or ""
        )
        nickname = str(nickname).strip()
        if not nickname:
            return {"status": "error", "message": f"لم يتم العثور على لاعب ببجي موبايل مسجّل بالآيدي {uid}."}

        country_code = str(payload.get("country") or payload.get("region") or "").strip().upper()
        country_display = cls._format_country(country_code) if country_code else "غير معلن"
        open_id = str(payload.get("openid") or payload.get("openId") or uid)

        stats = [
            {"label": "اسم اللاعب في اللعبة", "value": nickname},
            {"label": "معرّف الشخصية (UID)", "value": uid},
            {"label": "الدولة / الخادم", "value": country_display},
            {"label": "حالة الحساب", "value": "متوافق وصالح لشحن الشدات ✅"},
        ]
        if open_id != uid:
            stats.append({"label": "OpenID", "value": open_id})

        return {
            "status": "success",
            "game": "pubg",
            "game_name": "ببجي موبايل (PUBG Mobile)",
            "nickname": nickname,
            "account_id": uid,
            "avatar": "/static/dashboard/images/games/pubg.png",
            "region": country_display if country_code else "",
            "bio": "",
            "verified": True,
            "stats": stats,
        }

    @classmethod
    def _parse_krafton_mode(cls, gm: dict) -> dict:
        if not isinstance(gm, dict):
            return {"has_stats": False, "games": 0}
        rounds = int(gm.get("roundsPlayed") or 0)
        wins = int(gm.get("wins") or 0)
        kills = int(gm.get("kills") or 0)
        losses = max(1, rounds - wins)
        kd = round(kills / losses, 2) if rounds else 0.0
        win_rate = round((wins / rounds) * 100, 1) if rounds else 0.0
        headshots = int(gm.get("headshotKills") or 0)
        hs_rate = round((headshots / kills) * 100, 1) if kills else 0.0
        dist_km = round((float(gm.get("walkDistance") or 0) + float(gm.get("rideDistance") or 0)) / 1000, 1)
        return {
            "has_stats": rounds > 0,
            "games": rounds,
            "wins": wins,
            "kills": kills,
            "headshots": headshots,
            "kd": kd,
            "win_rate": win_rate,
            "headshot_rate": hs_rate,
            "most_kills": int(gm.get("roundMostKills") or 0),
            "damage": int(float(gm.get("damageDealt") or 0)),
            "distance_km": dist_km,
            "top10s": int(gm.get("top10s") or 0),
        }

    @classmethod
    def _lookup_pubg(cls, query: str) -> dict:
        clean = query.strip()
        digits_only = re.sub(r"\D", "", clean)

        # Case A: Numeric PUBG Mobile Character ID (UID)
        if clean.isdigit() and 7 <= len(digits_only) <= 13:
            return cls._lookup_pubg_mobile(digits_only)

        # Case B: PUBG: Battlegrounds Username (Steam / Console via Official Krafton API or OP.GG)
        username = re.sub(r"[^A-Za-z0-9_-]", "", clean)
        if len(username) < 3:
            return {"status": "error", "message": "يرجى إدخال آيدي ببجي موبايل (9-11 رقماً) أو اسم لاعب PUBG صحيح."}

        pubg_key = cls._get_token("PUBG_API_KEY")
        if pubg_key:
            hdr = {**cls._HEADERS, "Authorization": f"Bearer {pubg_key}", "Accept": "application/vnd.api+json"}
            pdata = None
            shard_used = "steam"
            for shard in ("steam", "kakao", "xbox", "psn"):
                try:
                    rp = requests.get(f"https://api.pubg.com/shards/{shard}/players?filter[playerNames]={quote(username)}", headers=hdr, timeout=(3.5, 6.0))
                    if rp.status_code == 200:
                        arr = rp.json().get("data") or []
                        if arr:
                            pdata = arr[0]
                            shard_used = shard
                            break
                except Exception:
                    continue

            if pdata:
                pid = pdata.get("id") or username
                attrs = pdata.get("attributes") or {}
                clan_id = attrs.get("clanId") or ""
                real_name = attrs.get("name") or username

                def _kget(path):
                    try:
                        r = requests.get(f"https://api.pubg.com/shards/{shard_used}{path}", headers=hdr, timeout=(3.5, 6.0))
                        return r.json() if r.status_code == 200 else {}
                    except Exception:
                        return {}

                with concurrent.futures.ThreadPoolExecutor(max_workers=3) as ex:
                    f_life = ex.submit(_kget, f"/players/{pid}/seasons/lifetime")
                    f_mast = ex.submit(_kget, f"/players/{pid}/survival_mastery")
                    f_clan = ex.submit(_kget, f"/clans/{clan_id}") if clan_id else None
                    life_j = f_life.result()
                    mast_j = f_mast.result()
                    clan_j = f_clan.result() if f_clan else {}

                gm_stats = (((life_j.get("data") or {}).get("attributes") or {}).get("gameModeStats") or {})
                squad_raw = gm_stats.get("squad-fpp") or gm_stats.get("squad") or {}
                duo_raw = gm_stats.get("duo-fpp") or gm_stats.get("duo") or {}
                solo_raw = gm_stats.get("solo-fpp") or gm_stats.get("solo") or {}
                combat_br = {
                    "has_stats": bool(squad_raw.get("roundsPlayed") or duo_raw.get("roundsPlayed") or solo_raw.get("roundsPlayed")),
                    "squad": cls._parse_krafton_mode(squad_raw),
                    "duo": cls._parse_krafton_mode(duo_raw),
                    "solo": cls._parse_krafton_mode(solo_raw),
                }

                mast_attrs = ((mast_j.get("data") or {}).get("attributes") or {})
                lvl = mast_attrs.get("level")
                xp = mast_attrs.get("xp")
                ban_type = attrs.get("banType") or "Innocent"

                stats = [
                    {"label": "اسم اللاعب الرسمي", "value": real_name},
                    {"label": "المنصة (Shard)", "value": shard_used.upper()},
                ]
                if lvl:
                    stats.append({"label": "مستوى النجاة (Level)", "value": f"Lv. {lvl}" + (f" (XP: {int(xp):,})" if xp else "")})
                stats.append({"label": "حالة الحساب", "value": "نظيف وموثّق ✅" if ban_type == "Innocent" else str(ban_type)})
                if mast_attrs.get("totalMatchesPlayed"):
                    stats.append({"label": "إجمالي المباريات", "value": f"{int(mast_attrs['totalMatchesPlayed']):,}"})
                stats.append({"label": "معرّف Krafton", "value": str(pid)})

                clan_attrs = ((clan_j.get("data") or {}).get("attributes") or {})
                guild = None
                if clan_attrs.get("clanName"):
                    tag = f"[{clan_attrs['clanTag']}] " if clan_attrs.get("clanTag") else ""
                    guild = {
                        "name": f"{tag}{clan_attrs['clanName']}",
                        "level": str(clan_attrs.get("clanLevel", "-")),
                        "members": str(clan_attrs.get("clanMemberCount", "-")),
                        "id": clan_id,
                    }

                return {
                    "status": "success",
                    "game": "pubg",
                    "game_name": "ببجي (PUBG Battlegrounds)",
                    "nickname": real_name,
                    "account_id": pid,
                    "avatar": "/static/dashboard/images/games/pubg.png",
                    "region": shard_used.upper(),
                    "bio": "",
                    "verified": True,
                    "profile_url": f"https://pubg.op.gg/user/{quote(real_name)}",
                    "stats": stats,
                    "combat_br": combat_br if combat_br.get("has_stats") else None,
                    "guild": guild,
                }

        # Public OP.GG live lookup (no API key required)
        try:
            ro = requests.get(f"https://pubg.op.gg/user/{quote(username)}", headers=cls._HEADERS, timeout=(3.5, 6.5))
        except Exception:
            return {
                "status": "error",
                "message": "تعذر الاتصال ببوابة PUBG OP.GG حالياً. ولحصول دائم على الإحصائيات الكاملة أضف مفتاح PUBG_API_KEY المجاني من developer.pubg.com."
            }

        uid_m = re.search(r'data-user_id="([^"]+)"', ro.text) if ro.status_code == 200 else None
        if not uid_m:
            return {"status": "error", "message": f"لم يتم العثور على لاعب PUBG باسم '{username}'. (لشحن ببجي موبايل أضف PUBGM_CHECKER_URL في إعدادات السيرفر)."}

        opgg_id = uid_m.group(1)
        nick = username
        avatar = "/static/dashboard/images/games/pubg.png"
        seasons_cnt = 0
        try:
            ru = requests.get(f"https://pubg.op.gg/api/users/{opgg_id}", headers=cls._HEADERS, timeout=(3.5, 5.5))
            if ru.status_code == 200:
                uj = ru.json()
                nick = uj.get("nickname") or username
                avatar = uj.get("avatar_url") or avatar
                seasons_cnt = len(uj.get("seasons") or [])
        except Exception:
            pass

        stats = [
            {"label": "اسم اللاعب", "value": nick},
            {"label": "معرّف الحساب", "value": opgg_id},
            {"label": "المنصة", "value": "PUBG Steam / PC"},
        ]
        if seasons_cnt:
            stats.append({"label": "المواسم المسجّلة", "value": f"{seasons_cnt} موسم"})
        stats.append({"label": "حالة الحساب", "value": "حساب فعّال ✅"})

        return {
            "status": "success",
            "game": "pubg",
            "game_name": "ببجي (PUBG)",
            "nickname": nick,
            "account_id": opgg_id,
            "avatar": avatar,
            "region": "Steam / PC",
            "bio": "",
            "verified": True,
            "profile_url": f"https://pubg.op.gg/user/{quote(nick)}",
            "stats": stats,
        }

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

    # 8. Xbox Live — Gamerpic HD, Gamerscore, Tier, Reputation, Tenure, Bio & Location
    @classmethod
    def _lookup_xbox(cls, query: str) -> dict:
        gamertag = query.strip()
        r = requests.get(f"https://playerdb.co/api/player/xbox/{quote(gamertag)}", headers=cls._HEADERS, timeout=10)
        if r.status_code == 429:
            return {"status": "error", "message": "ضغط مؤقت على بوابة Xbox، يرجى المحاولة بعد دقيقة."}
        data = r.json() if r.content else {}
        if r.status_code != 200 or not data.get("success"):
            return {"status": "error", "message": f"لم يتم العثور على حساب Xbox باسم '{gamertag}'."}

        player = (data.get("data") or {}).get("player") or {}
        meta = player.get("meta") or {}
        xuid = str(player.get("id") or gamertag)

        stats = [
            {"label": "اسم اللاعب (Gamertag)", "value": player.get("username") or gamertag},
            {"label": "معرّف XUID", "value": xuid},
        ]
        if meta.get("gamerscore") is not None:
            stats.append({"label": "نقاط الإنجاز (Gamerscore)", "value": f"{int(meta['gamerscore']):,} G"})
        if meta.get("accountTier"):
            stats.append({"label": "فئة العضوية", "value": str(meta["accountTier"])})
        if meta.get("xboxOneRep"):
            rep_ar = "سمعة ممتازة (Good Player) ✅" if "Good" in str(meta["xboxOneRep"]) else str(meta["xboxOneRep"])
            stats.append({"label": "سمعة الحساب", "value": rep_ar})
        if meta.get("tenureLevel"):
            stats.append({"label": "سنوات الأقدمية (Tenure)", "value": f"{meta['tenureLevel']} سنوات"})
        if meta.get("location"):
            stats.append({"label": "الموقع / الدولة", "value": str(meta["location"])})
        if meta.get("realName"):
            stats.append({"label": "الاسم", "value": str(meta["realName"])})

        return {
            "status": "success",
            "game": "xbox",
            "game_name": "إكس بوكس (Xbox Live)",
            "nickname": player.get("username") or gamertag,
            "account_id": xuid,
            "avatar": player.get("avatar") or "/static/dashboard/images/games/xbox.png",
            "region": meta.get("location") or "Xbox Network",
            "bio": (meta.get("bio") or "").strip(),
            "verified": True,
            "stats": stats,
        }

    # 9. Clash of Clans — Full Village, Heroes, War Stars, Clan & League
    @classmethod
    def _lookup_clash_of_clans(cls, query: str) -> dict:
        token = cls._get_token("COC_API_TOKEN")
        if not token:
            return {
                "status": "error",
                "message": "فحص كلاش أوف كلانس يتطلب إضافة مفتاح Supercell الرسمي (COC_API_TOKEN) في إعدادات الخادم."
            }
        tag = query.strip().upper()
        if not tag.startswith("#"):
            tag = "#" + tag
        headers = {**cls._HEADERS, "Authorization": f"Bearer {token}"}
        r = requests.get(f"https://api.clashofclans.com/v1/players/{quote(tag)}", headers=headers, timeout=10)
        if r.status_code == 404:
            return {"status": "error", "message": f"لم يتم العثور على قرية Clash of Clans بالوسم {tag}."}
        if r.status_code != 200:
            return {"status": "error", "message": "تعذر التحقق من Clash of Clans حالياً."}

        d = r.json()
        clan = d.get("clan") or {}
        stats = [
            {"label": "مستوى التاون هول (TH)", "value": str(d.get("townHallLevel", "-"))},
            {"label": "مستوى الخبرة (XP)", "value": str(d.get("expLevel", "-"))},
            {"label": "الكؤوس الحالية", "value": f"{int(d.get('trophies', 0)):,}"},
            {"label": "أعلى كؤوس تاريخياً", "value": f"{int(d.get('bestTrophies', 0)):,}"},
            {"label": "نجوم الحروب", "value": f"{int(d.get('warStars', 0)):,} ⭐"},
            {"label": "انتصارات الهجوم", "value": f"{int(d.get('attackWins', 0)):,}"},
            {"label": "الدعم المرسل", "value": f"{int(d.get('donations', 0)):,}"},
        ]
        if clan.get("name"):
            stats.append({"label": "القبيلة (Clan)", "value": f"{clan['name']} (Lv.{clan.get('clanLevel', '-')})"})
        if d.get("role"):
            stats.append({"label": "الرتبة في القبيلة", "value": str(d["role"])})

        gallery = [
            {"title": h.get("name", "Hero"), "subtitle": f"Lv. {h.get('level', '-')}/{h.get('maxLevel', '-')}", "image": ""}
            for h in (d.get("heroes") or [])[:8]
        ]

        return {
            "status": "success",
            "game": "clash_of_clans",
            "game_name": "كلاش أوف كلانس (Clash of Clans)",
            "nickname": d.get("name", tag),
            "account_id": d.get("tag", tag),
            "avatar": (d.get("league") or {}).get("iconUrls", {}).get("medium") or (clan.get("badgeUrls") or {}).get("medium", ""),
            "region": (d.get("league") or {}).get("name", ""),
            "bio": "",
            "verified": True,
            "stats": stats,
            "gallery_title": "ملوك وأبطال القرية",
            "gallery": gallery,
        }

    # 10. Brawl Stars — Trophies, Solo/Duo/3v3 Victories, Club & Top Brawlers
    @classmethod
    def _lookup_brawl_stars(cls, query: str) -> dict:
        token = cls._get_token("BRAWL_API_TOKEN")
        if not token:
            return {
                "status": "error",
                "message": "فحص براول ستارز يتطلب إضافة مفتاح Supercell الرسمي (BRAWL_API_TOKEN) في إعدادات الخادم."
            }
        tag = query.strip().upper()
        if not tag.startswith("#"):
            tag = "#" + tag
        headers = {**cls._HEADERS, "Authorization": f"Bearer {token}"}
        r = requests.get(f"https://api.brawlstars.com/v1/players/{quote(tag)}", headers=headers, timeout=10)
        if r.status_code == 404:
            return {"status": "error", "message": f"لم يتم العثور على لاعب Brawl Stars بالوسم {tag}."}
        if r.status_code != 200:
            return {"status": "error", "message": "تعذر التحقق من Brawl Stars حالياً."}

        d = r.json()
        brawlers = d.get("brawlers") or []
        stats = [
            {"label": "مستوى الحساب (XP)", "value": str(d.get("expLevel", "-"))},
            {"label": "الكؤوس الحالية", "value": f"{int(d.get('trophies', 0)):,}"},
            {"label": "أعلى كؤوس", "value": f"{int(d.get('highestTrophies', 0)):,}"},
            {"label": "انتصارات 3 ضد 3", "value": f"{int(d.get('3vs3Victories', 0)):,}"},
            {"label": "انتصارات فردي (Solo)", "value": f"{int(d.get('soloVictories', 0)):,}"},
            {"label": "انتصارات زوجي (Duo)", "value": f"{int(d.get('duoVictories', 0)):,}"},
            {"label": "الأبطال المفتوحون", "value": f"{len(brawlers)} بطل"},
        ]
        if d.get("club") and d["club"].get("name"):
            stats.append({"label": "النادي (Club)", "value": d["club"]["name"]})

        top_brawlers = sorted(brawlers, key=lambda b: b.get("trophies", 0), reverse=True)[:8]
        gallery = [
            {"title": b.get("name", "Brawler"), "subtitle": f"Power {b.get('power', '-')} • {b.get('trophies', 0)} 🏆", "image": ""}
            for b in top_brawlers
        ]

        return {
            "status": "success",
            "game": "brawl_stars",
            "game_name": "براول ستارز (Brawl Stars)",
            "nickname": d.get("name", tag),
            "account_id": d.get("tag", tag),
            "avatar": "",
            "region": (d.get("club") or {}).get("name") or "",
            "bio": "",
            "verified": True,
            "stats": stats,
            "gallery_title": "أعلى الأبطال كؤوساً",
            "gallery": gallery,
        }
