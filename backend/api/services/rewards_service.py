from datetime import date, timedelta
import json
import logging
import secrets
import time
import uuid

from django.conf import settings
from django.core.cache import cache
from django.db import IntegrityError, transaction as db_transaction
from django.utils import timezone

from ..models import AdView, GameRewardSession, PointLedger, Setting, User, WeeklyStageClaim
from .leaderboard_service import LeaderboardService

logger = logging.getLogger(__name__)


class RewardsService:
    DEFAULT_POINTS_PER_USD = 2000
    MAX_DAILY_STAR_ROUNDS = 20
    MAX_DAILY_REWARDED_CLAIMS = 20
    MAX_DAILY_LEADERBOARD_WINS = 20
    REWARDED_CLAIM_COOLDOWN_SECONDS = 45
    REWARDED_BURST_LIMIT = 5
    REWARDED_BURST_REST_SECONDS = 300
    SESSION_TTL_MINUTES = 30
    MAX_ACTIVE_SESSIONS_PER_USER = 3
    MAX_DAILY_IP_CLAIMS = 60
    UNIFIED_BASE_STARS = 12
    UNIFIED_SPEED_CAP = 4
    UNIFIED_SKILL_CAP = 4
    UNIFIED_MAX_STARS = 20
    UNIFIED_LOSS_AD_STARS = 8

    DEFAULT_WEEKLY_STAGES = [
        {'stage': 1, 'target_stars': 300,  'reward_points': 5,  'title_ar': 'البداية المضيئة', 'title_en': 'Bright Start'},
        {'stage': 2, 'target_stars': 700,  'reward_points': 10, 'title_ar': 'تقدّم واثق',     'title_en': 'Steady Climb'},
        {'stage': 3, 'target_stars': 1200, 'reward_points': 15, 'title_ar': 'نجم الصعود',     'title_en': 'Rising Star'},
        {'stage': 4, 'target_stars': 1750, 'reward_points': 20, 'title_ar': 'متحدي النخبة',   'title_en': 'Elite Challenger'},
        {'stage': 5, 'target_stars': 2400, 'reward_points': 25, 'title_ar': 'بطل الميدان',    'title_en': 'Arena Champion'},
        {'stage': 6, 'target_stars': 3100, 'reward_points': 55, 'title_ar': 'سيد المهارة',    'title_en': 'Skill Master'},
        {'stage': 7, 'target_stars': 3900, 'reward_points': 70, 'title_ar': 'القمة الذهبية',  'title_en': 'Golden Summit'},
    ]

    BLOCKED_AD_COUNTRIES = (
        'yemen', 'ye', 'اليمن',
        'sudan', 'sd', 'السودان',
        'somalia', 'so', 'الصومال',
        'syria', 'sy', 'سوريا',
    )

    HIGH_ECPM_COUNTRIES = (
        'saudi', 'sa', 'السعودية',
        'emirates', 'uae', 'ae', 'الإمارات',
        'kuwait', 'kw', 'الكويت',
        'qatar', 'qa', 'قطر',
        'bahrain', 'bh', 'البحرين',
        'oman', 'om', 'عمان',
        'united states', 'usa', 'us',
        'united kingdom', 'uk', 'gb', 'britain',
        'canada', 'ca',
        'germany', 'de',
        'france', 'fr',
        'australia', 'au',
        'switzerland', 'ch',
        'netherlands', 'nl',
    )

    GAME_CATALOG = {
        'chess_blitz': {
            'key': 'chess_blitz', 'category': 'classic',
            'title_ar': 'الشطرنج السريع', 'title_en': 'Blitz Chess',
            'desc_ar': 'مباراة 5 دقائق لكل طرف — كش مات أو انتهاء وقت الخصم', 'desc_en': '5-min clock each — win by checkmate or timeout',
            'goal_ar': 'شطرنج 5 دقائق (5+5)', 'goal_en': '5+5 Min Blitz Chess',
            'asset': 'assets/games/game_chess_blitz.html', 'min_seconds': 15, 'min_score': 5, 'lb_points': 25, 'accent': '#10B981',
        },
        'billiards_pro': {
            'key': 'billiards_pro', 'category': 'classic',
            'title_ar': 'بلياردو نيشان', 'title_en': 'Pro Billiards',
            'desc_ar': 'صوّب بالعصا وأدخل الكرات قبل نفاد الضربات', 'desc_en': 'Cue shot angles & pocket targets',
            'goal_ar': 'أدخل 5–7 كرات بالضربات', 'goal_en': 'Pot 5–7 balls in shots',
            'asset': 'assets/games/game_billiards_pro.html', 'min_seconds': 12, 'min_score': 5, 'lb_points': 16, 'accent': '#059669',
        },
        'carrom_king': {
            'key': 'carrom_king', 'category': 'classic',
            'title_ar': 'كيرم نيشان', 'title_en': 'Royal Carrom',
            'desc_ar': 'اسحب من أي مكان وأدخل الأقراص والملكة الحمراء', 'desc_en': 'Drag anywhere to pocket pucks + Queen',
            'goal_ar': 'اجمع 55–85 نقطة (الملكة 20)', 'goal_en': 'Score 55–85 pts (Queen 20)',
            'asset': 'assets/games/game_carrom_king.html', 'min_seconds': 12, 'min_score': 15, 'lb_points': 16, 'accent': '#EA580C',
        },
        'archery_pro': {
            'key': 'archery_pro', 'category': 'reflex',
            'title_ar': 'رماية السهام', 'title_en': 'Bullseye Archery',
            'desc_ar': 'واجه الرياح الجانبية وصوّب نحو الهدف المتحرك', 'desc_en': 'Compensate crosswind on moving target',
            'goal_ar': 'اجمع 85–125 نقطة بالأسهم', 'goal_en': 'Reach 85–125 pts with arrows',
            'asset': 'assets/games/game_archery_pro.html', 'min_seconds': 12, 'min_score': 35, 'lb_points': 16, 'accent': '#E11D48',
        },
        '2048_rush': {
            'key': '2048_rush', 'category': 'puzzle',
            'title_ar': 'تحدي 2048', 'title_en': '2048 Rush',
            'desc_ar': 'ادمج الأرقام قبل نفاد عدد الحركات المتاح', 'desc_en': 'Merge tiles within move cap',
            'goal_ar': 'صل لبلاطة 128 أو 256', 'goal_en': 'Reach tile 128 or 256',
            'asset': 'assets/games/game_2048.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 16, 'accent': '#F59E0B',
        },
        'brick_breaker': {
            'key': 'brick_breaker', 'category': 'arcade',
            'title_ar': 'كاسر الطوب', 'title_en': 'Brick Breaker',
            'desc_ar': 'حطّم الطوب المدرع بالكرة السريعة', 'desc_en': 'Shatter armored multi-hit bricks',
            'goal_ar': 'حطّم 20–28 طوبة بـ 3 قلوب', 'goal_en': 'Break 20–28 bricks (3 lives)',
            'asset': 'assets/games/game_brick_breaker.html', 'min_seconds': 15, 'min_score': 20, 'lb_points': 16, 'accent': '#3B82F6',
        },
        'turbo_dodge': {
            'key': 'turbo_dodge', 'category': 'arcade',
            'title_ar': 'سباق التفادي', 'title_en': 'Turbo Dodge',
            'desc_ar': 'اصمد في المسارات وتفادَ الحواجز السريعة', 'desc_en': 'Survive track speed & grab stars',
            'goal_ar': 'صمود 26–34ث + 12–18 نجمة', 'goal_en': 'Survive 26–34s + 12–18 stars',
            'asset': 'assets/games/game_turbo_dodge.html', 'min_seconds': 18, 'min_score': 12, 'lb_points': 16, 'accent': '#10B981',
        },
        'memory_flip': {
            'key': 'memory_flip', 'category': 'puzzle',
            'title_ar': 'تطابق الذاكرة', 'title_en': 'Memory Flip',
            'desc_ar': 'احفظ النظرة الأولى وطابق جميع البطاقات بالمهلة', 'desc_en': 'Memorize peek & match all pairs',
            'goal_ar': 'طابق 8 أزواج (20–24 حركة)', 'goal_en': 'Match 8 pairs (20–24 tries)',
            'asset': 'assets/games/game_memory_flip.html', 'min_seconds': 12, 'min_score': 1, 'lb_points': 16, 'accent': '#8B5CF6',
        },
        'neon_snake': {
            'key': 'neon_snake', 'category': 'classic',
            'title_ar': 'ثعبان النيون', 'title_en': 'Neon Snake',
            'desc_ar': 'التهم الكرات مع تجنب الحواجز والجدران', 'desc_en': 'Eat orbs & dodge arena barriers',
            'goal_ar': 'التهم 12–18 كرة مضيئة', 'goal_en': 'Eat 12–18 glowing orbs',
            'asset': 'assets/games/game_neon_snake.html', 'min_seconds': 12, 'min_score': 30, 'lb_points': 16, 'accent': '#22C55E',
        },
        'flappy_hop': {
            'key': 'flappy_hop', 'category': 'reflex',
            'title_ar': 'القفز الطائر', 'title_en': 'Flappy Hop',
            'desc_ar': 'اعبر الأعمدة المتسارعة بتحكم دقيق', 'desc_en': 'Thread accelerating pillars cleanly',
            'goal_ar': 'اعبر 14 / 18 / 22 عموداً', 'goal_en': 'Pass 14 / 18 / 22 gates',
            'asset': 'assets/games/game_flappy_hop.html', 'min_seconds': 10, 'min_score': 10, 'lb_points': 16, 'accent': '#0EA5E9',
        },
        'block_tetris': {
            'key': 'block_tetris', 'category': 'puzzle',
            'title_ar': 'مكعبات نيشان', 'title_en': 'Block Drop',
            'desc_ar': 'أكمل الصفوف الأفقية بالكامل للفوز', 'desc_en': 'Clear full horizontal rows to win',
            'goal_ar': 'أكمل 4 / 5 / 6 صفوف', 'goal_en': 'Clear 4 / 5 / 6 rows',
            'asset': 'assets/games/game_block_tetris.html', 'min_seconds': 15, 'min_score': 4, 'lb_points': 16, 'accent': '#6366F1',
        },
        'whack_spark': {
            'key': 'whack_spark', 'category': 'reflex',
            'title_ar': 'صائد الشرار', 'title_en': 'Whack Spark',
            'desc_ar': 'اجمع الشرارات بسرعة وتجنب القنابل', 'desc_en': 'Hit fast sparks & dodge bombs',
            'goal_ar': 'اجمع 280–400 نقطة بالوقت', 'goal_en': 'Score 280–400 pts on timer',
            'asset': 'assets/games/game_whack_spark.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 16, 'accent': '#EAB308',
        },
        'color_switch_tap': {
            'key': 'color_switch_tap', 'category': 'reflex',
            'title_ar': 'تطابق الألوان', 'title_en': 'Color Catch',
            'desc_ar': 'طابق الألوان المتساقطة بسرعة بديهة', 'desc_en': 'Match rapid falling orb colors',
            'goal_ar': 'التقط 28–40 كرة مطابقة', 'goal_en': 'Catch 28–40 matching orbs',
            'asset': 'assets/games/game_color_catch.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 16, 'accent': '#EC4899',
        },
        'bubble_pop': {
            'key': 'bubble_pop', 'category': 'puzzle',
            'title_ar': 'فقاعات الألوان', 'title_en': 'Bubble Pop',
            'desc_ar': 'كوّن سلاسل كبيرة ضمن حركات محدودة', 'desc_en': 'Trigger big clusters inside move cap',
            'goal_ar': 'اجمع 240–360 نقطة بالنقرات', 'goal_en': 'Score 240–360 pts in taps',
            'asset': 'assets/games/game_bubble_pop.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 16, 'accent': '#06B6D4',
        },
        'math_blitz': {
            'key': 'math_blitz', 'category': 'puzzle',
            'title_ar': 'سباق الحساب', 'title_en': 'Math Blitz',
            'desc_ar': 'احسب المعادلات بسرعة قبل انتهاء مهلة السؤال', 'desc_en': 'Solve timed equations under pressure',
            'goal_ar': 'حل 11–15 مسألة سريعة', 'goal_en': 'Solve 11–15 fast equations',
            'asset': 'assets/games/game_math_blitz.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 16, 'accent': '#14B8A6',
        },
        'stack_tower': {
            'key': 'stack_tower', 'category': 'reflex',
            'title_ar': 'برج التوازن', 'title_en': 'Stack Tower',
            'desc_ar': 'أسقط الطوابق بدقة للوصول للقمة', 'desc_en': 'Stack floors to reach summit height',
            'goal_ar': 'ابنِ 16 / 20 / 24 طابقاً', 'goal_en': 'Stack 16 / 20 / 24 floors',
            'asset': 'assets/games/game_stack_tower.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 16, 'accent': '#F97316',
        },
        'space_blaster': {
            'key': 'space_blaster', 'category': 'arcade',
            'title_ar': 'مدافع الفضاء', 'title_en': 'Space Blaster',
            'desc_ar': 'دمّر النيازك والطائرات وتفادَ طلقات الليزر', 'desc_en': 'Destroy meteors & dodge drone bolts',
            'goal_ar': 'دمّر 26–38 هدفاً فضائياً', 'goal_en': 'Destroy 26–38 space targets',
            'asset': 'assets/games/game_space_blaster.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 16, 'accent': '#38BDF8',
        },
        'simon_echo': {
            'key': 'simon_echo', 'category': 'puzzle',
            'title_ar': 'صدى الأضواء', 'title_en': 'Signal Echo',
            'desc_ar': 'احفظ التسلسلات المتزايدة وأعدها بلا خطأ', 'desc_en': 'Memorize & repeat longer sequences',
            'goal_ar': 'أكمل 5 / 6 / 7 تسلسلات', 'goal_en': 'Clear 5 / 6 / 7 sequences',
            'asset': 'assets/games/game_simon_echo.html', 'min_seconds': 15, 'min_score': 30, 'lb_points': 16, 'accent': '#A855F7',
        },
        'tic_tac_pro': {
            'key': 'tic_tac_pro', 'category': 'classic',
            'title_ar': 'تحدي X-O الذكي', 'title_en': 'Smart X vs O',
            'desc_ar': 'نظام 3 قطع بلا تعادل — الأقدم تختفي عند الرابعة', 'desc_en': 'Bolt 3-mark rules — zero draws ever',
            'goal_ar': 'فُز 2–3 لوحات (حد 3 قطع)', 'goal_en': 'Win 2–3 Bolt boards (max 3)',
            'asset': 'assets/games/game_tic_tac_pro.html', 'min_seconds': 12, 'min_score': 20, 'lb_points': 16, 'accent': '#F43F5E',
        },
        'penalty_kick': {
            'key': 'penalty_kick', 'category': 'classic',
            'title_ar': 'ركلات الترجيح', 'title_en': 'Penalty Pro',
            'desc_ar': 'ارسم مسار الكرة لتلتف حول الحواجز الثابتة والمتحركة وتخدع الحارس', 'desc_en': 'Draw curved paths around moving walls & beat the keeper',
            'goal_ar': 'سجّل 5–7 أهداف مقوّسة', 'goal_en': 'Score 5–7 curved goals',
            'asset': 'assets/games/game_penalty_kick.html', 'min_seconds': 12, 'min_score': 30, 'lb_points': 16, 'accent': '#16A34A',
        },
        'air_pong': {
            'key': 'air_pong', 'category': 'classic',
            'title_ar': 'تنس النيون', 'title_en': 'Neon Pong',
            'desc_ar': 'هاجم للأمام لضربات ساحقة وتراجع للدفاع في نصف ملعبك', 'desc_en': 'Rush forward to smash & retreat to defend your half',
            'goal_ar': 'سجّل 4 / 5 / 6 أهداف (هجوم ودفاع)', 'goal_en': 'Score 4 / 5 / 6 goals (2D attack)',
            'asset': 'assets/games/game_air_pong.html', 'min_seconds': 15, 'min_score': 20, 'lb_points': 16, 'accent': '#2563EB',
        },
        'fruit_slice': {
            'key': 'fruit_slice', 'category': 'reflex',
            'title_ar': 'تقطيع الفواكه', 'title_en': 'Fruit Slash',
            'desc_ar': 'قطّع الفواكه وتجنب القنابل والسقوط قبل الوقت', 'desc_en': 'Slice fruits; avoid bombs & drops',
            'goal_ar': 'قطّع 28–40 فاكهة بالوقت', 'goal_en': 'Slice 28–40 fruits on timer',
            'asset': 'assets/games/game_fruit_slice.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 16, 'accent': '#FB7185',
        },
        'mines_safe': {
            'key': 'mines_safe', 'category': 'puzzle',
            'title_ar': 'كاسح الألغام', 'title_en': 'Safe Mines',
            'desc_ar': 'اكشف المربعات الآمنة باستنتاج ذكي (7×7)', 'desc_en': 'Deduce safe tiles on 7×7 minefield',
            'goal_ar': 'اكشف 24–34 مربعاً آمناً', 'goal_en': 'Reveal 24–34 safe tiles',
            'asset': 'assets/games/game_mines_safe.html', 'min_seconds': 15, 'min_score': 30, 'lb_points': 16, 'accent': '#64748B',
        },
        'tap_jump_runner': {
            'key': 'tap_jump_runner', 'category': 'arcade',
            'title_ar': 'العدّاء القافز', 'title_en': 'Dash Runner',
            'desc_ar': 'اصمد للوقت المحدد واجمع العملات فوق الأشواك', 'desc_en': 'Survive distance & grab gold coins',
            'goal_ar': 'صمود 26–34ث + 9–13 عملة', 'goal_en': 'Survive 26–34s + 9–13 coins',
            'asset': 'assets/games/game_dash_runner.html', 'min_seconds': 18, 'min_score': 30, 'lb_points': 16, 'accent': '#D946EF',
        },
    }

    @classmethod
    def get_points_per_usd(cls):
        from ..cache_utils import get_config_version
        cache_key = f"rewards_ppu_v{get_config_version()}"
        cached = cache.get(cache_key)
        if cached is not None:
            return cached
        val = cls.DEFAULT_POINTS_PER_USD
        try:
            setting = Setting.objects.filter(key='POINTS_PER_USD').first()
            if setting and str(setting.value).strip().isdigit():
                val = max(1000, int(str(setting.value).strip()))
        except Exception:
            pass
        cache.set(cache_key, val, timeout=60)
        return val

    @classmethod
    def get_unity_config(cls):
        from ..cache_utils import get_config_version
        cache_key = f"rewards_unity_cfg_v{get_config_version()}"
        cached = cache.get(cache_key)
        if cached is not None:
            return cached
        defaults = {
            'UNITY_ANDROID_GAME_ID': '800539745',
            'UNITY_IOS_GAME_ID': '800539746',
            'UNITY_REWARDED_ID': 'BP_Rewarded_Android',
            'UNITY_INTERSTITIAL_ID': 'BP_Interstitial_Android',
            'UNITY_TEST_MODE': 'True',
        }
        vals = dict(defaults)
        try:
            for s in Setting.objects.filter(key__in=list(defaults.keys())):
                v = str(s.value).strip()
                if v:
                    vals[s.key] = v
        except Exception:
            pass
        result = {
            'android_game_id': vals['UNITY_ANDROID_GAME_ID'],
            'ios_game_id': vals['UNITY_IOS_GAME_ID'],
            'rewarded_id': vals['UNITY_REWARDED_ID'],
            'interstitial_id': vals['UNITY_INTERSTITIAL_ID'],
            'test_mode': vals['UNITY_TEST_MODE'].lower() in ('1', 'true', 'yes', 'on'),
        }
        cache.set(cache_key, result, timeout=60)
        return result

    @classmethod
    def _get_cached_csv_setting(cls, key):
        from ..cache_utils import get_config_version
        cache_key = f"rewards_csv_{key}_v{get_config_version()}"
        tokens = cache.get(cache_key)
        if tokens is None:
            tokens = []
            try:
                s = Setting.objects.filter(key=key).first()
                raw = str(s.value).strip() if s and s.value else ''
                if raw:
                    tokens = [x.strip().lower() for x in raw.split(',') if x.strip()]
            except Exception:
                pass
            cache.set(cache_key, tokens, timeout=60)
        return tokens

    @classmethod
    def _is_blocked_country(cls, country):
        if not country:
            return False
        blocked = cls._get_cached_csv_setting('AD_BLOCKED_COUNTRIES')
        if not blocked:
            return False
        c = country.lower().strip()
        return any(b in c for b in blocked)

    @classmethod
    def _is_ad_box_allowed_for_user(cls, user):
        if user is None:
            return False
        if cls._is_blocked_country(getattr(user, 'country', None)):
            return False
        allowed_list = cls._get_cached_csv_setting('AD_BOX_TARGET_USER')
        if not allowed_list:
            return True
        allowed = set(allowed_list)
        candidates = {
            str(getattr(user, 'username', '') or '').strip().lower(),
            str(getattr(user, 'account_id', '') or '').strip().lower(),
            str(getattr(user, 'email', '') or '').strip().lower(),
            str(getattr(user, 'id', '') or '').strip().lower(),
        }
        return bool(candidates & allowed)

    @classmethod
    def _is_high_ecpm_country(cls, country):
        if not country:
            return False
        c = country.lower().strip()
        for kw in cls.HIGH_ECPM_COUNTRIES:
            if len(kw) == 2:
                if c == kw or f'({kw})' in c:
                    return True
            elif kw in c:
                return True
        return False

    @staticmethod
    def extract_client_ip(request):
        if request is None:
            return None
        xff = request.META.get('HTTP_X_FORWARDED_FOR')
        if xff:
            return xff.split(',')[0].strip()[:45]
        ip = request.META.get('REMOTE_ADDR')
        return str(ip).strip()[:45] if ip else None

    @classmethod
    def _today_claimed_count(cls, user_id, today):
        return GameRewardSession.objects.filter(
            user_id=user_id,
            status='claimed',
            completed_at__date=today,
        ).exclude(game_key='daily_20_bonus').count()

    @classmethod
    def _today_bonus_20_claimed(cls, user_id, today):
        return GameRewardSession.objects.filter(
            user_id=user_id,
            game_key='daily_20_bonus',
            status='claimed',
            completed_at__date=today,
        ).exists()

    @classmethod
    def _today_star_rounds_count(cls, user_id, today):
        return GameRewardSession.objects.filter(
            user_id=user_id,
            leaderboard_awarded=True,
            completed_at__date=today,
        ).exclude(game_key='daily_20_bonus').count()

    @classmethod
    def _today_lb_wins_count(cls, user_id, today):
        return cls._today_star_rounds_count(user_id, today)

    @classmethod
    def get_loss_min_stars(cls, game_cfg=None):
        return cls.UNIFIED_LOSS_AD_STARS

    @classmethod
    def get_weekly_stages(cls):
        from ..cache_utils import get_config_version
        ck = f"weekly_stages_v{get_config_version()}"
        cached = cache.get(ck)
        if cached is not None:
            return cached
        stages = [dict(s) for s in cls.DEFAULT_WEEKLY_STAGES]
        try:
            row = Setting.objects.filter(key='WEEKLY_STAGES_JSON').first()
            if row and row.value:
                parsed = json.loads(row.value)
                if isinstance(parsed, list) and parsed:
                    valid = []
                    for idx, item in enumerate(parsed, start=1):
                        if not isinstance(item, dict):
                            continue
                        t = max(1, int(item.get('target_stars', 0)))
                        r = max(1, int(item.get('reward_points', 0)))
                        valid.append({
                            'stage': int(item.get('stage', idx)),
                            'target_stars': t,
                            'reward_points': r,
                            'title_ar': str(item.get('title_ar') or f'المرحلة {idx}'),
                            'title_en': str(item.get('title_en') or f'Stage {idx}'),
                        })
                    if valid:
                        valid.sort(key=lambda x: x['target_stars'])
                        stages = valid
        except Exception:
            pass
        cache.set(ck, stages, timeout=30)
        return stages

    @classmethod
    def _get_ad_cooldown_seconds(cls, user_id):
        now_ts = time.time()
        rem = 0
        for prefix in ('reward_claim_cd_', 'reward_burst_rest_'):
            until_ts = cache.get(f'{prefix}{user_id}')
            if isinstance(until_ts, (int, float)) and until_ts > now_ts:
                rem = max(rem, int(until_ts - now_ts + 0.999))
        return rem

    @classmethod
    def _record_ad_cooldown(cls, user_id, today):
        now_ts = time.time()
        cache.set(
            f'reward_claim_cd_{user_id}',
            now_ts + cls.REWARDED_CLAIM_COOLDOWN_SECONDS,
            timeout=cls.REWARDED_CLAIM_COOLDOWN_SECONDS,
        )
        burst_key = f'reward_burst_cnt_{user_id}_{today}'
        burst_count = int(cache.get(burst_key, 0) or 0) + 1
        if burst_count >= cls.REWARDED_BURST_LIMIT:
            cache.set(burst_key, 0, timeout=86400)
            cache.set(
                f'reward_burst_rest_{user_id}',
                now_ts + cls.REWARDED_BURST_REST_SECONDS,
                timeout=cls.REWARDED_BURST_REST_SECONDS,
            )
        else:
            cache.set(burst_key, burst_count, timeout=86400)

    @classmethod
    def unlock_crossed_stages_locked(cls, locked_user, week_key, week_stars):
        """Idempotently grants wallet rewards for all weekly stages crossed so far."""
        stages = cls.get_weekly_stages()
        claimed_set = set(
            WeeklyStageClaim.objects.filter(week_key=week_key, user=locked_user)
            .values_list('stage_number', flat=True)
        )
        newly_unlocked = []
        total_added = 0
        for st in stages:
            st_num = int(st['stage'])
            target = int(st['target_stars'])
            reward = int(st['reward_points'])
            if week_stars >= target and st_num not in claimed_set:
                try:
                    with db_transaction.atomic():
                        claim_obj, created = WeeklyStageClaim.objects.get_or_create(
                            week_key=week_key,
                            user=locked_user,
                            stage_number=st_num,
                            defaults={'target_stars': target, 'reward_points': reward},
                        )
                except IntegrityError:
                    created = False
                if created:
                    claimed_set.add(st_num)
                    total_added += reward
                    newly_unlocked.append({
                        'stage': st_num,
                        'target_stars': target,
                        'reward_points': reward,
                        'title_ar': st['title_ar'],
                        'title_en': st['title_en'],
                    })
                    PointLedger.objects.create(
                        user=locked_user,
                        amount=reward,
                        source='Game',
                        description=f"مكافأة المرحلة {st_num} الأسبوعية ({week_key})",
                    )
        if total_added > 0:
            locked_user.points += total_added
            locked_user.save(update_fields=['points'])
        return newly_unlocked, total_added

    @classmethod
    def build_stages_status(cls, user, week_key, week_stars):
        stages = cls.get_weekly_stages()
        claimed_set = set()
        if user is not None:
            claimed_set = set(
                WeeklyStageClaim.objects.filter(week_key=week_key, user=user)
                .values_list('stage_number', flat=True)
            )
        items = []
        next_stage = None
        total_pts = 0
        claimed_pts = 0
        for st in stages:
            st_num = int(st['stage'])
            target = int(st['target_stars'])
            reward = int(st['reward_points'])
            is_unlocked = (st_num in claimed_set) or (week_stars >= target)
            total_pts += reward
            if is_unlocked:
                claimed_pts += reward
            elif next_stage is None:
                next_stage = {
                    'stage': st_num,
                    'target_stars': target,
                    'reward_points': reward,
                    'title_ar': st['title_ar'],
                    'title_en': st['title_en'],
                }
            items.append({
                'stage': st_num,
                'target_stars': target,
                'reward_points': reward,
                'title_ar': st['title_ar'],
                'title_en': st['title_en'],
                'unlocked': is_unlocked,
                'claimed': st_num in claimed_set,
            })
        stars_to_next = max(0, next_stage['target_stars'] - week_stars) if next_stage else 0
        return {
            'stages': items,
            'next_stage': next_stage,
            'stars_to_next': stars_to_next,
            'total_stage_points': total_pts,
            'claimed_stage_points': claimed_pts,
        }

    @classmethod
    def calculate_dynamic_lb_points(cls, game_cfg, elapsed_seconds, safe_score):
        """
        Unified quality-based weekly stage scoring across all 24 games:
        12 base + up to +4 speed + up to +4 skill = 12..20 stars per win.
        Guarantees 140 max weekly no-ad rounds <= 2,800 stars (< Stage 6 at 3,100).
        """
        min_sec = max(8, int(game_cfg.get('min_seconds', 12)))
        min_sc = max(1, int(game_cfg.get('min_score', 10)))

        base_pts = cls.UNIFIED_BASE_STARS
        speed_cap = cls.UNIFIED_SPEED_CAP
        skill_cap = cls.UNIFIED_SKILL_CAP
        max_pts = cls.UNIFIED_MAX_STARS

        # Speed bonus: full bonus near fast finish, tapers down cleanly over +45s
        over_sec = max(0.0, float(elapsed_seconds) - float(min_sec))
        speed_ratio = max(0.0, min(1.0, 1.0 - max(0.0, over_sec - 5.0) / 42.0))
        speed_bonus = int(round(speed_cap * speed_ratio))

        # Skill margin bonus: reward exceeding target score/captures/tiles
        extra_score = max(0, int(safe_score) - min_sc)
        score_span = max(4.0, float(min_sc) * 1.4)
        skill_ratio = max(0.0, min(1.0, float(extra_score) / score_span))
        skill_bonus = int(round(skill_cap * skill_ratio))

        total_pts = max(base_pts, min(max_pts, base_pts + speed_bonus + skill_bonus))
        bonus_sum = speed_bonus + skill_bonus
        if bonus_sum >= 7:
            q_ar, q_en = 'أداء أسطوري فائق ⚡', 'Legendary Run ⚡'
        elif bonus_sum >= 4:
            q_ar, q_en = 'سرعة ومهارة عالية 🔥', 'Pro Speed & Skill 🔥'
        elif bonus_sum >= 2:
            q_ar, q_en = 'فوز متقن ✨', 'Clean Victory ✨'
        else:
            q_ar, q_en = 'إتمام التحدي 🎯', 'Challenge Cleared 🎯'

        return {
            'total': total_pts,
            'min_pts': base_pts,
            'max_pts': max_pts,
            'base': base_pts,
            'speed_bonus': speed_bonus,
            'skill_bonus': skill_bonus,
            'quality_label_ar': q_ar,
            'quality_label_en': q_en,
        }

    @classmethod
    def _enriched_catalog(cls):
        out = []
        for g in cls.GAME_CATALOG.values():
            item = dict(g)
            item['lb_points'] = 16
            item['lb_min'] = cls.UNIFIED_BASE_STARS
            item['lb_max'] = cls.UNIFIED_MAX_STARS
            item['quality_hint_ar'] = '12–20 نجمة حسب سرعة الفوز والمهارة'
            item['quality_hint_en'] = '12–20 stars based on speed & skill'
            out.append(item)
        return out

    @classmethod
    def _award_session_lb_points_locked(
        cls,
        locked_user,
        session,
        game_cfg,
        today,
        elapsed_seconds=None,
        safe_score=None,
        force_stars=None,
        increment_wins=True,
        bypass_star_cap=False,
        mark_free_round=True,
    ):
        """Awards weekly stage/leaderboard stars inside atomic lock."""
        eff_elapsed = elapsed_seconds if elapsed_seconds is not None else game_cfg.get('min_seconds', 15)
        eff_score = safe_score if safe_score is not None else max(session.score, game_cfg.get('min_score', 10))
        calc = None if force_stars is not None else cls.calculate_dynamic_lb_points(game_cfg, eff_elapsed, eff_score)

        if session.leaderboard_awarded and force_stars is None:
            return {'points_added': 0, 'breakdown': calc}
        if not bypass_star_cap and not session.leaderboard_awarded and cls._today_star_rounds_count(locked_user.id, today) >= cls.MAX_DAILY_STAR_ROUNDS:
            return {'points_added': 0, 'cap_reached': True, 'breakdown': calc}

        lb_pts = max(1, int(force_stars)) if force_stars is not None else calc['total']

        lb_res = LeaderboardService.award_points(locked_user, lb_pts, increment_wins=increment_wins)
        lb_res['breakdown'] = calc
        if mark_free_round:
            session.leaderboard_awarded = True
        session.leaderboard_points = (session.leaderboard_points or 0) + lb_pts
        return lb_res

    @classmethod
    def _calculate_mystery_box_points(cls, country, is_combo_box=False):
        """
        Zero-loss probabilistic reward distribution (minimum 1 point, never 0):
        - Tier 1 (high eCPM): normal EV = 2.68 pts, combo EV = 3.70 pts
        - Standard regions: normal EV = 1.14 pts ($0.00057 at 2000/$), combo EV = 2.55 pts
        """
        roll = secrets.randbelow(100) + 1
        high_ecpm = cls._is_high_ecpm_country(country)

        if high_ecpm:
            if is_combo_box:
                if roll <= 45:
                    return 3
                elif roll <= 85:
                    return 4
                return 5
            if roll <= 50:
                return 2
            elif roll <= 85:
                return 3
            elif roll <= 97:
                return 4
            return 5

        if is_combo_box:
            if roll <= 55:
                return 2
            elif roll <= 90:
                return 3
            return 4
        if roll <= 88:
            return 1
        elif roll <= 98:
            return 2
        return 3

    @classmethod
    def get_rewards_hub_status(cls, user):
        today = timezone.localdate()
        daily_claims = cls._today_claimed_count(user.id, today)
        daily_star_rounds = cls._today_star_rounds_count(user.id, today)
        max_claims = cls.MAX_DAILY_REWARDED_CLAIMS
        max_star_rounds = cls.MAX_DAILY_STAR_ROUNDS
        remaining_claims = max(0, max_claims - daily_claims)
        remaining_star_rounds = max(0, max_star_rounds - daily_star_rounds)
        ad_cooldown = cls._get_ad_cooldown_seconds(user.id)
        ads_supported = cls._is_ad_box_allowed_for_user(user)
        lb_info = LeaderboardService.get_leaderboard_payload(user, limit=10)
        stages_info = cls.build_stages_status(user, lb_info['week_key'], lb_info['my_score'])

        return {
            'status': 'success',
            'total_points': user.points,
            'points_per_usd': cls.get_points_per_usd(),
            'daily_star_rounds': daily_star_rounds,
            'max_daily_star_rounds': max_star_rounds,
            'remaining_star_rounds': remaining_star_rounds,
            'daily_claims': daily_claims,
            'max_daily_claims': max_claims,
            'remaining_claims': remaining_claims,
            'ad_cooldown_seconds': ad_cooldown,
            'ads_supported_country': ads_supported,
            'unity_config': cls.get_unity_config(),
            'week_key': lb_info['week_key'],
            'week_seconds_remaining': lb_info['seconds_remaining'],
            'week_prizes': lb_info['prizes'],
            'prizes_enabled': lb_info['prizes_enabled'],
            'my_week_score': lb_info['my_score'],
            'my_week_wins': lb_info['my_wins'],
            'my_week_rank': lb_info['my_rank'],
            'tenth_score': lb_info.get('tenth_score', 0),
            'stars_to_top10': lb_info.get('stars_to_top10', 0),
            'stages': stages_info['stages'],
            'next_stage': stages_info['next_stage'],
            'stars_to_next': stages_info['stars_to_next'],
            'total_stage_points': stages_info['total_stage_points'],
            'claimed_stage_points': stages_info['claimed_stage_points'],
            'games': cls._enriched_catalog(),
        }

    @classmethod
    def get_tickets_status(cls, user):
        return cls.get_rewards_hub_status(user)

    @classmethod
    def start_game_session(cls, user, game_key, client_ip=None):
        game_cfg = cls.GAME_CATALOG.get(game_key)
        if not game_cfg:
            return {'status': 'error', 'message': 'اللعبة المطلوبة غير متاحة حالياً.'}

        now = timezone.now()
        expiry_cutoff = now - timedelta(minutes=cls.SESSION_TTL_MINUTES)

        with db_transaction.atomic():
            # Expire stale sessions and cap concurrent open sessions per user
            GameRewardSession.objects.filter(
                user=user,
                status='started',
                started_at__lt=expiry_cutoff,
            ).update(status='expired')

            open_ids = list(
                GameRewardSession.objects.filter(user=user, status='started')
                .order_by('-started_at')
                .values_list('id', flat=True)
            )
            if len(open_ids) >= cls.MAX_ACTIVE_SESSIONS_PER_USER:
                stale_ids = open_ids[cls.MAX_ACTIVE_SESSIONS_PER_USER - 1 :]
                GameRewardSession.objects.filter(id__in=stale_ids).update(status='expired')

            session = GameRewardSession.objects.create(
                user=user,
                game_key=game_key,
                ip_address=client_ip,
            )

        today = timezone.localdate()
        daily_claims = cls._today_claimed_count(user.id, today)
        daily_star_rounds = cls._today_star_rounds_count(user.id, today)
        remaining_claims = max(0, cls.MAX_DAILY_REWARDED_CLAIMS - daily_claims)
        remaining_star_rounds = max(0, cls.MAX_DAILY_STAR_ROUNDS - daily_star_rounds)

        return {
            'status': 'success',
            'session_token': str(session.session_token),
            'game_key': game_key,
            'min_seconds': game_cfg['min_seconds'],
            'min_score': game_cfg['min_score'],
            'lb_points': game_cfg.get('lb_points', 15),
            'loss_min_stars': cls.get_loss_min_stars(game_cfg),
            'daily_star_rounds': daily_star_rounds,
            'max_daily_star_rounds': cls.MAX_DAILY_STAR_ROUNDS,
            'remaining_star_rounds': remaining_star_rounds,
            'daily_claims': daily_claims,
            'max_daily_claims': cls.MAX_DAILY_REWARDED_CLAIMS,
            'remaining_claims': remaining_claims,
            'ad_cooldown_seconds': cls._get_ad_cooldown_seconds(user.id),
        }

    @classmethod
    def record_game_win(cls, user, session_token, score=0, won=True, draw=False, client_ip=None):
        """
        Records a completed round (win, draw, or loss) inside weekly stage progression & daily tanks.
        """
        try:
            parsed_uuid = uuid.UUID(str(session_token))
        except (TypeError, ValueError):
            return {'status': 'error', 'message': 'رمز جلسة اللعب غير صالح.'}

        try:
            safe_score = max(0, int(score or 0))
        except (TypeError, ValueError):
            safe_score = 0

        now = timezone.now()
        today = timezone.localdate()
        ad_cooldown = cls._get_ad_cooldown_seconds(user.id)
        newly_unlocked = []
        stage_points_added = 0

        with db_transaction.atomic():
            locked_user = User.objects.select_for_update().get(id=user.id)
            try:
                session = GameRewardSession.objects.select_for_update().get(
                    session_token=parsed_uuid,
                    user=locked_user,
                )
            except GameRewardSession.DoesNotExist:
                return {'status': 'error', 'message': 'جلسة اللعب غير موجودة.'}

            if session.status in ('expired', 'rejected'):
                return {'status': 'error', 'message': 'انتهت صلاحية جلسة اللعب.'}

            game_cfg = cls.GAME_CATALOG.get(session.game_key)
            if not game_cfg:
                return {'status': 'error', 'message': 'لعبة غير معروفة.'}

            if (now - session.started_at) > timedelta(minutes=cls.SESSION_TTL_MINUTES):
                session.status = 'expired'
                session.save(update_fields=['status'])
                return {'status': 'error', 'message': 'انتهت مهلة جلسة اللعب، يرجى بدء جولة جديدة.'}

            elapsed_seconds = (now - session.started_at).total_seconds()
            daily_claims = cls._today_claimed_count(locked_user.id, today)
            daily_star_rounds = cls._today_star_rounds_count(locked_user.id, today)
            remaining_claims = max(0, cls.MAX_DAILY_REWARDED_CLAIMS - daily_claims)
            remaining_star_rounds = max(0, cls.MAX_DAILY_STAR_ROUNDS - daily_star_rounds)
            ads_allowed = cls._is_ad_box_allowed_for_user(locked_user)
            loss_min_stars = cls.get_loss_min_stars(game_cfg)

            if draw and not won:
                played_enough = elapsed_seconds >= game_cfg['min_seconds']
                lb_added = 0
                cap_reached = remaining_star_rounds <= 0
                lb_res = {}
                if played_enough and not session.leaderboard_awarded:
                    lb_res = cls._award_session_lb_points_locked(
                        locked_user,
                        session,
                        game_cfg,
                        today,
                        force_stars=1,
                        increment_wins=False,
                    )
                    cap_reached = bool(lb_res.get('cap_reached', False))
                    lb_added = int(lb_res.get('points_added', 0) or 0)
                    if not cap_reached and lb_added > 0:
                        newly_unlocked, stage_points_added = cls.unlock_crossed_stages_locked(
                            locked_user,
                            lb_res['week_key'],
                            lb_res['my_week_score'],
                        )
                session.score = max(session.score, safe_score)
                session.won = False
                if session.status == 'started':
                    session.status = 'won'
                session.completed_at = session.completed_at or now
                if client_ip and not session.ip_address:
                    session.ip_address = client_ip
                session.save(update_fields=[
                    'status', 'completed_at', 'score', 'won',
                    'leaderboard_awarded', 'leaderboard_points', 'ip_address',
                ])

                if 'my_week_score' in lb_res:
                    week_key = lb_res['week_key']
                    my_score = lb_res['my_week_score']
                    my_rank = lb_res['my_week_rank']
                else:
                    lb_info = LeaderboardService.get_leaderboard_payload(locked_user, limit=1)
                    week_key = lb_info['week_key']
                    my_score = lb_info['my_score']
                    my_rank = lb_info['my_rank']

                daily_star_rounds = cls._today_star_rounds_count(locked_user.id, today)
                remaining_star_rounds = max(0, cls.MAX_DAILY_STAR_ROUNDS - daily_star_rounds)
                star_tank_empty = bool(cap_reached or (played_enough and lb_added <= 0))
                stages_info = cls.build_stages_status(locked_user, week_key, my_score)
                return {
                    'status': 'success',
                    'won': False,
                    'draw': True,
                    'lb_points_earned': lb_added,
                    'star_tank_empty': star_tank_empty,
                    'cap_reached': star_tank_empty,
                    'can_double_stars': False,
                    'can_loss_ad': False,
                    'can_claim_box': False,
                    'my_week_score': my_score,
                    'my_week_rank': my_rank,
                    'daily_star_rounds': daily_star_rounds,
                    'max_daily_star_rounds': cls.MAX_DAILY_STAR_ROUNDS,
                    'remaining_star_rounds': remaining_star_rounds,
                    'daily_claims': daily_claims,
                    'max_daily_claims': cls.MAX_DAILY_REWARDED_CLAIMS,
                    'remaining_claims': remaining_claims,
                    'ad_cooldown_seconds': ad_cooldown,
                    'newly_unlocked_stages': newly_unlocked,
                    'stage_points_added': stage_points_added,
                    'total_points': locked_user.points,
                    **stages_info,
                }

            if not won:
                # Anti-suicide protection: require real play duration >= min_seconds before showing loss ad
                played_enough = elapsed_seconds >= game_cfg['min_seconds']
                session.score = max(session.score, safe_score)
                session.completed_at = session.completed_at or now
                if client_ip and not session.ip_address:
                    session.ip_address = client_ip
                session.save(update_fields=['score', 'completed_at', 'ip_address'])

                lb_info = LeaderboardService.get_leaderboard_payload(locked_user, limit=1)
                stages_info = cls.build_stages_status(locked_user, lb_info['week_key'], lb_info['my_score'])
                star_tank_empty = remaining_star_rounds <= 0
                # Decoupled Ad Tank: even after free star rounds finish, unused daily ad slots can claim +8 loss stars
                can_loss_ad = (
                    played_enough
                    and ads_allowed
                    and remaining_claims > 0
                    and ad_cooldown == 0
                    and session.status == 'started'
                    and not session.leaderboard_awarded
                )
                return {
                    'status': 'success',
                    'won': False,
                    'lb_points_earned': 0,
                    'star_tank_empty': star_tank_empty,
                    'cap_reached': star_tank_empty,
                    'can_double_stars': False,
                    'can_ad_only_stars': False,
                    'ad_only_stars': 0,
                    'can_loss_ad': can_loss_ad,
                    'can_claim_box': can_loss_ad,
                    'loss_min_stars': loss_min_stars,
                    'my_week_score': lb_info['my_score'],
                    'my_week_rank': lb_info['my_rank'],
                    'daily_star_rounds': daily_star_rounds,
                    'max_daily_star_rounds': cls.MAX_DAILY_STAR_ROUNDS,
                    'remaining_star_rounds': remaining_star_rounds,
                    'daily_claims': daily_claims,
                    'max_daily_claims': cls.MAX_DAILY_REWARDED_CLAIMS,
                    'remaining_claims': remaining_claims,
                    'ad_cooldown_seconds': ad_cooldown,
                    'newly_unlocked_stages': [],
                    'stage_points_added': 0,
                    'total_points': locked_user.points,
                    **stages_info,
                }

            if session.leaderboard_awarded or session.status in ('won', 'claimed'):
                lb_info = LeaderboardService.get_leaderboard_payload(locked_user, limit=1)
                stages_info = cls.build_stages_status(locked_user, lb_info['week_key'], lb_info['my_score'])
                stored_stars = int(session.leaderboard_points or 0)
                can_double = (
                    session.leaderboard_awarded
                    and session.status == 'won'
                    and ads_allowed
                    and remaining_claims > 0
                    and ad_cooldown == 0
                    and stored_stars > 0
                )
                can_ad_only = (
                    not session.leaderboard_awarded
                    and session.won
                    and session.status == 'won'
                    and ads_allowed
                    and remaining_claims > 0
                    and ad_cooldown == 0
                    and stored_stars > 0
                )
                return {
                    'status': 'success',
                    'won': True,
                    'lb_points_earned': 0,
                    'already_recorded': True,
                    'star_tank_empty': remaining_star_rounds <= 0,
                    'can_double_stars': can_double,
                    'can_ad_only_stars': can_ad_only,
                    'ad_only_stars': stored_stars if can_ad_only else 0,
                    'can_loss_ad': False,
                    'can_claim_box': can_double or can_ad_only,
                    'double_bonus_stars': stored_stars if (can_double or can_ad_only) else 0,
                    'my_week_score': lb_info['my_score'],
                    'my_week_rank': lb_info['my_rank'],
                    'daily_star_rounds': daily_star_rounds,
                    'max_daily_star_rounds': cls.MAX_DAILY_STAR_ROUNDS,
                    'remaining_star_rounds': remaining_star_rounds,
                    'daily_claims': daily_claims,
                    'max_daily_claims': cls.MAX_DAILY_REWARDED_CLAIMS,
                    'remaining_claims': remaining_claims,
                    'ad_cooldown_seconds': ad_cooldown,
                    'newly_unlocked_stages': [],
                    'stage_points_added': 0,
                    'total_points': locked_user.points,
                    **stages_info,
                }

            if elapsed_seconds < game_cfg['min_seconds']:
                return {
                    'status': 'error',
                    'message': f"المدة قصيرة جداً لتوثيق الفوز ({game_cfg['min_seconds']}ث على الأقل).",
                }

            if safe_score < game_cfg['min_score']:
                return {
                    'status': 'error',
                    'message': 'أكمل التحدي وحقق الحد الأدنى من التقدم لتسجيل الفوز.',
                }

            lb_res = cls._award_session_lb_points_locked(
                locked_user,
                session,
                game_cfg,
                today,
                elapsed_seconds=elapsed_seconds,
                safe_score=safe_score,
            )
            cap_reached = bool(lb_res.get('cap_reached', False))
            pending_ad_stars = 0
            if cap_reached:
                # Free star tank empty (Round 21+): store quality stars for optional ad-only claim (does NOT mark leaderboard_awarded)
                calc_total = int((lb_res.get('breakdown') or {}).get('total') or cls.UNIFIED_BASE_STARS)
                pending_ad_stars = max(cls.UNIFIED_BASE_STARS, min(cls.UNIFIED_MAX_STARS, calc_total))
                session.leaderboard_points = pending_ad_stars

            session.score = max(session.score, safe_score)
            session.won = True
            if session.status == 'started':
                session.status = 'won'
            if not session.completed_at:
                session.completed_at = now
            if client_ip and not session.ip_address:
                session.ip_address = client_ip
            session.save(update_fields=[
                'status', 'completed_at', 'score', 'won',
                'leaderboard_awarded', 'leaderboard_points', 'ip_address',
            ])

            if not cap_reached and lb_res.get('points_added', 0) > 0:
                newly_unlocked, stage_points_added = cls.unlock_crossed_stages_locked(
                    locked_user,
                    lb_res['week_key'],
                    lb_res['my_week_score'],
                )

        if 'my_week_score' not in lb_res:
            payload = LeaderboardService.get_leaderboard_payload(locked_user, limit=1)
            week_key = payload['week_key']
            my_score = payload['my_score']
            my_rank = payload['my_rank']
        else:
            week_key = lb_res['week_key']
            my_score = lb_res['my_week_score']
            my_rank = lb_res['my_week_rank']

        daily_star_rounds = cls._today_star_rounds_count(locked_user.id, today)
        remaining_star_rounds = max(0, cls.MAX_DAILY_STAR_ROUNDS - daily_star_rounds)
        daily_claims = cls._today_claimed_count(locked_user.id, today)
        remaining_claims = max(0, cls.MAX_DAILY_REWARDED_CLAIMS - daily_claims)
        lb_added = lb_res.get('points_added', 0)
        star_tank_empty = bool(cap_reached or lb_added <= 0)
        can_double = (
            not star_tank_empty
            and session.status == 'won'
            and ads_allowed
            and remaining_claims > 0
            and ad_cooldown == 0
        )
        can_ad_only = (
            star_tank_empty
            and pending_ad_stars > 0
            and session.status == 'won'
            and ads_allowed
            and remaining_claims > 0
            and ad_cooldown == 0
        )
        stages_info = cls.build_stages_status(locked_user, week_key, my_score)

        return {
            'status': 'success',
            'won': True,
            'lb_points_earned': lb_added,
            'lb_breakdown': lb_res.get('breakdown'),
            'star_tank_empty': star_tank_empty,
            'cap_reached': star_tank_empty,
            'my_week_score': my_score,
            'my_week_rank': my_rank,
            'can_double_stars': can_double,
            'can_ad_only_stars': can_ad_only,
            'ad_only_stars': pending_ad_stars if can_ad_only else 0,
            'can_loss_ad': False,
            'can_claim_box': can_double or can_ad_only,
            'double_bonus_stars': lb_added if can_double else (pending_ad_stars if can_ad_only else 0),
            'daily_star_rounds': daily_star_rounds,
            'max_daily_star_rounds': cls.MAX_DAILY_STAR_ROUNDS,
            'remaining_star_rounds': remaining_star_rounds,
            'daily_claims': daily_claims,
            'max_daily_claims': cls.MAX_DAILY_REWARDED_CLAIMS,
            'remaining_claims': remaining_claims,
            'ad_cooldown_seconds': ad_cooldown,
            'newly_unlocked_stages': newly_unlocked,
            'stage_points_added': stage_points_added,
            'total_points': locked_user.points,
            **stages_info,
        }

    @classmethod
    def claim_game_session_reward(cls, user, session_token, score=0, won=True, client_ip=None):
        """
        Consumes an optional Rewarded Ad boost:
        - If won=True: doubles the stars earned from this round (total 2x).
        - If won=False: awards minimum consolation stars for the round (if min_seconds played & star tank > 0).
        Wallet points are granted exclusively by crossing Weekly Stages.
        """
        try:
            parsed_uuid = uuid.UUID(str(session_token))
        except (TypeError, ValueError):
            return {'status': 'error', 'message': 'رمز جلسة اللعب غير صالح.'}

        if not cls._is_ad_box_allowed_for_user(user):
            return {
                'status': 'error',
                'message': 'مكافآت الإعلانات غير متاحة لهذا الحساب حالياً.',
            }

        cd_left = cls._get_ad_cooldown_seconds(user.id)
        if cd_left > 0:
            return {
                'status': 'error',
                'message': f'نظام التهدئة نشط حالياً — يمكنك مشاهدة إعلان جديد بعد {cd_left} ثانية.',
                'ad_cooldown_seconds': cd_left,
            }

        today = timezone.localdate()
        if client_ip:
            ip_key = f'ip_reward_claims_{today}_{client_ip}'
            ip_count = cache.get(ip_key, 0)
            if ip_count >= cls.MAX_DAILY_IP_CLAIMS:
                return {
                    'status': 'error',
                    'message': 'تم الوصول للحد الأقصى للمكافآت من هذه الشبكة اليوم.',
                }

        try:
            safe_score = max(0, int(score or 0))
        except (TypeError, ValueError):
            safe_score = 0

        now = timezone.now()
        newly_unlocked = []
        stage_points_added = 0

        with db_transaction.atomic():
            locked_user = User.objects.select_for_update().get(id=user.id)
            try:
                session = GameRewardSession.objects.select_for_update().get(
                    session_token=parsed_uuid,
                    user=locked_user,
                )
            except GameRewardSession.DoesNotExist:
                return {'status': 'error', 'message': 'جلسة اللعب غير موجودة.'}

            if session.status in ('claimed', 'expired', 'rejected'):
                return {'status': 'error', 'message': 'تم استخدام هذه الجولة مسبقاً أو انتهت صلاحيتها.'}

            if (now - session.started_at) > timedelta(minutes=cls.SESSION_TTL_MINUTES):
                session.status = 'expired'
                session.save(update_fields=['status'])
                return {'status': 'error', 'message': 'انتهت مهلة جلسة اللعب، يرجى بدء جولة جديدة.'}

            game_cfg = cls.GAME_CATALOG.get(session.game_key)
            if not game_cfg:
                session.status = 'rejected'
                session.save(update_fields=['status'])
                return {'status': 'error', 'message': 'لعبة غير معروفة.'}

            elapsed_seconds = (now - session.started_at).total_seconds()
            if elapsed_seconds < game_cfg['min_seconds']:
                return {
                    'status': 'error',
                    'message': f"المدة قصيرة جداً! العب لمدة {game_cfg['min_seconds']} ثانية على الأقل.",
                }

            daily_claims = cls._today_claimed_count(locked_user.id, today)
            if daily_claims >= cls.MAX_DAILY_REWARDED_CLAIMS:
                return {
                    'status': 'error',
                    'message': f'وصلت للحد الأقصى لفرص المضاعفة اليوم ({cls.MAX_DAILY_REWARDED_CLAIMS}). يمكنك مواصلة اللعب للمتعة!',
                }

            was_free_round = bool(session.leaderboard_awarded)
            if won:
                if not session.won:
                    return {
                        'status': 'error',
                        'message': 'مضاعفة النجوم متاحة لجولات الفوز فقط.',
                    }
                if (session.leaderboard_points or 0) <= 0:
                    return {
                        'status': 'error',
                        'message': 'لا توجد نجوم قابلة للاستلام في هذه الجولة.',
                    }
                stars_added = max(1, min(cls.UNIFIED_MAX_STARS, int(session.leaderboard_points)))
                # If session was a free round (1-20), keep leaderboard_awarded=True & sum free+double;
                # if Round 21+ ad-only win, reset pending placeholder before awarding so total_round_stars == stars_added.
                if not was_free_round:
                    session.leaderboard_points = 0
                lb_res = cls._award_session_lb_points_locked(
                    locked_user,
                    session,
                    game_cfg,
                    today,
                    force_stars=stars_added,
                    increment_wins=False,
                    bypass_star_cap=True,
                    mark_free_round=was_free_round,
                )
            else:
                if session.won or session.leaderboard_awarded:
                    return {'status': 'error', 'message': 'تم احتساب نجوم هذه الجولة مسبقاً.'}
                loss_stars = cls.get_loss_min_stars(game_cfg)
                # Consumes ONLY Ad Tank slot (not Free Star Tank) -> max daily cap stays invariant <= 800 stars!
                lb_res = cls._award_session_lb_points_locked(
                    locked_user,
                    session,
                    game_cfg,
                    today,
                    force_stars=loss_stars,
                    increment_wins=False,
                    bypass_star_cap=True,
                    mark_free_round=False,
                )
                stars_added = int(lb_res.get('points_added', 0) or loss_stars)

            new_daily_claims = daily_claims + 1
            locked_user.daily_tickets_earned = new_daily_claims
            locked_user.last_ticket_reset = today
            locked_user.save(update_fields=['daily_tickets_earned', 'last_ticket_reset'])

            session.status = 'claimed'
            session.completed_at = session.completed_at or now
            session.score = max(session.score, safe_score)
            session.reward_points = 0
            session.is_combo_box = False
            if client_ip:
                session.ip_address = client_ip
            session.save(update_fields=[
                'status', 'completed_at', 'score', 'reward_points',
                'is_combo_box', 'leaderboard_awarded', 'leaderboard_points', 'ip_address',
            ])
            AdView.objects.create(user=locked_user, viewed_at=today, ad_type='Rewarded')

            newly_unlocked, stage_points_added = cls.unlock_crossed_stages_locked(
                locked_user,
                lb_res['week_key'],
                lb_res['my_week_score'],
            )

        cls._record_ad_cooldown(locked_user.id, today)
        if client_ip:
            ip_key = f'ip_reward_claims_{today}_{client_ip}'
            try:
                if not cache.add(ip_key, 1, timeout=86400):
                    cache.incr(ip_key)
            except Exception:
                cache.set(ip_key, cache.get(ip_key, 0) + 1, timeout=86400)

        daily_star_rounds = cls._today_star_rounds_count(locked_user.id, today)
        remaining_star_rounds = max(0, cls.MAX_DAILY_STAR_ROUNDS - daily_star_rounds)
        remaining_claims = max(0, cls.MAX_DAILY_REWARDED_CLAIMS - new_daily_claims)
        new_cooldown = cls._get_ad_cooldown_seconds(locked_user.id)
        my_week_score = lb_res['my_week_score']
        my_week_rank = lb_res['my_week_rank']
        stages_info = cls.build_stages_status(locked_user, lb_res['week_key'], my_week_score)

        logger.info(
            f"User {locked_user.username} boosted +{stars_added} stars (won={won}, stage_pts=+{stage_points_added}) "
            f"from {session.game_key} (boosts={new_daily_claims}/{cls.MAX_DAILY_REWARDED_CLAIMS})"
        )

        if won and was_free_round:
            msg = f'مبروك! تضاعفت نجومك (+{stars_added} نجمة إضافية)'
        elif won:
            msg = f'مبروك! ربحت +{stars_added} نجمة من الإعلان!'
        else:
            msg = f'تم تعويضك بـ +{stars_added} نجمة!'
        if stage_points_added > 0:
            msg += f' 🎉 وعبرت مرحلة جديدة (+{stage_points_added} نقطة لمحفظتك)!'

        return {
            'status': 'success',
            'message': msg,
            'stars_won': stars_added,
            'total_round_stars': session.leaderboard_points,
            'points_won': stage_points_added,
            'stage_points_added': stage_points_added,
            'newly_unlocked_stages': newly_unlocked,
            'total_points': locked_user.points,
            'lb_points_earned': stars_added,
            'my_week_score': my_week_score,
            'my_week_rank': my_week_rank,
            'daily_star_rounds': daily_star_rounds,
            'max_daily_star_rounds': cls.MAX_DAILY_STAR_ROUNDS,
            'remaining_star_rounds': remaining_star_rounds,
            'daily_claims': new_daily_claims,
            'max_daily_claims': cls.MAX_DAILY_REWARDED_CLAIMS,
            'remaining_claims': remaining_claims,
            'ad_cooldown_seconds': new_cooldown,
            **stages_info,
        }

    @classmethod
    def claim_daily_20_bonus(cls, user):
        return {
            'status': 'error',
            'message': 'أصبحت مكافآت النقاط تُمنح الآن تلقائياً عند تجاوز كل مرحلة في المسار الأسبوعي.',
        }

    @classmethod
    def record_interstitial_ad(cls, user):
        cd_key = f'interstitial_cd_{user.id}'
        if cache.get(cd_key):
            return {'status': 'ok', 'recorded': False}
        AdView.objects.create(user=user, viewed_at=timezone.localdate(), ad_type='Interstitial')
        cache.set(cd_key, 1, timeout=45)
        return {'status': 'ok', 'recorded': True}

    @classmethod
    def claim_streak(cls, user, is_weekly_box=False):
        """
        Daily Streak directly awards safe ad-backed points (no tickets) after Rewarded Ad.
        """
        if not cls._is_ad_box_allowed_for_user(user):
            return {
                'status': 'error',
                'message': 'مكافآت الإعلانات غير متاحة لهذا الحساب حالياً.'
            }

        today = timezone.localdate()
        high_ecpm = cls._is_high_ecpm_country(user.country)
        if bool(is_weekly_box):
            points_won = 4 if high_ecpm else 2
        else:
            points_won = 2 if high_ecpm else 1

        with db_transaction.atomic():
            locked_user = User.objects.select_for_update().get(id=user.id)
            claimed_today = AdView.objects.filter(
                user=locked_user, viewed_at=today, ad_type='Streak'
            ).exists()
            if claimed_today:
                return {
                    'status': 'error',
                    'message': 'لقد استلمت مكافأة الدخول اليومي اليوم بالفعل!'
                }

            locked_user.points += points_won
            locked_user.save(update_fields=['points'])
            AdView.objects.create(user=locked_user, viewed_at=today, ad_type='Streak')
            PointLedger.objects.create(
                user=locked_user,
                amount=points_won,
                source='DailyReward',
                description='مكافأة الصندوق الأسبوعي اليومي' if is_weekly_box else 'مكافأة الاستريك اليومي',
            )

        return {
            'status': 'success',
            'message': f'مبروك! ربحت {points_won} نقاط من الاستريك اليومي',
            'points_won': points_won,
            'total_points': locked_user.points,
            'tickets_won': 0,
            'total_tickets': 0,
        }

    @classmethod
    def convert_points_to_balance(cls, user, points_to_convert=None):
        rate = cls.get_points_per_usd()
        if points_to_convert is None:
            points_to_convert = rate

        try:
            pts = int(points_to_convert)
        except (TypeError, ValueError):
            return {'status': 'error', 'message': 'Invalid points amount'}

        if pts < rate:
            return {'status': 'error', 'message': f'الحد الأدنى للتحويل هو {rate} نقطة'}

        with db_transaction.atomic():
            locked_user = User.objects.select_for_update().get(id=user.id)
            if locked_user.points < pts:
                return {
                    'status': 'error',
                    'message': f'رصيد النقاط غير كافٍ. تحتاج {pts} ولديك {locked_user.points}'
                }

            locked_user.points -= pts
            balance_to_add = round(pts / float(rate), 4)
            locked_user.balance += balance_to_add
            locked_user.save(update_fields=['points', 'balance'])

            PointLedger.objects.create(
                user=locked_user,
                amount=-pts,
                source='Convert',
                description=f'تحويل {pts} نقطة إلى رصيد ${balance_to_add:.2f}'
            )

        logger.info(f"User {locked_user.username} converted {pts} points to ${balance_to_add}")

        return {
            'status': 'success',
            'message': f'تم تحويل {pts} نقطة إلى ${balance_to_add:.2f}',
            'new_points': locked_user.points,
            'new_balance': locked_user.balance,
            'points_per_usd': rate,
        }

    # Deprecated ticket/direct endpoints locked down cleanly to prevent abuse from legacy clients
    @staticmethod
    def claim_ticket_ad(user):
        return {
            'status': 'error',
            'message': 'تم ترقية نظام المكافآت: العب مجاناً وافتح صندوق نقاطك بعد الفوز. يرجى تحديث التطبيق.'
        }

    @staticmethod
    def claim_bonus_tickets(user, amount=10):
        return {
            'status': 'error',
            'message': 'تم تحديث نظام الألعاب — العب مباشرة وافتح صندوق المكافآت عند إتمام كل تحدٍّ.'
        }

    @staticmethod
    def play_game(user, game_name, points=None):
        return {
            'status': 'error',
            'message': 'يرجى تحديث التطبيق لأحدث إصدار للعب بجلسات المكافآت الجديدة.'
        }
