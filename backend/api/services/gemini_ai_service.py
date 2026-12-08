import os
import json
import logging
import urllib.request
import urllib.error
from django.conf import settings
from django.core.cache import cache

logger = logging.getLogger(__name__)

class GeminiAIService:
    API_KEY = None
    MODEL = "gemini-flash-lite-latest"

    @classmethod
    def get_api_key(cls):
        if cls.API_KEY:
            return cls.API_KEY

        # Check config.json
        config_path = os.path.join(settings.BASE_DIR, 'config.json')
        if os.path.exists(config_path):
            try:
                with open(config_path, 'r', encoding='utf-8') as f:
                    cfg = json.load(f)
                    cls.API_KEY = cfg.get('GEMINI_API_KEY')
            except Exception as e:
                logger.error(f"Failed to read config.json for GEMINI_API_KEY: {e}")

        if not cls.API_KEY:
            cls.API_KEY = os.environ.get('GEMINI_API_KEY', 'AQ.Ab8RN6IrFrBzutpoRxDzgvciSl32b9Oh2Yd_uGxXJEem0GY6NA')

        return cls.API_KEY

    @classmethod
    def generate_player_intel(cls, player_data):
        """
        Generates deep, authentic, balanced Free Fire AI intelligence:
        - Deep knowledge of FF rules, seasons, reset, heroic/master history.
        - Detailed outfit/drip evaluation (variable score, not static 99%, piece-by-piece analysis).
        - Full account observation: created date, age in days, last login, exp, likes, credit score.
        - Balanced, exciting, objective tone: no insults, no fake flattery, authentic gamer respect.
        """
        uid = player_data.get('uid', '')
        cache_key = f"ff_gemini_intel_v2_{uid}"
        cached_result = cache.get(cache_key)
        if cached_result:
            return cached_result

        api_key = cls.get_api_key()
        if not api_key:
            return None

        # Extract comprehensive account dossier
        nickname = player_data.get('nickname', f'Player {uid}')
        level = player_data.get('level', '1')
        exp = player_data.get('exp', '-')
        likes = player_data.get('likes', '0')
        created_at = player_data.get('created_at', '-')
        account_age = player_data.get('account_age', '-')
        account_era = player_data.get('account_era', 'لاعب نشط')
        account_days = player_data.get('account_days', 0)
        last_login = player_data.get('last_login', 'غير معروف')
        credit_score = player_data.get('credit_score', '100')
        region = player_data.get('region', 'الشرق الأوسط')
        bio = player_data.get('bio', 'لا يوجد')

        # Ranks and Seasons
        br_rank = player_data.get('br_rank_title', 'برونزي')
        br_points = player_data.get('br_points', '0')
        br_max = player_data.get('br_max_rank', '-')
        cs_rank = player_data.get('cs_rank_title', 'برونزي')
        cs_points = player_data.get('cs_points', '0')
        cs_max = player_data.get('cs_max_rank', '-')
        
        # Heroic History
        heroic = player_data.get('heroic_history', {})
        br_heroic_count = heroic.get('br_heroic_count', 0)
        cs_heroic_count = heroic.get('cs_heroic_count', 0)

        # Combat Skills
        skills = player_data.get('skills', [])
        active_skill = next((s for s in skills if s.get('is_active')), {})
        active_skill_name = f"{active_skill.get('character', 'شخصية')} - {active_skill.get('name', '')}" if active_skill else "بدون مهارة نشطة"
        passive_skills = [f"{s.get('character', '')} ({s.get('name', '')})" for s in skills if not s.get('is_active')]
        passives_str = ' + '.join(passive_skills) if passive_skills else "لا توجد مهارات سلبية مجهزة"

        # Clothes & Loadout
        clothes = player_data.get('clothes', [])
        clothes_desc_list = []
        for c in clothes:
            slot = c.get('slot', 'قطعة')
            cid = c.get('item_id', '')
            clothes_desc_list.append(f"{slot} [معرف: #{cid}]")
        clothes_str = '، '.join(clothes_desc_list) if clothes_desc_list else "ملابس افتراضية أساسية"

        weapons = player_data.get('weapons', [])
        weapons_str = f"سلاح ليد مجهز ({len(weapons)} سلاح)" if weapons else "بدون سلاح لوبي معروض"
        backpack = "حقيبة مجهزة" if player_data.get('backpack_id') else "حقيبة عادية"

        # Passes
        passes = player_data.get('passes', {})
        bp_curr = passes.get('booyah_pass', {}).get('badge_cnt', 0)
        bp_history = len(passes.get('booyah_history', []))
        ep_owned = passes.get('elite_owned', 0)

        guild = player_data.get('guild', {})
        guild_name = guild.get('name', 'بدون كلان')
        guild_lvl = guild.get('level', '0')

        prompt = f"""
أنت خبير ومحلل ألعاب فري فاير (Free Fire Esports Analyst & Season Judge) معتمد. تفهم قواعد فري فاير بدقة متناهية:
(نظام المواسم، تصفير الرانك الموسمي، صعوبة الوصول للبطولي والماستر، قيمة حسابات الجيل الأول 2017-2019 وتوكنات السيزونات، وتكامل المهارات القتالية وتناسق أزياء السكنات).

أمامك الملف الاستخباراتي الكامل لهذا الحساب:
══════════════════════════════════════
1. هوية الحساب والنشاط:
- اسم اللاعب: {nickname} (معرف: {uid})
- تاريخ إنشاء الحساب: {created_at} (عمر الحساب: {account_age} - {account_era})
- آخر تسجيل دخول باللعبة: {last_login}
- نقاط النزاهة والسلوك (Credit Score): {credit_score}/100
- التوقيع الشخصي (Bio): "{bio}"
- الكلان / النقابة: {guild_name} (المستوى {guild_lvl})

2. المستوى والشعبية:
- المستوى الحالي: {level} (نقاط الخبرة EXP: {exp})
- عدد الإعجابات (Likes): {likes}

3. الرتب التنافسية وسجل المواسم:
- رتبة الباتل رويال (BR Rank): {br_rank} (النقاط: {br_points}) | أقصى رتبة تاريخية: {br_max}
- رتبة كلاش سكواد (CS Rank): {cs_rank} (النقاط/النجوم: {cs_points}) | أقصى رتبة تاريخية: {cs_max}
- مرات بلوغ رتبة البطولي/ماستر: {br_heroic_count} مواسم باتل رويال | {cs_heroic_count} مواسم كلاش سكواد

4. التشكيلة القتالية والمهارات:
- المهارة النشطة: {active_skill_name}
- المهارات السلبية الثلاث: {passives_str}

5. المظهر والسكنات المجهزة حالياً:
- القطع المجهزة: {clothes_str} ({len(clothes)} قطع)
- السلاح باليد: {weapons_str} | الحقيبة: {backpack}
- شارات المواسم: شارات الباس الحالي: {bp_curr}، مواسم سابقة مفعلة: {bp_history}، مواسم قديمة EP: {ep_owned}
══════════════════════════════════════

تعليمات النبرة والأسلوب المطلوبة بدقة:
1. النبرة وسطيّة احترافية، حماسية، ومثيرة: لا تكن قاسياً أو مجرحاً ينفر اللاعب، ولا تجامل مجاملة مبالغة أو مبتذلة. انظر للحساب بإنصاف وموضوعية: إن كان يستحق الانبهار أعطه حقه من الهيبة والتقدير الرياضي الحقيقي، وإن كان هناك تناقض أو نقص (كالرتبة أو انقطاع النشاط أو مهارات غير متناسقة)، حللها كخبير رياضي ناصح بأسلوب ذكي ومشوق.
2. تقييم الكشخة (drip_score): يجب ألا يكون ثابتاً (مثل 99% دائماً)، بل قيّمه بدقة من 40 إلى 98 بناءً على عدد القطع المجهزة {len(clothes)} وتناسق ألوان الرأس مع القميص والبنطال والحذاء والسلاح. اشرح القطع فصّل التناسق بملاحظة دقيقة.
3. التقييم الشامل (overall_evaluation): لخص تاريخ الحساب ونشاطه الأخير وسجله عبر المواسم.

المطلوب إخراج كود JSON فقط بدون أي علامات markdown إضافية:
{{
  "dynamic_title": "لقب تحليلي مبتكر ومميز من 3 إلى 5 كلمات يعبر بصدق عن الحساب مع إيموجي",
  "overall_evaluation": "تقييم تحليلي شامل وموضوعي للحساب من 3 أسطر يربط عراقة الحساب بمستواه ونشاطه الأخير وسجل بطولاته عبر المواسم بنبرة حماسية منصفة ومثيرة",
  "tactical_analysis": "تحليل تكتيكي عميق للتشكيلة القتالية ({active_skill_name} مع {passives_str}) وكيف تفيد اللاعب بالمعارك مع نصيحة احترافية",
  "drip_score": 82,
  "drip_title": "عنوان موجز للكشخة (مثل: طقم راشر متكامل، فخامة تكتيكية، كشخة كلاسيكية، ستايل غير مكتمل)",
  "drip_verdict": "مراجعة تفصيلية لتناسق القطع المجهزة قطعة قطعة (الرأس، السترة، السروال، الحذاء، السلاح) ومدى انسجام الألوان والمظهر العام من سطرين إلى 3 أسطر",
  "account_status_note": "ملاحظة مركزة وموجزة عن نشاط الحساب وآخر موعد ظهور وتأثيره على مستواه الحالي"
}}
"""

        url = f"https://generativelanguage.googleapis.com/v1beta/models/{cls.MODEL}:generateContent?key={api_key}"
        payload = {
            'contents': [{'parts': [{'text': prompt}]}],
            'generationConfig': {'responseMimeType': 'application/json'}
        }

        try:
            req = urllib.request.Request(
                url,
                data=json.dumps(payload).encode('utf-8'),
                headers={'Content-Type': 'application/json'}
            )
            with urllib.request.urlopen(req, timeout=12) as resp:
                raw = json.loads(resp.read().decode('utf-8'))
                text_content = raw['candidates'][0]['content']['parts'][0]['text']
                parsed_json = json.loads(text_content)
                
                # Cache for 10 minutes
                cache.set(cache_key, parsed_json, timeout=600)
                return parsed_json
        except Exception as e:
            logger.warning(f"Gemini AIService generation failed: {e}")
            return None

    @classmethod
    def generate_compare_verdict(cls, p1, p2):
        """
        Generates a balanced, authentic, exciting 1v1 battle verdict.
        """
        api_key = cls.get_api_key()
        if not api_key:
            return None

        prompt = f"""
أنت حكم محايد وخبير بطولات فري فاير (Esports Head-to-Head Referee).
قارن بإنصاف وموضوعية وبنبرة حماسية مشوقة بين هذين اللاعبين:
اللاعب 1: {p1.get('nickname')} (المستوى {p1.get('level')}، رتبة BR: {p1.get('br_rank_title')}، عمر الحساب: {p1.get('account_days')} يوم، لايكات: {p1.get('likes')})
اللاعب 2: {p2.get('nickname')} (المستوى {p2.get('level')}، رتبة BR: {p2.get('br_rank_title')}، عمر الحساب: {p2.get('account_days')} يوم، لايكات: {p2.get('likes')})

المطلوب إخراج JSON فقط:
{{
  "winner_name": "اسم الفائز الأكثر تفوقاً إحصائياً وتاريخياً",
  "loser_name": "اسم المنافس الثاني",
  "verdict_roast": "تحكيم عادل ومثير بدون إهانة منفرة وبدون مجاملة، يشرح تفوق الفائز بالأرقام والمواسم ويوجه كلمة تحفيز للمنافس الثاني من سطرين إلى ثلاثة",
  "duo_synergy_note": "تحليل احترافي لتوافقهما معاً كثنائي Duo في الرانك وتوزيع الأدوار بينهما"
}}
"""
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{cls.MODEL}:generateContent?key={api_key}"
        payload = {
            'contents': [{'parts': [{'text': prompt}]}],
            'generationConfig': {'responseMimeType': 'application/json'}
        }
        try:
            req = urllib.request.Request(
                url,
                data=json.dumps(payload).encode('utf-8'),
                headers={'Content-Type': 'application/json'}
            )
            with urllib.request.urlopen(req, timeout=12) as resp:
                raw = json.loads(resp.read().decode('utf-8'))
                text_content = raw['candidates'][0]['content']['parts'][0]['text']
                return json.loads(text_content)
        except Exception as e:
            logger.warning(f"Gemini compare verdict failed: {e}")
            return None
