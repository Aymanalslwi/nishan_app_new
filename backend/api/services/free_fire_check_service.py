import re
import html
import urllib.request
import urllib.error
import json
import logging
from datetime import datetime, timezone
import concurrent.futures
from django.core.cache import cache

logger = logging.getLogger(__name__)

class FreeFireCheckService:
    # Active master Garena clusters on wzapi:
    # - BD  : Middle East (ME), SG, BD, PK, ID, TH, VN, TW
    # - NA  : Americas (BR, US, SAC, NA) & Europe (EU, CIS, RU)
    # - IND : India (IND)
    GATEWAYS = ["BD", "NA", "IND"]
    REGION_TO_CLUSTER = {
        "ME": "BD", "MEA": "BD", "BD": "BD", "SG": "BD", "PK": "BD",
        "ID": "BD", "TH": "BD", "VN": "BD", "TW": "BD",
        "NA": "NA", "BR": "NA", "US": "NA", "SAC": "NA",
        "EU": "NA", "EUROPE": "NA", "RU": "NA", "CIS": "NA",
        "IND": "IND",
    }

    SKILLS_DICT = {
        # Active Skills
        "4801": {"character": "تاتسويا (Tatsuya)", "name": "اندفاع التمرد (Rebel Rush)", "type": "active", "icon": "rush"},
        "1001": {"character": "ألوك (Alok)", "name": "نبضات الإيقاع (Drop the Beat)", "type": "active", "icon": "music"},
        "2401": {"character": "كرونو (Chrono)", "name": "حقل الزمن (Time Turner)", "type": "active", "icon": "shield"},
        "3701": {"character": "ديميتري (Dimitri)", "name": "نبض الشفاء (Healing Heartbeat)", "type": "active", "icon": "heal"},
        "3201": {"character": "ووكونغ (Wukong)", "name": "التمويه (Camouflage)", "type": "active", "icon": "bush"},
        "4201": {"character": "هومر (Homer)", "name": "موجة الحواس (Senses Shockwave)", "type": "active", "icon": "drone"},
        "3301": {"character": "كاي (K)", "name": "سيد الجميع (Master of All)", "type": "active", "icon": "energy"},
        "4101": {"character": "كينتا (Kenta)", "name": "غضب المبارز (Swordsman's Wrath)", "type": "active", "icon": "blade"},
        "4301": {"character": "A124", "name": "إثارة المعركة (Thrill of Battle)", "type": "active", "icon": "emp"},
        "5301": {"character": "أوريون (Orion)", "name": "السحق القرمزي (Crimson Crush)", "type": "active", "icon": "blood"},
        "5701": {"character": "إيغنيس (Ignis)", "name": "سراب اللهب (Flame Mirage)", "type": "active", "icon": "fire"},
        "5901": {"character": "رايدن (Ryden)", "name": "فخ العنكبوت (Spider Trap)", "type": "active", "icon": "spider"},
        "6101": {"character": "كاسي (Kassie)", "name": "العلاج الكهربائي (Electro Therapy)", "type": "active", "icon": "shock"},
        "3001": {"character": "كلو (Clu)", "name": "تتبع الخطوات (Tracing Steps)", "type": "active", "icon": "radar"},
        "4901": {"character": "سانتينو (Santino)", "name": "مقسم الأشكال (Shape Splitter)", "type": "active", "icon": "dummy"},
        # Passive Skills
        "1803": {"character": "هاياتو (Hayato)", "name": "بوشيدو (Bushido)", "type": "passive", "icon": "armor"},
        "2503": {"character": "كيلي (Kelly)", "name": "الركض السريع (Dash)", "type": "passive", "icon": "speed"},
        "5801": {"character": "سونيا (Sonia)", "name": "درع النانو (Nano Lifeshield)", "type": "passive", "icon": "resurrect"},
        "1503": {"character": "موكو (Moco)", "name": "عين الهاكر (Hacker's Eye)", "type": "passive", "icon": "eye"},
        "2803": {"character": "لوكيتا (Luqueta)", "name": "هاتريك (Hat Trick)", "type": "passive", "icon": "health"},
        "2003": {"character": "لورا (Laura)", "name": "القناص الماهر (Sharp Shooter)", "type": "passive", "icon": "scope"},
        "2703": {"character": "ولفراه (Wolfrahh)", "name": "مركز الأضواء (Limelight)", "type": "passive", "icon": "crit"},
        "2903": {"character": "جوتا (Jota)", "name": "الغارات المتواصلة (Sustained Raids)", "type": "passive", "icon": "vamp"},
        "1403": {"character": "مكسيم (Maxim)", "name": "الشراهة (Gluttony)", "type": "passive", "icon": "fast_med"},
        "3801": {"character": "ليون (Leon)", "name": "صافرة النهاية (Buzzer Beater)", "type": "passive", "icon": "regen"},
        "3601": {"character": "ثيفا (Thiva)", "name": "أجواء حيوية (Vital Vibes)", "type": "passive", "icon": "revive"},
        "4401": {"character": "آيريس (Iris)", "name": "شجار الجدار (Wall Brawl)", "type": "passive", "icon": "wall_pen"},
        "4701": {"character": "لونا (Luna)", "name": "قتال أم هروب (Fight or Flight)", "type": "passive", "icon": "fire_rate"},
        "5601": {"character": "سوزي (Suzy)", "name": "علامة المال (Money Mark)", "type": "passive", "icon": "bounty"},
        "6001": {"character": "كايروس (Kairos)", "name": "كاسر الدفاع (Defense Breaker)", "type": "passive", "icon": "pierce"},
        "6201": {"character": "ليلا (Lila)", "name": "ضربة الثلج (Gloo Strike)", "type": "passive", "icon": "gloo"},
        "3101": {"character": "دي بي (D-Bee)", "name": "إيقاعات الرصاص (Bullet Beats)", "type": "passive", "icon": "dance"},
        "3401": {"character": "مارو (Maro)", "name": "حماس الصقر (Falcon Fervor)", "type": "passive", "icon": "range"},
        "1903": {"character": "رافائيل (Rafael)", "name": "الموت الصامت (Dead Silent)", "type": "passive", "icon": "silence"},
        "1603": {"character": "أنطونيو (Antonio)", "name": "رجل العصابات (Gangster's Spirit)", "type": "passive", "icon": "shield_hp"},
        "1703": {"character": "كارولين (Caroline)", "name": "الرشاقة (Agility)", "type": "passive", "icon": "shotgun_spd"},
        "1303": {"character": "بالوما (Paloma)", "name": "تاجر الأسلحة (Arms-Dealing)", "type": "passive", "icon": "ammo"},
        "1203": {"character": "كلا (Kla)", "name": "المواي تاي (Muay Thai)", "type": "passive", "icon": "fist"},
        "1103": {"character": "نيكيتا (Nikita)", "name": "خبير الأسلحة (Firearms Expert)", "type": "passive", "icon": "reload"},
        "0903": {"character": "أوليفيا (Olivia)", "name": "لمسة الشفاء (Healing Touch)", "type": "passive", "icon": "team_heal"},
        "0803": {"character": "فورد (Ford)", "name": "الإرادة الحديدية (Iron Will)", "type": "passive", "icon": "zone_def"},
        "0703": {"character": "أندرو (Andrew)", "name": "خبير الدروع (Armor Specialist)", "type": "passive", "icon": "vest"},
        "2603": {"character": "ستيفي (Steffie)", "name": "الملاذ الملون (Painted Refuge)", "type": "passive", "icon": "spray"},
        "2303": {"character": "كابيلا (Kapella)", "name": "أغنية الشفاء (Healing Song)", "type": "passive", "icon": "buff"},
        "2203": {"character": "نوتورا (Notora)", "name": "بركة المتسابق (Racer's Blessing)", "type": "passive", "icon": "car_heal"},
        "2103": {"character": "ألفارو (Alvaro)", "name": "فن التدمير (Art of Demolition)", "type": "passive", "icon": "explosive"},
        "3901": {"character": "أوثو (Otho)", "name": "ضباب الذاكرة (Memory Mist)", "type": "passive", "icon": "mark"},
        "4001": {"character": "نايري (Nairi)", "name": "حديد الثلج (Ice Iron)", "type": "passive", "icon": "repair_gloo"},
        "4601": {"character": "شيرو (Shirou)", "name": "تسليم الضرر (Damage Delivered)", "type": "passive", "icon": "revenge"},
        "5001": {"character": "جي بيبس (J.Biebs)", "name": "الحارس الصامت (Silent Sentinel)", "type": "passive", "icon": "ep_shield"},
    }

    @classmethod
    def lookup_player(cls, player_id: str, region: str = None, include_ai: bool = True, include_full: bool = True) -> dict:
        clean_id = re.sub(r'\D', '', str(player_id or ''))
        if not clean_id or len(clean_id) < 5 or len(clean_id) > 15:
            return {
                "status": "error",
                "message": "يرجى إدخال معرّف لاعب صحيح (أرقام فقط بين 5 إلى 14 رقماً)."
            }

        reg_clean = (region or "").upper().strip()
        if reg_clean == "AUTO":
            reg_clean = ""

        cache_key = f"ff_profile_v6_{clean_id}_{reg_clean or 'auto'}_{'full' if include_full else 'fast'}_{'ai' if include_ai else 'noai'}"
        try:
            cached = cache.get(cache_key)
            if cached:
                return cached
        except Exception:
            pass

        # Map requested region to its live Garena master cluster
        preferred_cluster = cls.REGION_TO_CLUSTER.get(reg_clean)
        results_by_cluster = {}
        gateway_errors = 0
        queried_clusters = 0

        # Fast-path: if user specified a region with a known cluster, query that cluster directly first
        if preferred_cluster:
            queried_clusters += 1
            direct_res = cls._fetch_gateway_fast(clean_id, preferred_cluster)
            if direct_res and direct_res.get("status") == "success":
                results_by_cluster[preferred_cluster] = direct_res
            elif direct_res and direct_res.get("_gateway_error"):
                gateway_errors += 1

        # Auto mode (or fallback if direct cluster had no match): query remaining active clusters concurrently
        if not results_by_cluster:
            clusters = [gw for gw in cls.GATEWAYS if gw != preferred_cluster] if preferred_cluster else list(cls.GATEWAYS)
            queried_clusters += len(clusters)
            executor = concurrent.futures.ThreadPoolExecutor(max_workers=len(clusters))
            try:
                future_to_gw = {executor.submit(cls._fetch_gateway_fast, clean_id, gw): gw for gw in clusters}
                try:
                    for future in concurrent.futures.as_completed(future_to_gw, timeout=7.0):
                        gw = future_to_gw[future]
                        try:
                            res = future.result()
                            if res and res.get("status") == "success":
                                results_by_cluster[gw] = res
                            elif res and res.get("_gateway_error"):
                                gateway_errors += 1
                        except Exception:
                            gateway_errors += 1
                except Exception as e:
                    gateway_errors += 1
                    logger.warning(f"Concurrent lookup partial timeout for {clean_id}: {e}")
            finally:
                # Never block waiting on hung sockets
                executor.shutdown(wait=False, cancel_futures=True)

        final_result = None
        if results_by_cluster:
            winning_gw, best = cls._select_best_result(results_by_cluster, reg_clean, preferred_cluster)
            if best:
                # Enrich full combat stats & wishlist from /get_all on ONLY the winning cluster
                if include_full and winning_gw:
                    enriched = cls._fetch_gateway_full(clean_id, winning_gw)
                    if enriched and enriched.get("status") == "success":
                        best = enriched
                final_result = best

        if not final_result:
            # Fallback to cleaned FreeFireMania parser (strictly no fake ranks/HTML)
            final_result = cls._fallback_freefiremania(clean_id, upstream_outage=(gateway_errors > 0))

        if final_result and final_result.get("status") == "success":
            # Generate AI intel ONCE at the end (never inside worker threads!)
            if include_ai and not final_result.get("ai_intel"):
                try:
                    from api.services.gemini_ai_service import GeminiAIService
                    final_result["ai_intel"] = GeminiAIService.generate_player_intel(final_result)
                except Exception as e:
                    logger.warning(f"Failed to generate Gemini AI intel: {e}")
                    final_result["ai_intel"] = None
            try:
                ttl = 600 if final_result.get("data_source") == "live_garena" else 300
                cache.set(cache_key, final_result, ttl)
            except Exception:
                pass
        return final_result

    @classmethod
    def _select_best_result(cls, results_by_cluster: dict, requested_region: str, preferred_cluster: str):
        """Choose the most accurate, active player profile when multiple Garena clusters share the same UID."""
        if not results_by_cluster:
            return None, None

        def _activity_score(gw: str, r: dict):
            try:
                lvl = int(re.sub(r'\D', '', str(r.get("level") or "0")) or 0)
            except Exception:
                lvl = 0
            try:
                likes = int(re.sub(r'\D', '', str(r.get("likes") or "0")) or 0)
            except Exception:
                likes = 0
            # Extract last_login year to distinguish active accounts from frozen pre-migration clones
            login_str = str(r.get("last_login") or "")
            yr_match = re.search(r'(20\d{2})', login_str)
            login_year = int(yr_match.group(1)) if yr_match else 0
            reg_code = (r.get("region_code") or "").upper()
            exact_reg = 1 if (requested_region and reg_code == requested_region) else 0
            pref_gw = 1 if (preferred_cluster and gw == preferred_cluster) else 0
            # In auto mode for MENA users, prefer active ME accounts on the primary BD cluster
            auto_me = 1 if (not requested_region and reg_code == "ME" and gw == "BD") else 0
            return (exact_reg, pref_gw, auto_me, login_year, lvl, likes)

        return max(results_by_cluster.items(), key=lambda item: _activity_score(item[0], item[1]))

    @classmethod
    def _fetch_gateway_fast(cls, clean_id: str, gw: str) -> dict:
        """Fetch live real-time player profile via fast /get endpoint on an active Garena cluster."""
        headers = {
            "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
            "Accept": "application/json"
        }
        try:
            url = f"https://wzapi.vercel.app/get?uid={clean_id}&region={gw}"
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=7.0) as resp:
                if resp.status == 200:
                    raw = json.loads(resp.read().decode('utf-8', errors='ignore'))
                    basic = raw.get('basic_info') or {}
                    acct_id = str(basic.get('account_id') or clean_id)
                    if basic.get('nickname') and acct_id == clean_id:
                        res = cls._parse_full_data(clean_id, gw, raw, raw, basic)
                        res["data_source"] = "live_garena"
                        return res
            return None
        except urllib.error.HTTPError as he:
            if he.code >= 500:
                return {"_gateway_error": True}
            return None
        except Exception:
            return {"_gateway_error": True}

    @classmethod
    def _fetch_gateway_full(cls, clean_id: str, gw: str) -> dict:
        """Enrich winning cluster result with full combat stats & wishlist via /get_all."""
        headers = {
            "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
            "Accept": "application/json"
        }
        try:
            url = f"https://wzapi.vercel.app/get_all?uid={clean_id}&region={gw}"
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=22.0) as response:
                if response.status == 200:
                    raw = json.loads(response.read().decode('utf-8', errors='ignore'))
                    data = raw.get('data') or raw
                    personal_show = data.get('personal_show') or {}
                    basic = personal_show.get('basic_info') or data.get('basic_info') or {}
                    acct_id = str(basic.get('account_id') or clean_id)
                    if basic.get('nickname') and acct_id == clean_id:
                        res = cls._parse_full_data(clean_id, gw, data, personal_show, basic)
                        res["data_source"] = "live_garena"
                        return res
        except Exception:
            pass
        return None

    @staticmethod
    def _clean_garena_text(text: str) -> str:
        """Remove Garena inline color/style bracket codes like [00FF00] or [b] cleanly."""
        if not text:
            return ""
        cleaned = re.sub(r'\[(?:/?(?:[0-9a-fA-F]{6,8}|[biucBIUC]))\]', '', str(text))
        return re.sub(r'\s{2,}', ' ', cleaned).strip()

    @classmethod
    def _parse_full_data(cls, clean_id: str, gw: str, root_data: dict, personal_show: dict, basic: dict) -> dict:
        profile = personal_show.get('profile_info') or root_data.get('outfit', {}).get('profile') or root_data.get('profile_info') or {}
        social = personal_show.get('social_info') or root_data.get('social_info') or {}
        clan = personal_show.get('clan_basic_info') or personal_show.get('clan_info') or root_data.get('clan_basic_info') or {}
        pet = personal_show.get('pet_info') or root_data.get('pet_info') or {}
        credit = personal_show.get('credit_score_info') or root_data.get('credit_score_info') or {}
        diamond_res = personal_show.get('diamond_cost_res') or root_data.get('diamond_cost_res') or {}
        captain = personal_show.get('captain_basic_info') or root_data.get('captain_basic_info') or {}

        # 1. Dates & Account Age calculation
        created_ts = basic.get('create_at')
        age_info = cls._calc_account_age(created_ts)

        # Guest vs Linked detection & V-Badge Partner detection (only real partners/influencers)
        account_type = basic.get('account_type', 1)
        is_guest = (account_type == 0) or bool(basic.get('is_guest'))
        account_type_label = "حساب ضيف (غير مربوط)" if is_guest else ""

        raw_nickname = basic.get('nickname', '')
        raw_bio_str = social.get('signature') or basic.get('signature') or ''
        pin_id_val = str(basic.get('pin_id', '') or '')
        # Only true partners who have the Ⓥ symbol in nickname/bio, influencer flag, or Garena Partner Pin (208000001)
        has_v_badge = bool('Ⓥ' in raw_nickname or 'Ⓥ' in raw_bio_str or '[ffd319]Ⓥ' in raw_bio_str or basic.get('is_influencer') or pin_id_val == '208000001')
        nickname = cls._clean_garena_text(raw_nickname)
        bio_str = cls._clean_garena_text(raw_bio_str)

        last_login_ts = basic.get('last_login_at')
        last_login_str = "-"
        if last_login_ts:
            try:
                dt_login = datetime.fromtimestamp(int(last_login_ts), tz=timezone.utc)
                last_login_str = dt_login.strftime('%Y-%m-%d %H:%M')
            except Exception:
                last_login_str = str(last_login_ts)

        # 2. Ranks Parsing (BR & CS)
        br_points = basic.get('ranking_points', 0)
        cs_points = basic.get('cs_ranking_points', 0)
        br_rank_code = basic.get('rank', 0)
        cs_rank_code = basic.get('cs_rank', 0)
        br_max_code = basic.get('max_rank', 0)
        cs_max_code = basic.get('cs_max_rank', 0)

        br_rank = cls._parse_rank(br_rank_code, br_points, is_cs=False)
        cs_rank = cls._parse_rank(cs_rank_code, cs_points, is_cs=True)
        br_max_rank = cls._parse_rank(br_max_code, 0, is_cs=False)
        cs_max_rank = cls._parse_rank(cs_max_code, 0, is_cs=True)

        # 3. Equipped Clothes
        clothes_raw = profile.get('clothes', [])
        clothes_list = cls._parse_clothes(clothes_raw)

        # 4. Equipped Character & Skills
        avatar_id = str(profile.get('avatar_id', ''))
        char_img = f"https://ff-itmes-api.vercel.app/?item_id={avatar_id}" if avatar_id and avatar_id != '0' else ""
        skills_raw = profile.get('equiped_skills', [])
        skills_list = cls._parse_skills(skills_raw)

        # 5. Equipped Backpack & Weapons
        backpack_id = str(basic.get('game_bag_show', 0))
        backpack_img = f"https://ff-itmes-api.vercel.app/?item_id={backpack_id}" if backpack_id and backpack_id != '0' else ""

        weapons_raw = basic.get('weapon_skin_shows', []) or root_data.get('outfit', {}).get('show_selected_items', [])
        weapons_list = []
        for wid in weapons_raw:
            wid_str = str(wid)
            if wid_str and wid_str != '0':
                weapons_list.append({
                    "id": wid_str,
                    "image_url": f"https://ff-itmes-api.vercel.app/?item_id={wid_str}"
                })
        primary_weapon_img = weapons_list[0]["image_url"] if weapons_list else ""

        # 6. Banner, Head Pic & Pin
        banner_id = str(basic.get('banner_id', ''))
        head_pic = str(basic.get('head_pic', ''))
        pin_id = str(basic.get('pin_id', ''))
        banner_url = f"https://ff-itmes-api.vercel.app/?item_id={banner_id}" if banner_id and banner_id != '0' else ""
        head_pic_url = f"https://ff-itmes-api.vercel.app/?item_id={head_pic}" if head_pic and head_pic != '0' else ""
        pin_url = f"https://ff-itmes-api.vercel.app/?item_id={pin_id}" if pin_id and pin_id != '0' else ""

        # 7. Passes & History
        history_ep = personal_show.get('history_ep_info') or root_data.get('history_ep_info') or []
        passes_data = cls._parse_passes(basic, history_ep)

        # 8. Wishlist
        wishlist_raw = root_data.get('wishlist', {})
        wishlist_items = cls._parse_wishlist(wishlist_raw)

        # 9. Combat Stats (Battle Royale: Solo, Duo, Squad)
        stats_raw = root_data.get('stats', {})
        br_stats = cls._parse_br_stats(stats_raw)

        # 10. Clash Squad Stats
        cs_stats_raw = root_data.get('cs_stats', {})
        cs_stats = cls._parse_cs_stats(cs_stats_raw)

        # 11. Heroic & Grandmaster History
        heroic_history_raw = root_data.get('heroic_history', {})
        heroic_info = cls._parse_heroic_history(heroic_history_raw)

        # 12. Region Labels
        actual_region = (basic.get('region') or gw).upper()
        region_labels = {
            "ME": "الشرق الأوسط (ME)",
            "IND": "إندونيسيا والهند (IND)",
            "BR": "البرازيل (BR)",
            "US": "أمريكا الشمالية (US)",
            "SG": "سنغافورة (SG)",
            "EU": "أوروبا (EU)",
            "RU": "روسيا (RU)",
            "BD": "بنغلاديش (BD)",
            "PK": "باكستان (PK)",
            "VN": "فيتنام (VN)",
            "TH": "تايلاند (TH)",
            "ID": "إندونيسيا (ID)",
            "SAC": "أمريكا الجنوبية (SAC)",
            "TW": "تايوان (TW)",
            "NA": "أمريكا الشمالية (NA)",
        }
        display_region = region_labels.get(actual_region, actual_region)

        # 13. Pet Info
        pet_id = str(pet.get('id', '')) or str(pet.get('skin_id', ''))
        pet_img = f"https://ff-itmes-api.vercel.app/?item_id={pet_id}" if pet_id and pet_id != '0' else ""

        result_data = {
            "status": "success",
            "uid": clean_id,
            "nickname": nickname or f'Player {clean_id}',
            "is_guest": is_guest,
            "account_type_label": account_type_label,
            "has_v_badge": has_v_badge,
            "level": str(basic.get('level', '-')),
            "exp": str(basic.get('exp', '-')),
            "likes": str(basic.get('liked', '0')),
            "region": display_region,
            "region_code": actual_region,
            "created_at": age_info["date"],
            "account_age": age_info["age_str"],
            "account_era": age_info["era"],
            "account_days": age_info["days"],
            "last_login": last_login_str,
            "credit_score": str(credit.get('credit_score', 100)),
            "diamond_cost": str(diamond_res.get('diamond_cost', 0)),
            "bio": bio_str or "لا يوجد توقيع",
            "avatar_id": avatar_id,
            "head_pic": head_pic,
            "head_pic_url": head_pic_url,
            "banner_id": banner_id,
            "banner_url": banner_url,
            "pin_id": pin_id,
            "pin_url": pin_url,
            "weapon_img": primary_weapon_img,
            "weapons": weapons_list,
            "backpack_img": backpack_img,
            "backpack_id": backpack_id if backpack_id != '0' else "",
            # Ranks
            "br_rank": br_rank,
            "br_rank_title": br_rank["title"],
            "br_rank_tier": br_rank["tier"],
            "br_points": str(br_points),
            "br_max_rank": br_max_rank["title"],
            "cs_rank": cs_rank,
            "cs_rank_title": cs_rank["title"],
            "cs_rank_tier": cs_rank["tier"],
            "cs_points": str(cs_points),
            "cs_max_rank": cs_max_rank["title"],
            # Outfits & Loadout
            "clothes": clothes_list,
            "char_full_img": (
                next((s.get('char_full_img') for s in skills_list if s.get('is_active') and s.get('char_full_img')), "")
                or next((s.get('char_full_img') for s in skills_list if s.get('char_full_img')), "")
                or (f"https://www.freefiremania.com.br/images/personagem/{ { '4800':'tatsuya','1000':'alok','2400':'chrono','3700':'dimitri','3200':'wukong','4200':'homero','3300':'kamir','4100':'kenta','4300':'a124','5300':'orion','5700':'ignis','5900':'ryden','6100':'kassie','3000':'evelyn','4900':'santino','1800':'hayato-yagami','2500':'kelly','5800':'sonia','1500':'moco','2800':'luqueta','2000':'laura','2700':'wolfrahh','2900':'jota','1400':'maxim','3800':'leon','3600':'thiva','4400':'iris','4700':'luna','5600':'suzy','6000':'kairos','6200':'lila','3100':'d-boas','3400':'maro','1900':'rafael','1600':'antonio','1700':'caroline','1300':'paloma','1200':'kla','1100':'nikita','900':'olivia','800':'ford','700':'andrew','2600':'steffie','2300':'kapella','2200':'notora','2100':'alvaro','3900':'otho','4000':'nairi','4600':'shiro','5000':'j-biebs' }.get(avatar_id, '')}-pequena.png" if avatar_id in { '4800':'tatsuya','1000':'alok','2400':'chrono','3700':'dimitri','3200':'wukong','4200':'homero','3300':'kamir','4100':'kenta','4300':'a124','5300':'orion','5700':'ignis','5900':'ryden','6100':'kassie','3000':'evelyn','4900':'santino','1800':'hayato-yagami','2500':'kelly','5800':'sonia','1500':'moco','2800':'luqueta','2000':'laura','2700':'wolfrahh','2900':'jota','1400':'maxim','3800':'leon','3600':'thiva','4400':'iris','4700':'luna','5600':'suzy','6000':'kairos','6200':'lila','3100':'d-boas','3400':'maro','1900':'rafael','1600':'antonio','1700':'caroline','1300':'paloma','1200':'kla','1100':'nikita','900':'olivia','800':'ford','700':'andrew','2600':'steffie','2300':'kapella','2200':'notora','2100':'alvaro','3900':'otho','4000':'nairi','4600':'shiro','5000':'j-biebs' } else "")
                or "https://www.freefiremania.com.br/images/personagem/alok-pequena.png"
            ),
            "character": {
                "avatar_id": avatar_id,
                "char_img": char_img,
                "char_full_img": (
                    next((s.get('char_full_img') for s in skills_list if s.get('is_active') and s.get('char_full_img')), "")
                    or next((s.get('char_full_img') for s in skills_list if s.get('char_full_img')), "")
                    or "https://www.freefiremania.com.br/images/personagem/alok-pequena.png"
                ),
                "skills": skills_list
            },
            "skills": skills_list,
            # Passes
            "passes": passes_data,
            # Wishlist
            "wishlist": wishlist_items,
            # Combat Stats
            "stats": br_stats,
            "cs_stats": cs_stats,
            "heroic_history": heroic_info,
            # Guild
            "guild": {
                "name": cls._clean_garena_text(clan.get('clan_name') or clan.get('name') or '') or "بدون كلان",
                "id": str(clan.get('clan_id', '0')),
                "level": str(clan.get('clan_level', '0')),
                "members": f"{clan.get('member_num', 0)}/{clan.get('capacity', 0)}" if clan.get('capacity') else "-",
                "captain_name": cls._clean_garena_text(captain.get('nickname', '')),
                "captain_id": str(clan.get('captain_id', ''))
            },
            # Pet
            "pet": {
                "has_pet": bool(pet.get('name') or pet_img),
                "name": pet.get('name') or ("حيوان أليف" if pet_img else "بدون حيوان أليف"),
                "level": str(pet.get('level', '-')),
                "exp": str(pet.get('exp', '-')),
                "image_url": pet_img
            },
            "ai_intel": None
        }

        return result_data

    @classmethod
    def _calc_account_age(cls, create_ts) -> dict:
        if not create_ts or str(create_ts).strip() in ("-", "0", "None"):
            return {"date": "-", "age_str": "-", "era": "لاعب نشط", "days": 0}
        try:
            raw = str(create_ts).strip()
            if raw.isdigit():
                created_dt = datetime.fromtimestamp(int(raw), tz=timezone.utc)
            else:
                created_dt = None
                for fmt in ("%B %d, %Y %H:%M:%S", "%B %d, %Y", "%Y-%m-%d %H:%M:%S", "%Y-%m-%d"):
                    try:
                        created_dt = datetime.strptime(raw, fmt).replace(tzinfo=timezone.utc)
                        break
                    except ValueError:
                        continue
                if created_dt is None:
                    return {"date": raw, "age_str": "-", "era": "لاعب نشط", "days": 0}
            now = datetime.now(timezone.utc)
            diff_days = max(0, (now - created_dt).days)

            years = diff_days // 365
            rem_days = diff_days % 365
            months = rem_days // 30
            days = rem_days % 30

            parts = []
            if years > 0:
                parts.append(f"{years} {'سنة' if years == 1 else 'سنتين' if years == 2 else 'سنوات'}")
            if months > 0:
                parts.append(f"{months} {'شهر' if months == 1 else 'شهرين' if months == 2 else 'أشهر'}")
            if days > 0 or not parts:
                parts.append(f"{days} {'يوم' if days == 1 else 'يومين' if days == 2 else 'أيام'}")

            age_str = " و ".join(parts) + f" ({diff_days:,} يوماً)"

            if created_dt.year <= 2019:
                era = "الجيل الأول (2017-2019)"
            elif created_dt.year <= 2021:
                era = "حساب كلاسيكي (2020-2021)"
            elif created_dt.year <= 2023:
                era = "لاعب مخضرم (المواسم المتوسطة) ⚡"
            else:
                era = "جيل حديث 🔥"

            return {
                "date": created_dt.strftime("%Y-%m-%d"),
                "age_str": age_str,
                "era": era,
                "days": diff_days
            }
        except Exception:
            return {"date": str(create_ts), "age_str": "-", "era": "لاعب نشط", "days": 0}

    @classmethod
    def _parse_rank(cls, rank_code, points, is_cs=False) -> dict:
        rc = int(rank_code or 0)
        pts = int(points or 0)
        rank_mode = 'cs' if is_cs else 'br'

        # Garena modern 300-series rank codes:
        # 301-303: Bronze I-III | 304-306: Silver I-III | 307-310: Gold I-IV
        # 311-314: Platinum I-IV | 315-318: Diamond I-IV | 319-321: Heroic
        # 322-325: Master | 326+: Grandmaster
        if rc >= 326 or (not is_cs and pts >= 6000) or (is_cs and rc == 0 and pts >= 100):
            stars = min(5, max(1, rc - 325)) if rc >= 326 else 1
            tier_code = "GM1"
            res = {
                "title": "غراند ماستر (Grandmaster)",
                "tier": "grandmaster",
                "sub_tier": "المتصدرين",
                "tier_num": 8,
                "stars": stars
            }
        elif (322 <= rc <= 325) or (not is_cs and pts >= 4200) or (is_cs and rc == 0 and pts >= 50):
            stars = (rc - 321) if (322 <= rc <= 325) else max(1, min(5, pts // 10 if is_cs else (pts - 4200) // 300))
            tier_code = "M1"
            res = {
                "title": f"ماستر {stars}★ (Master)",
                "tier": "master",
                "sub_tier": f"{stars} نجوم",
                "tier_num": 7,
                "stars": stars
            }
        elif (319 <= rc <= 321) or (not is_cs and pts >= 3200) or (is_cs and rc == 0 and pts >= 25):
            stars = (rc - 318) if (319 <= rc <= 321) else max(1, min(5, pts // 5 if is_cs else (pts - 3200) // 200))
            tier_code = "H1"
            res = {
                "title": f"بطولي {stars}★ (Heroic)",
                "tier": "heroic",
                "sub_tier": f"{stars} نجوم",
                "tier_num": 6,
                "stars": stars
            }
        elif (315 <= rc <= 318) or (141 <= rc <= 144) or (not is_cs and pts >= 2600):
            sub = (rc - 314) if (315 <= rc <= 318) else ((rc - 140) if (141 <= rc <= 144) else (4 if pts >= 3050 else 3 if pts >= 2900 else 2 if pts >= 2750 else 1))
            roman = ["I", "II", "III", "IV"][min(3, max(0, sub - 1))]
            tier_code = "D1"
            res = {
                "title": f"ألماسي {roman} (Diamond)",
                "tier": "diamond",
                "sub_tier": roman,
                "tier_num": 5,
                "stars": sub
            }
        elif (311 <= rc <= 314) or (131 <= rc <= 134) or (not is_cs and pts >= 2100):
            sub = (rc - 310) if (311 <= rc <= 314) else ((rc - 130) if (131 <= rc <= 134) else (4 if pts >= 2475 else 3 if pts >= 2350 else 2 if pts >= 2225 else 1))
            roman = ["I", "II", "III", "IV"][min(3, max(0, sub - 1))]
            tier_code = "P1"
            res = {
                "title": f"بلاتينيوم {roman} (Platinum)",
                "tier": "platinum",
                "sub_tier": roman,
                "tier_num": 4,
                "stars": sub
            }
        elif (307 <= rc <= 310) or (121 <= rc <= 124) or (not is_cs and pts >= 1600):
            sub = (rc - 306) if (307 <= rc <= 310) else ((rc - 120) if (121 <= rc <= 124) else (4 if pts >= 1975 else 3 if pts >= 1850 else 2 if pts >= 1725 else 1))
            roman = ["I", "II", "III", "IV"][min(3, max(0, sub - 1))]
            tier_code = "G1"
            res = {
                "title": f"ذهبي {roman} (Gold)",
                "tier": "gold",
                "sub_tier": roman,
                "tier_num": 3,
                "stars": sub
            }
        elif (304 <= rc <= 306) or (111 <= rc <= 113) or (not is_cs and pts >= 1300):
            sub = (rc - 303) if (304 <= rc <= 306) else ((rc - 110) if (111 <= rc <= 113) else (3 if pts >= 1500 else 2 if pts >= 1400 else 1))
            roman = ["I", "II", "III"][min(2, max(0, sub - 1))]
            tier_code = "S1"
            res = {
                "title": f"فضي {roman} (Silver)",
                "tier": "silver",
                "sub_tier": roman,
                "tier_num": 2,
                "stars": sub
            }
        else:
            sub = (rc - 300) if (301 <= rc <= 303) else ((rc - 100) if (101 <= rc <= 103) else 1)
            roman = ["I", "II", "III"][min(2, max(0, sub - 1))]
            tier_code = "B1"
            res = {
                "title": f"برونزي {roman} (Bronze)",
                "tier": "bronze",
                "sub_tier": roman,
                "tier_num": 1,
                "stars": sub
            }

        res["tier_code"] = tier_code
        # Grandmaster emblem is hosted under 'br/GM1-280x280.png' on Free Fire Mania for both modes
        if tier_code == "GM1":
            res["badge_img"] = "https://www.freefiremania.com.br/images/patentes/br/GM1-280x280.png"
        else:
            res["badge_img"] = f"https://www.freefiremania.com.br/images/patentes/{rank_mode}/{tier_code}-280x280.png"
        return res

    @classmethod
    def _parse_clothes(cls, clothes_raw) -> list:
        classified = []
        seen_slots = set()
        for cid in clothes_raw:
            cid_str = str(cid)
            p3 = cid_str[:3]
            if p3 == '203':
                slot_key, slot_name, order = 'top', 'قميص / سترة', 4
            elif p3 == '204':
                slot_key, slot_name, order = 'bottom', 'بنطال / سروال', 5
            elif p3 == '205':
                slot_key, slot_name, order = 'shoes', 'حذاء / سنيكرز', 6
            elif p3 == '214':
                slot_key, slot_name, order = 'face', 'مكياج / رسم الوجه', 3
            elif p3 in ('212', '202'):
                slot_key, slot_name, order = 'mask', 'قناع / نظارة', 2
            elif p3 in ('211', '201'):
                if 'head' not in seen_slots:
                    slot_key, slot_name, order = 'head', 'رأس / شعر', 1
                else:
                    slot_key, slot_name, order = 'mask', 'قناع / خوذة', 2
            else:
                slot_key, slot_name, order = 'acc', 'إكسسوار / مظهر', 7

            seen_slots.add(slot_key)
            classified.append({
                "item_id": cid_str,
                "slot": slot_name,
                "slot_key": slot_key,
                "order": order,
                "image_url": f"https://ff-itmes-api.vercel.app/?item_id={cid_str}"
            })
        classified.sort(key=lambda x: x['order'])
        return classified

    @classmethod
    def _parse_skills(cls, skills_raw) -> list:
        char_avatar_map = {
            "4801": "4800", "1001": "1000", "2401": "2400", "3701": "3700",
            "3201": "3200", "4201": "4200", "3301": "3300", "4101": "4100",
            "4301": "4300", "5301": "5300", "5701": "5700", "5901": "5900",
            "6101": "6100", "3001": "3000", "4901": "4900", "1803": "1800",
            "2503": "2500", "5801": "5800", "1503": "1500", "2803": "2800",
            "2003": "2000", "2703": "2700", "2903": "2900", "1403": "1400",
            "3801": "3800", "3601": "3600", "4401": "4400", "4701": "4700",
            "5601": "5600", "6001": "6000", "6201": "6200", "3101": "3100",
            "3401": "3400", "1903": "1900", "1603": "1600", "1703": "1700",
            "1303": "1300", "1203": "1200", "1103": "1100", "0903": "900",
            "903": "900", "0803": "800", "803": "800", "0703": "700", "703": "700",
            "2603": "2600", "2303": "2300", "2203": "2200", "2103": "2100",
            "3901": "3900", "4001": "4000", "4601": "4600", "5001": "5000"
        }
        char_slug_map = {
            "4801": "tatsuya", "1001": "alok", "2401": "chrono", "3701": "dimitri",
            "3201": "wukong", "4201": "homero", "3301": "kamir", "4101": "kenta",
            "4301": "a124", "5301": "orion", "5701": "ignis", "5901": "ryden",
            "6101": "kassie", "3001": "evelyn", "4901": "santino", "1803": "hayato-yagami",
            "2503": "kelly", "5801": "sonia", "1503": "moco", "2803": "luqueta",
            "2003": "laura", "2703": "wolfrahh", "2903": "jota", "1403": "maxim",
            "3801": "leon", "3601": "thiva", "4401": "iris", "4701": "luna",
            "5601": "suzy", "6001": "kairos", "6201": "lila", "3101": "d-boas",
            "3401": "maro", "1903": "rafael", "1603": "antonio", "1703": "caroline",
            "1303": "paloma", "1203": "kla", "1103": "nikita", "0903": "olivia",
            "903": "olivia", "0803": "ford", "803": "ford", "0703": "andrew",
            "703": "andrew", "2603": "steffie", "2303": "kapella", "2203": "notora",
            "2103": "alvaro", "3901": "otho", "4001": "nairi", "4601": "shiro",
            "5001": "j-biebs"
        }
        skills_list = []
        for s in skills_raw:
            sid = s.get('slot_id', 0)
            skill_id_str = str(s.get('skill_id', ''))
            meta = cls.SKILLS_DICT.get(skill_id_str, {})
            is_active = (sid == 0) or (meta.get('type') == 'active')
            char_avatar_id = char_avatar_map.get(skill_id_str, skill_id_str)
            char_slug = char_slug_map.get(skill_id_str, '')
            char_full_img = f"https://www.freefiremania.com.br/images/personagem/{char_slug}-pequena.png" if char_slug else ""
            skills_list.append({
                "slot_id": sid,
                "slot_name": "مهارة نشطة (Active)" if is_active else f"مهارة فرعية {sid}",
                "skill_id": skill_id_str,
                "is_active": is_active,
                "character": meta.get('character', 'شخصية فري فاير'),
                "char_slug": char_slug,
                "char_full_img": char_full_img,
                "name": meta.get('name', f'مهارة #{skill_id_str}'),
                "image_url": f"https://ff-itmes-api.vercel.app/?item_id={skill_id_str}",
                "char_avatar_url": char_full_img or f"https://ff-itmes-api.vercel.app/?item_id={char_avatar_id}",
                "icon": meta.get('icon', 'rush' if is_active else 'shield')
            })
        return skills_list

    @classmethod
    def _parse_passes(cls, basic, history_ep) -> dict:
        current_badge_cnt = basic.get('badge_cnt', 0)
        current_badge_id = basic.get('badge_id', 0)
        has_elite_pass = basic.get('has_elite_pass', False)
        season_id = basic.get('season_id', 0)

        booyah_passes = []
        elite_passes = []
        booyah_owned = 0
        elite_owned = 0
        booyah_unowned = 0
        elite_unowned = 0

        for ep in history_ep:
            try:
                ep_event_id = int(ep.get('ep_event_id', 0))
            except Exception:
                ep_event_id = 0
            owned = bool(ep.get('owned_pass', False))
            raw_badge = str(ep.get('ep_badge', '') or '')
            
            # Garena: Elite Pass was Seasons 1 to 55.
            # Booyah Pass started at Season 56 (January 2023 = Booyah Pass S1).
            is_booyah = (ep_event_id >= 56) or bool(ep.get('bp_icon'))

            if is_booyah:
                bp_display_season = (ep_event_id - 55) if ep_event_id >= 56 else ep_event_id
                pass_item = {
                    "season": bp_display_season,
                    "raw_event_id": ep_event_id,
                    "badge_cnt": ep.get('badge_cnt', 0),
                    "owned": owned,
                    "badge_id": raw_badge,
                    "badge_img": "",
                    "bp_icon": ep.get('bp_icon', ''),
                    "max_level": ep.get('max_level', 100)
                }
                booyah_passes.append(pass_item)
                if owned:
                    booyah_owned += 1
                else:
                    booyah_unowned += 1
            else:
                # Elite Pass 1 to 55 (Official Garena item ID: 1001000001 to 1001000055)
                badge_id = f"100100{ep_event_id:04d}" if (1 <= ep_event_id <= 55) else (raw_badge if len(raw_badge) >= 6 else "1001000001")
                badge_img = f"https://ff-itmes-api.vercel.app/?item_id={badge_id}"
                pass_item = {
                    "season": ep_event_id,
                    "badge_cnt": ep.get('badge_cnt', 0),
                    "owned": owned,
                    "badge_id": badge_id,
                    "badge_img": badge_img,
                    "bp_icon": '',
                    "max_level": ep.get('max_level', 100)
                }
                elite_passes.append(pass_item)
                if owned:
                    elite_owned += 1
                else:
                    elite_unowned += 1

        total_owned = booyah_owned + elite_owned
        total_unowned = booyah_unowned + elite_unowned
        total_seasons = len(history_ep)
        activation_rate = round((total_owned / total_seasons * 100)) if total_seasons > 0 else 0

        c_badge_str = str(current_badge_id or '')
        if not c_badge_str or len(c_badge_str) < 6:
            if season_id and int(season_id) > 0:
                c_badge_str = f"100100{int(season_id):04d}"
            else:
                c_badge_str = "1001000055"
        current_pass_img = f"https://ff-itmes-api.vercel.app/?item_id={c_badge_str}"

        return {
            "season_id": season_id,
            "badge_cnt": current_badge_cnt,
            "badge_id": c_badge_str,
            "current_badge_img": current_pass_img,
            "has_elite_pass": has_elite_pass,
            "total_owned": total_owned,
            "total_unowned": total_unowned,
            "total_seasons": total_seasons,
            "activation_rate": activation_rate,
            "booyah_owned": booyah_owned,
            "booyah_unowned": booyah_unowned,
            "elite_owned": elite_owned,
            "elite_unowned": elite_unowned,
            "booyah_passes": booyah_passes,
            "elite_passes": elite_passes,
            "history": (booyah_passes + elite_passes)[:24]
        }

    @classmethod
    def _parse_wishlist(cls, wishlist_raw) -> list:
        items = []
        raw_items = wishlist_raw.get('items', []) if isinstance(wishlist_raw, dict) else (wishlist_raw if isinstance(wishlist_raw, list) else [])
        for it in raw_items:
            iid = str(it.get('item_id', ''))
            rel_ts = it.get('release_time')
            rel_str = "-"
            if rel_ts:
                try:
                    rel_dt = datetime.fromtimestamp(int(rel_ts), tz=timezone.utc)
                    rel_str = rel_dt.strftime('%Y-%m-%d')
                except Exception:
                    rel_str = str(rel_ts)

            # Guess category by prefix
            p3 = iid[:3]
            cat_map = {
                '203': 'قميص / سترة',
                '204': 'بنطال / سروال',
                '205': 'حذاء / سنيكرز',
                '211': 'رأس / شعر',
                '201': 'رأس / قبعة',
                '214': 'رسم الوجه',
                '202': 'قناع / نظارة',
                '212': 'قناع',
                '208': 'رقصة (Emote)',
                '908': 'رقصة أسطورية',
                '907': 'مظهر سلاح',
                '901': 'خلفية / بانر',
                '902': 'صورة رمزية',
                '130': 'حيوان أليف',
                '131': 'سكن حيوان أليف'
            }
            category = cat_map.get(p3, 'عنصر مميز')

            items.append({
                "item_id": iid,
                "category": category,
                "release_date": rel_str,
                "image_url": f"https://ff-itmes-api.vercel.app/?item_id={iid}"
            })
        return items

    @classmethod
    def _parse_br_stats(cls, stats_raw) -> dict:
        def extract_mode(sub):
            if not sub or not isinstance(sub, dict):
                return {
                    "games": 0, "wins": 0, "win_rate": 0, "kills": 0, "deaths": 0,
                    "kd": 0.0, "headshot_rate": 0, "headshots": 0, "damage": 0,
                    "most_kills": 0, "distance_km": 0
                }
            detailed = sub.get('detailed_stats', {})
            games = sub.get('games_played', 0)
            wins = sub.get('wins', 0)
            kills = sub.get('kills', 0)
            deaths = detailed.get('deaths', 0)
            headshots = detailed.get('headshots') or detailed.get('headshot_kills', 0)
            damage = detailed.get('damage', 0)
            most_kills = detailed.get('highest_kills', 0)
            dist_m = detailed.get('distance_travelled', 0)

            kd = round(kills / max(1, deaths), 2)
            win_rate = round((wins / max(1, games)) * 100, 1)
            hs_rate = round((headshots / max(1, kills)) * 100, 1) if kills > 0 else 0

            return {
                "games": games,
                "wins": wins,
                "win_rate": win_rate,
                "kills": kills,
                "deaths": deaths,
                "kd": kd,
                "headshot_rate": hs_rate,
                "headshots": headshots,
                "damage": damage,
                "most_kills": most_kills,
                "distance_km": round(dist_m / 1000, 1)
            }

        return {
            "has_stats": bool(stats_raw),
            "solo": extract_mode(stats_raw.get('solo_stats')),
            "duo": extract_mode(stats_raw.get('duo_stats')),
            "squad": extract_mode(stats_raw.get('quad_stats')),
        }

    @classmethod
    def _parse_cs_stats(cls, cs_stats_raw) -> dict:
        cs = cs_stats_raw.get('cs_stats', {}) if isinstance(cs_stats_raw, dict) else {}
        if not cs or not isinstance(cs, dict):
            return {
                "has_stats": False, "games": 0, "wins": 0, "win_rate": 0,
                "kills": 0, "deaths": 0, "kd": 0.0, "headshot_kills": 0,
                "headshot_rate": 0, "mvp": 0, "damage": 0, "quadra_kills": 0,
                "triple_kills": 0, "knock_downs": 0, "streak": 0
            }
        detailed = cs.get('detailed_stats', {})
        games = cs.get('games_played', 0)
        wins = cs.get('wins', 0)
        kills = cs.get('kills', 0)
        deaths = detailed.get('deaths', 0)
        hs = detailed.get('head_shot_kills') or detailed.get('headshot_count', 0)
        mvp = detailed.get('mvp_count', 0)
        damage = detailed.get('damage', 0)
        quad = detailed.get('four_kills', 0)
        triple = detailed.get('triple_kills', 0)
        knocks = detailed.get('knock_downs', 0)
        streak = detailed.get('streak_wins', 0)

        kd = round(kills / max(1, deaths), 2)
        win_rate = round((wins / max(1, games)) * 100, 1)
        hs_rate = round((hs / max(1, kills)) * 100, 1) if kills > 0 else 0

        return {
            "has_stats": True,
            "games": games,
            "wins": wins,
            "win_rate": win_rate,
            "kills": kills,
            "deaths": deaths,
            "kd": kd,
            "headshot_kills": hs,
            "headshot_rate": hs_rate,
            "mvp": mvp,
            "damage": damage,
            "quadra_kills": quad,
            "triple_kills": triple,
            "knock_downs": knocks,
            "streak": streak
        }

    @classmethod
    def _parse_heroic_history(cls, heroic_raw) -> dict:
        if not heroic_raw or not isinstance(heroic_raw, dict):
            return {"br_seasons": [], "cs_seasons": [], "br_count": 0, "cs_count": 0}
        br = heroic_raw.get('br_reached_season', [])
        cs = heroic_raw.get('cs_reached_season', [])
        return {
            "br_seasons": br,
            "cs_seasons": cs,
            "br_count": len(br),
            "cs_count": len(cs)
        }

    @classmethod
    def _fallback_error_response(cls, clean_id: str, upstream_outage: bool, fallback_blocked: bool) -> dict:
        if upstream_outage and fallback_blocked:
            return {
                "status": "error",
                "message": "خادم فحص فري فاير الخارجي متوقف مؤقتاً عن المصدر (صيانة من خوادم الفحص). يمكنك إتمام الشحن مباشرة بإدخال الآيدي أو تجربة الفحص لاحقاً."
            }
        return {
            "status": "error",
            "message": f"لم يتم العثور على أي حساب مسجل بالمعرّف ({clean_id}) في خوادم فري فاير. تأكد من صحة رقم الآيدي (UID) وأعد المحاولة."
        }

    @classmethod
    def _fallback_freefiremania(cls, clean_id: str, upstream_outage: bool = False) -> dict:
        fallback_blocked = False
        try:
            ff_url = f"https://www.freefiremania.com.br/profile/{clean_id}.html"
            req = urllib.request.Request(
                ff_url,
                headers={
                    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/122.0.0.0 Safari/537.36",
                    "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"
                }
            )
            with urllib.request.urlopen(req, timeout=4.5) as response:
                page_html = response.read().decode('utf-8', errors='ignore')

            has_stats = bool(re.search(r'perfil-chip-lvl|Account created|Level\s*\d+', page_html, re.IGNORECASE))
            if has_stats:
                nickname = ""
                name_match = re.search(r'Player Profile of (.*?) in Free Fire', page_html) or re.search(r'View (.*?)&#039;s Free Fire profile', page_html)
                if name_match:
                    nickname = cls._clean_garena_text(html.unescape(name_match.group(1).strip()))
                if not nickname or nickname.startswith(f"ID {clean_id}"):
                    h1_match = re.search(r'<h1[^>]*>(.*?)</h1>', page_html)
                    if h1_match:
                        cand = h1_match.group(1).replace('Player Profile of ', '').replace(' in Free Fire', '').strip()
                        if cand:
                            nickname = cls._clean_garena_text(html.unescape(cand))

                # Strictly reject generic SEO / tool landing pages returned for missing UIDs
                generic_markers = (
                    "ff id checker", "free fire id check", "uid lookup",
                    "freefiremania", "free fire mania", "id checker", "not found",
                )
                nick_low = (nickname or "").strip().lower()
                is_generic_page = (not nick_low) or any(g in nick_low for g in generic_markers)
                created_match = re.search(r'Account created on</strong>\s*<span>([^<]+)</span>', page_html, re.I)
                created_at = html.unescape(created_match.group(1).strip()) if created_match else "-"
                has_explicit_profile = bool(name_match) or (created_at != "-" and clean_id in page_html)

                if is_generic_page or not has_explicit_profile:
                    return cls._fallback_error_response(clean_id, upstream_outage, fallback_blocked=True)

                level_match = re.search(r'Level\s*(\d+)', page_html, re.IGNORECASE)
                level = level_match.group(1) if level_match else "-"

                # Extract clean numeric likes only (strip any anchor/button HTML)
                likes = "0"
                likes_block = re.search(r'Likes</strong>\s*<span>(.*?)</span>', page_html, re.I | re.S) or re.search(r'perfil-chip-likes">[^0-9]*([0-9,\.]+)', page_html, re.I)
                if likes_block:
                    clean_likes = re.sub(r'<[^>]+>', ' ', likes_block.group(1))
                    num_match = re.search(r'[\d,]+', clean_likes)
                    if num_match:
                        likes = num_match.group(0).replace(',', '')

                region_match = re.search(r'Region</strong>\s*<span>([^<]+)</span>', page_html, re.I) or re.search(r'Region:\s*([A-Za-z0-9_-]+)', page_html)
                reg_val = html.unescape(region_match.group(1).strip()) if region_match else "Global"

                last_login_match = re.search(r'Last login on</strong>\s*<span>([^<]+)</span>', page_html, re.I)
                last_login = html.unescape(last_login_match.group(1).strip()) if last_login_match else "-"

                bio_match = re.search(r'data-original-bio="([^"]*)"', page_html)
                bio = cls._clean_garena_text(html.unescape(bio_match.group(1).strip())) if bio_match else "لا يوجد توقيع"

                guild_match = re.search(r'<h2>Guild</h2>\s*<p>([^<]+)</p>', page_html, re.I)
                guild = cls._clean_garena_text(html.unescape(guild_match.group(1).strip())) if guild_match else "بدون كلان"

                avatar_match = re.search(r'avatar"[^>]*src="([^"]+)"', page_html, re.I)
                head_pic_url = avatar_match.group(1).strip() if avatar_match else ""

                # Parse real BR & CS ranks from FFM cards (never fake Bronze I!)
                def _extract_ffm_rank(mode_label):
                    card = re.search(
                        rf'perfil-patente-mode">{mode_label}</span>(.*?)</div>',
                        page_html, re.I | re.S
                    )
                    if not card:
                        return {"title": "غير متاح", "tier": "unknown", "sub_tier": "-", "tier_num": 0, "stars": 0}, "0"
                    block = card.group(1)
                    name_m = re.search(r'perfil-patente-name">([^<]+)</span>', block, re.I)
                    pts_m = re.search(r'perfil-patente-pts">([^<]+)</span>', block, re.I)
                    r_name = html.unescape(name_m.group(1).strip()) if name_m else "غير متاح"
                    r_pts_raw = pts_m.group(1) if pts_m else "0"
                    r_pts_num = re.search(r'[\d,]+', r_pts_raw)
                    r_pts = r_pts_num.group(0).replace(',', '') if r_pts_num else "0"
                    tier_key = r_name.lower().split()[0] if r_name != "غير متاح" else "unknown"
                    return {"title": r_name, "tier": tier_key, "sub_tier": "-", "tier_num": 1, "stars": 0}, r_pts

                br_rank_obj, br_pts = _extract_ffm_rank("Battle Royale")
                cs_rank_obj, cs_pts = _extract_ffm_rank("Clash Squad")

                age_info = cls._calc_account_age(created_at)

                res = {
                    "status": "success",
                    "data_source": "cached_fallback",
                    "uid": clean_id,
                    "nickname": nickname or f"Player {clean_id}",
                    "level": level,
                    "exp": "-",
                    "likes": likes,
                    "region": reg_val,
                    "region_code": reg_val.upper(),
                    "created_at": age_info.get("date", created_at),
                    "account_age": age_info.get("age_str", "-"),
                    "account_era": age_info.get("era", "حساب مسجل"),
                    "account_days": age_info.get("days", 0),
                    "last_login": last_login,
                    "credit_score": "-",
                    "diamond_cost": "0",
                    "bio": bio,
                    "avatar_id": "",
                    "head_pic": "",
                    "head_pic_url": head_pic_url,
                    "banner_id": "",
                    "banner_url": "",
                    "pin_id": "",
                    "pin_url": "",
                    "weapon_img": "",
                    "weapons": [],
                    "backpack_img": "",
                    "backpack_id": "",
                    "char_full_img": "",
                    "has_v_badge": False,
                    "is_guest": False,
                    "account_type_label": "",
                    "guild": {"name": guild, "level": "-", "members": "-", "id": "-"},
                    "br_rank": br_rank_obj,
                    "br_rank_title": br_rank_obj["title"],
                    "br_rank_tier": br_rank_obj["tier"],
                    "br_points": br_pts,
                    "br_max_rank": "-",
                    "cs_rank": cs_rank_obj,
                    "cs_rank_title": cs_rank_obj["title"],
                    "cs_rank_tier": cs_rank_obj["tier"],
                    "cs_points": cs_pts,
                    "cs_max_rank": "-",
                    "clothes": [],
                    "wishlist": [],
                    "stats": {"has_stats": False},
                    "cs_stats": {"has_stats": False},
                    "passes": {"history": [], "booyah_passes": [], "elite_passes": []},
                    "character": {"skills": []},
                    "skills": [],
                    "heroic_history": {"br_seasons": [], "cs_seasons": [], "br_count": 0, "cs_count": 0},
                    "pet": {"has_pet": False, "name": "لا يوجد", "level": "-", "exp": "-"},
                    "ai_intel": None
                }
                return res
        except urllib.error.HTTPError as he:
            if he.code in (403, 429, 500, 502, 503):
                fallback_blocked = True
            logger.warning(f"FreeFireMania fallback HTTP {he.code}")
        except Exception as e:
            fallback_blocked = True
            logger.warning(f"FreeFireMania fallback error: {e}")

        return cls._fallback_error_response(clean_id, upstream_outage, fallback_blocked)
