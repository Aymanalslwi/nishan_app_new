import os
import re
import logging
from urllib.parse import quote
import concurrent.futures
import requests
from django.conf import settings
from django.core.cache import cache

logger = logging.getLogger(__name__)


class MultiGameCheckService:
    """
    Unified, safe account/player lookup service for all games and apps
    that expose reliable public (or free official token) APIs.
    """

    SUPPORTED_GAMES = [
        {
            "key": "free_fire",
            "name_ar": "فري فاير",
            "name_en": "Free Fire",
            "category": "games",
            "input_label": "أدخل معرّف اللاعب الرقمي (Player UID)",
            "placeholder": "مثال: 305000592",
            "badge": "بيانات حية شاملة",
            "icon": "🔥",
            "image": "/static/dashboard/images/games/freefire.png",
            "has_region": True,
        },
        {
            "key": "roblox",
            "name_ar": "روبلوكس",
            "name_en": "Roblox",
            "category": "games",
            "input_label": "اسم المستخدم أو المعرّف الرقمي (User ID)",
            "placeholder": "مثال: Roblox أو 1",
            "badge": "ملف الحساب الرسمي",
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
            "badge": "تفاصيل المغامر",
            "icon": "⚔️",
            "image": "",
        },
        {
            "key": "minecraft",
            "name_ar": "ماينكرافت",
            "name_en": "Minecraft",
            "category": "games",
            "input_label": "اسم اللاعب (Java Edition Username)",
            "placeholder": "مثال: Notch",
            "badge": "المعرّف + المظهر",
            "icon": "⛏️",
            "image": "/static/dashboard/images/games/minecraft.png",
        },
        {
            "key": "steam",
            "name_ar": "ستيم",
            "name_en": "Steam",
            "category": "platforms",
            "input_label": "معرّف Steam64 أو الرابط المخصص",
            "placeholder": "مثال: 76561197960287930",
            "badge": "ملف المنصة",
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
            "badge": "نقاط اللاعب + الملف",
            "icon": "🟢",
            "image": "/static/dashboard/images/games/xbox.png",
        },
        {
            "key": "tiktok",
            "name_ar": "تيك توك",
            "name_en": "TikTok",
            "category": "social",
            "input_label": "اسم المستخدم (@username)",
            "placeholder": "مثال: tiktok",
            "badge": "التحقق من الحساب",
            "icon": "🎵",
            "image": "/static/dashboard/images/games/tiktok.png",
        },
        {
            "key": "clash_of_clans",
            "name_ar": "كلاش أوف كلانس",
            "name_en": "Clash of Clans",
            "category": "games",
            "input_label": "وسم اللاعب (Player Tag يبدأ بـ #)",
            "placeholder": "مثال: #2PP",
            "badge": "بيانات القرية",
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
            "badge": "كؤوس اللاعب",
            "icon": "⭐",
            "image": "",
        },
    ]

    _HEADERS = {
        "User-Agent": "NishanApp/1.0 (https://nishan-app.site)",
        "Accept": "application/json",
    }

    @classmethod
    def _get_token(cls, key_name: str) -> str:
        val = os.environ.get(key_name) or getattr(settings, "CONFIG", {}).get(key_name, "")
        return str(val or "").strip()

    @classmethod
    def lookup(cls, game_key: str, query: str, region: str = "") -> dict:
        game_key = (game_key or "").strip().lower()
        query = (query or "").strip()
        reg_clean = (region or "").strip().lower()

        if not game_key:
            return {"status": "error", "message": "يرجى اختيار اللعبة أو التطبيق أولاً."}
        if not query or len(query) > 80:
            return {"status": "error", "message": "يرجى إدخال معرف أو اسم مستخدم صحيح."}

        cache_key = f"multi_lookup_v2_{game_key}_{query.lower()}_{reg_clean}"
        cached = cache.get(cache_key)
        if cached:
            return cached

        handlers = {
            "free_fire": lambda q: cls._lookup_free_fire(q, region=reg_clean),
            "roblox": cls._lookup_roblox,
            "genshin": cls._lookup_genshin,
            "minecraft": cls._lookup_minecraft,
            "steam": cls._lookup_steam,
            "xbox": cls._lookup_xbox,
            "tiktok": cls._lookup_tiktok,
            "clash_of_clans": cls._lookup_clash_of_clans,
            "brawl_stars": cls._lookup_brawl_stars,
        }

        handler = handlers.get(game_key)
        if not handler:
            return {"status": "error", "message": "هذه اللعبة غير مدعومة حالياً في مركز الفحص."}

        try:
            result = handler(query)
        except Exception as e:
            logger.error(f"MultiGameCheckService error ({game_key}): {e}")
            return {"status": "error", "message": "تعذر الاتصال بخادم اللعبة حالياً. يرجى المحاولة بعد قليل."}

        if result.get("status") == "success":
            cache.set(cache_key, result, 600)
        return result

    # 1. Free Fire (Full Rich Unified Profile)
    @classmethod
    def _lookup_free_fire(cls, query: str, region: str = "") -> dict:
        from .free_fire_check_service import FreeFireCheckService

        clean_id = re.sub(r"\D", "", query)
        if len(clean_id) < 5:
            return {"status": "error", "message": "آيدي فري فاير يجب أن يحتوي على 5 أرقام على الأقل."}

        res = FreeFireCheckService.lookup_player(clean_id, region=region or None, include_ai=False)
        if res.get("status") != "success":
            return {"status": "error", "message": res.get("message", "لم يتم العثور على اللاعب في فري فاير.")}

        data = res.get("data") if isinstance(res.get("data"), dict) else res
        stats = []
        if data.get("level") and str(data.get("level")) != "-":
            exp_val = data.get("exp")
            exp_txt = f" (EXP: {exp_val})" if exp_val and str(exp_val) not in ("-", "0") else ""
            stats.append({"label": "المستوى (Level)", "value": f"{data.get('level')}{exp_txt}"})

        raw_likes = re.sub(r"\D", "", str(data.get("likes") or "0"))
        if raw_likes:
            stats.append({"label": "الإعجابات (Likes)", "value": f"{int(raw_likes):,}"})

        if data.get("credit_score") and str(data.get("credit_score")) != "-":
            cs_val = str(data.get("credit_score"))
            stats.append({"label": "سمعة الحساب (Honor Score)", "value": cs_val if "/" in cs_val else f"{cs_val} / 100"})

        if data.get("created_at") and data.get("created_at") != "-":
            stats.append({"label": "تاريخ إنشاء الحساب", "value": str(data["created_at"])})

        if data.get("account_age") and data.get("account_age") != "-":
            stats.append({"label": "عمر الحساب", "value": str(data["account_age"])})

        if data.get("last_login") and data.get("last_login") != "-":
            stats.append({"label": "آخر تسجيل دخول", "value": str(data.get("last_login"))})

        if data.get("booyah_pass_level") and str(data.get("booyah_pass_level")) not in ("-", "0"):
            stats.append({"label": "مستوى بويا باس", "value": str(data.get("booyah_pass_level"))})

        source_label = "بيانات حية رسمية (Live)" if data.get("data_source") == "live_garena" else "سجل محفوظ"
        stats.append({"label": "حالة المصدر", "value": source_label})

        # Rich structured competitive cards (ranks, clan, equipped skills, pet)
        ranks = []
        br_obj = data.get("br_rank") if isinstance(data.get("br_rank"), dict) else {}
        br_title = data.get("br_rank_title") or br_obj.get("title") or ""
        if br_title and br_title != "-":
            ranks.append({
                "mode": "باتل رويال (Battle Royale)",
                "title": br_title,
                "points": f"{data.get('br_points', 0)} نقطة",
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

        guild_obj = data.get("guild") if isinstance(data.get("guild"), dict) else {}
        guild_info = None
        if guild_obj.get("name") and guild_obj.get("name") not in ("-", "بدون كلان", "No guild"):
            guild_info = {
                "name": guild_obj.get("name"),
                "level": guild_obj.get("level") or "-",
                "members": f"{guild_obj.get('members', '-')}/{guild_obj.get('capacity', '-')}" if guild_obj.get("capacity") else str(guild_obj.get("members") or "-"),
                "id": guild_obj.get("id") or "-",
            }

        skills_list = []
        for sk in (data.get("skills") or [])[:4]:
            if isinstance(sk, dict) and sk.get("name"):
                skills_list.append({
                    "character": sk.get("character") or "",
                    "name": sk.get("name") or "",
                    "type": "فعّالة" if sk.get("type") == "active" else "مساندة",
                })

        return {
            "status": "success",
            "game": "free_fire",
            "game_name": "فري فاير (Free Fire)",
            "nickname": data.get("nickname") or "لاعب فري فاير",
            "account_id": clean_id,
            "avatar": data.get("head_pic_url") or data.get("avatar_url") or "/static/dashboard/images/games/freefire.png",
            "banner_url": data.get("banner_url") or "",
            "region": data.get("region") or "",
            "region_code": data.get("region_code") or "",
            "bio": data.get("bio") or data.get("signature") or "",
            "verified": bool(data.get("has_v_badge")),
            "stats": stats,
            "ranks": ranks,
            "guild": guild_info,
            "skills": skills_list,
            "supports_ai": True,
        }

    # 2. Roblox (Official API + RoProxy fallback for restricted networks)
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

        # Fetch profile, avatar, friends & followers concurrently
        def _safe_get(sub, path):
            try:
                return cls._roblox_request("GET", sub, path)
            except Exception:
                return None

        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as ex:
            f_profile = ex.submit(_safe_get, "users", f"/v1/users/{user_id}")
            f_thumb = ex.submit(_safe_get, "thumbnails", f"/v1/users/avatar-headshot?userIds={user_id}&size=180x180&format=Png&isCircular=false")
            f_friends = ex.submit(_safe_get, "friends", f"/v1/users/{user_id}/friends/count")
            f_followers = ex.submit(_safe_get, "friends", f"/v1/users/{user_id}/followers/count")

            profile = f_profile.result()
            thumb = f_thumb.result()
            friends = f_friends.result()
            followers = f_followers.result()

        if not profile or not profile.get("name"):
            return {"status": "error", "message": "تعذر العثور على تفاصيل هذا الحساب في Roblox."}

        avatar = ""
        if thumb and thumb.get("data"):
            avatar = thumb["data"][0].get("imageUrl") or ""

        created_raw = str(profile.get("created") or "")
        created_date = created_raw[:10] if len(created_raw) >= 10 else created_raw

        stats = [
            {"label": "اسم المستخدم", "value": f"@{profile.get('name')}"},
            {"label": "تاريخ الإنشاء", "value": created_date or "غير متاح"},
            {"label": "الحالة", "value": "محظور" if profile.get("isBanned") else "نشط ✅"},
        ]
        if friends and "count" in friends:
            stats.append({"label": "الأصدقاء", "value": f"{friends['count']:,}"})
        if followers and "count" in followers:
            stats.append({"label": "المتابعون", "value": f"{followers['count']:,}"})

        return {
            "status": "success",
            "game": "roblox",
            "game_name": "روبلوكس (Roblox)",
            "nickname": profile.get("displayName") or profile.get("name"),
            "account_id": str(user_id),
            "avatar": avatar,
            "region": "عالمي (Global)",
            "bio": (profile.get("description") or "").strip()[:220],
            "verified": bool(profile.get("hasVerifiedBadge")),
            "profile_url": f"https://www.roblox.com/users/{user_id}/profile",
            "stats": stats,
        }

    # 3. Genshin Impact (Enka.Network official public API)
    @classmethod
    def _lookup_genshin(cls, query: str) -> dict:
        uid = re.sub(r"\D", "", query)
        if len(uid) < 9 or len(uid) > 10:
            return {"status": "error", "message": "معرف Genshin Impact (UID) يجب أن يتكون من 9 إلى 10 أرقام."}

        region_map = {
            "6": "أمريكا (America)",
            "7": "أوروبا (Europe)",
            "8": "آسيا (Asia)",
            "9": "تايوان / هونغ كونغ",
            "1": "الصين (CN)",
            "2": "الصين (CN)",
            "5": "الصين (Bilibili)",
        }

        r = requests.get(f"https://enka.network/api/uid/{uid}/?info", headers=cls._HEADERS, timeout=10)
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

        stats = [
            {"label": "مستوى المغامرة (AR)", "value": str(info.get("level", "-"))},
            {"label": "مستوى العالم (WL)", "value": str(info.get("worldLevel", "-"))},
            {"label": "الإنجازات", "value": f"{int(info.get('finishAchievementNum', 0)):,}"},
        ]
        if info.get("towerFloorIndex") and info.get("towerLevelIndex"):
            stats.append({
                "label": "الهاوية (Spiral Abyss)",
                "value": f"الطابق {info['towerFloorIndex']}-{info['towerLevelIndex']}"
            })
        if info.get("fetterCount") is not None:
            stats.append({"label": "شخصيات الصداقة القصوى", "value": str(info.get("fetterCount"))})

        return {
            "status": "success",
            "game": "genshin",
            "game_name": "قينشن إمباكت (Genshin Impact)",
            "nickname": info.get("nickname"),
            "account_id": uid,
            "avatar": "",
            "region": region_map.get(uid[0], "عالمي"),
            "bio": (info.get("signature") or "").strip(),
            "verified": False,
            "profile_url": f"https://enka.network/u/{uid}/",
            "stats": stats,
        }

    # 4. Minecraft (PlayerDB public API)
    @classmethod
    def _lookup_minecraft(cls, query: str) -> dict:
        username = re.sub(r"[^A-Za-z0-9_]", "", query)
        if len(username) < 3 or len(username) > 16:
            return {"status": "error", "message": "اسم لاعب Minecraft يجب أن يكون بين 3 و 16 حرفاً إنجليزياً."}

        r = requests.get(f"https://playerdb.co/api/player/minecraft/{quote(username)}", headers=cls._HEADERS, timeout=10)
        data = r.json() if r.content else {}
        if r.status_code != 200 or not data.get("success"):
            return {"status": "error", "message": f"لم يتم العثور على حساب Minecraft Java باسم '{username}'."}

        player = (data.get("data") or {}).get("player") or {}
        uuid = player.get("id") or ""
        return {
            "status": "success",
            "game": "minecraft",
            "game_name": "ماينكرافت (Minecraft Java)",
            "nickname": player.get("username") or username,
            "account_id": uuid,
            "avatar": player.get("avatar") or (f"https://crafthead.net/helm/{uuid}/180.png" if uuid else ""),
            "region": "Java Edition",
            "bio": "",
            "verified": True,
            "stats": [
                {"label": "الاسم الرسمي", "value": player.get("username") or username},
                {"label": "معرف UUID", "value": uuid[:18] + "..." if len(uuid) > 18 else uuid},
                {"label": "النسخة", "value": "حساب أصلي (Premium) ✅"},
            ],
        }

    # 5. Steam (PlayerDB public API)
    @classmethod
    def _lookup_steam(cls, query: str) -> dict:
        clean_id = query.strip()
        r = requests.get(f"https://playerdb.co/api/player/steam/{quote(clean_id)}", headers=cls._HEADERS, timeout=10)
        data = r.json() if r.content else {}
        if r.status_code != 200 or not data.get("success"):
            return {"status": "error", "message": "لم يتم العثور على حساب Steam بهذا المعرف (جرّب Steam64 ID أو الاسم المخصص)."}

        player = (data.get("data") or {}).get("player") or {}
        meta = player.get("meta") or {}
        stats = [
            {"label": "Steam64 ID", "value": str(player.get("id") or clean_id)},
        ]
        if meta.get("steam2id"):
            stats.append({"label": "Steam2 ID", "value": str(meta["steam2id"])})
        if meta.get("loccountrycode"):
            stats.append({"label": "الدولة", "value": str(meta["loccountrycode"])})

        return {
            "status": "success",
            "game": "steam",
            "game_name": "ستيم (Steam)",
            "nickname": player.get("username") or clean_id,
            "account_id": str(player.get("id") or clean_id),
            "avatar": player.get("avatar") or "",
            "region": meta.get("loccountrycode") or "عالمي",
            "bio": "",
            "verified": False,
            "profile_url": meta.get("profileurl") or f"https://steamcommunity.com/profiles/{player.get('id', clean_id)}",
            "stats": stats,
        }

    # 6. Xbox Live (PlayerDB public API)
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
        stats = [
            {"label": "Gamertag", "value": player.get("username") or gamertag},
        ]
        if meta.get("gamerscore") is not None:
            stats.append({"label": "نقاط Gamerscore", "value": f"{int(meta['gamerscore']):,}"})
        if meta.get("accountTier"):
            stats.append({"label": "الفئة", "value": str(meta["accountTier"])})

        return {
            "status": "success",
            "game": "xbox",
            "game_name": "إكس بوكس (Xbox Live)",
            "nickname": player.get("username") or gamertag,
            "account_id": str(player.get("id") or gamertag),
            "avatar": player.get("avatar") or "",
            "region": "Xbox Network",
            "bio": "",
            "verified": False,
            "stats": stats,
        }

    # 7. TikTok (Official oEmbed public verification)
    @classmethod
    def _lookup_tiktok(cls, query: str) -> dict:
        username = query.strip().lstrip("@")
        if not re.match(r"^[A-Za-z0-9._]{2,30}$", username):
            return {"status": "error", "message": "اسم مستخدم تيك توك غير صالح (أحرف إنجليزية وأرقام ونقطة أو _ فقط)."}

        profile_url = f"https://www.tiktok.com/@{username}"
        r = requests.get(
            "https://www.tiktok.com/oembed",
            params={"url": profile_url},
            headers=cls._HEADERS,
            timeout=10,
        )
        if r.status_code != 200:
            return {"status": "error", "message": f"لم يتم العثور على حساب تيك توك عام باسم '@{username}'."}

        data = r.json()
        author = data.get("author_name") or username
        return {
            "status": "success",
            "game": "tiktok",
            "game_name": "تيك توك (TikTok)",
            "nickname": author,
            "account_id": f"@{username}",
            "avatar": "",
            "region": "حساب مؤكد للشحن ✅",
            "bio": data.get("title") or "",
            "verified": False,
            "profile_url": data.get("author_url") or profile_url,
            "stats": [
                {"label": "اسم المستخدم", "value": f"@{username}"},
                {"label": "الاسم المعروض", "value": author},
                {"label": "حالة الحساب", "value": "متاح وصالح للشحن ✅"},
            ],
        }

    # 8. Clash of Clans (Official Supercell API - uses COC_API_TOKEN when configured)
    @classmethod
    def _lookup_clash_of_clans(cls, query: str) -> dict:
        token = cls._get_token("COC_API_TOKEN")
        if not token:
            return {
                "status": "error",
                "message": "فحص كلاش أوف كلانس جاهز برمجياً ويتطلب إضافة مفتاح Supercell المجاني (COC_API_TOKEN) في إعدادات السيرفر."
            }
        tag = query.strip().upper()
        if not tag.startswith("#"):
            tag = "#" + tag
        headers = {**cls._HEADERS, "Authorization": f"Bearer {token}"}
        r = requests.get(f"https://api.clashofclans.com/v1/players/{quote(tag)}", headers=headers, timeout=10)
        if r.status_code == 404:
            return {"status": "error", "message": f"لم يتم العثور على لاعب Clash of Clans بالوسم {tag}."}
        if r.status_code != 200:
            return {"status": "error", "message": "تعذر التحقق من Clash of Clans حالياً."}

        d = r.json()
        stats = [
            {"label": "التاون هول (TH)", "value": str(d.get("townHallLevel", "-"))},
            {"label": "المستوى (XP)", "value": str(d.get("expLevel", "-"))},
            {"label": "الكؤوس", "value": f"{int(d.get('trophies', 0)):,}"},
            {"label": "نجوم الحروب", "value": f"{int(d.get('warStars', 0)):,}"},
        ]
        if d.get("clan"):
            stats.append({"label": "الكلان", "value": d["clan"].get("name", "-")})
        return {
            "status": "success",
            "game": "clash_of_clans",
            "game_name": "كلاش أوف كلانس (Clash of Clans)",
            "nickname": d.get("name", tag),
            "account_id": d.get("tag", tag),
            "avatar": (d.get("league") or {}).get("iconUrls", {}).get("medium", ""),
            "region": (d.get("league") or {}).get("name", ""),
            "bio": "",
            "verified": False,
            "stats": stats,
        }

    # 9. Brawl Stars (Official Supercell API - uses BRAWL_API_TOKEN when configured)
    @classmethod
    def _lookup_brawl_stars(cls, query: str) -> dict:
        token = cls._get_token("BRAWL_API_TOKEN")
        if not token:
            return {
                "status": "error",
                "message": "فحص براول ستارز جاهز برمجياً ويتطلب إضافة مفتاح Supercell المجاني (BRAWL_API_TOKEN) في إعدادات السيرفر."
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
        stats = [
            {"label": "الكؤوس الحالية", "value": f"{int(d.get('trophies', 0)):,}"},
            {"label": "أعلى كؤوس", "value": f"{int(d.get('highestTrophies', 0)):,}"},
            {"label": "انتصارات 3v3", "value": f"{int(d.get('3vs3Victories', 0)):,}"},
            {"label": "عدد الأبطال", "value": str(len(d.get("brawlers") or []))},
        ]
        if d.get("club") and d["club"].get("name"):
            stats.append({"label": "النادي (Club)", "value": d["club"]["name"]})
        return {
            "status": "success",
            "game": "brawl_stars",
            "game_name": "براول ستارز (Brawl Stars)",
            "nickname": d.get("name", tag),
            "account_id": d.get("tag", tag),
            "avatar": "",
            "region": "",
            "bio": "",
            "verified": False,
            "stats": stats,
        }
