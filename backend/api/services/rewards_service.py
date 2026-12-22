from datetime import date, timedelta
import logging
import secrets
import uuid

from django.conf import settings
from django.core.cache import cache
from django.db import transaction as db_transaction
from django.utils import timezone

from ..models import AdView, GameRewardSession, PointLedger, Setting, User
from .leaderboard_service import LeaderboardService

logger = logging.getLogger(__name__)


class RewardsService:
    DEFAULT_POINTS_PER_USD = 2000
    MAX_DAILY_REWARDED_CLAIMS = 20
    MAX_DAILY_LEADERBOARD_WINS = 50
    REWARDED_CLAIM_COOLDOWN_SECONDS = 12
    SESSION_TTL_MINUTES = 30
    MAX_ACTIVE_SESSIONS_PER_USER = 3
    MAX_DAILY_IP_CLAIMS = 60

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
            'desc_ar': 'تفوّق بقيمة القطع المأسورة أو كش مات قبل انتهاء الوقت', 'desc_en': 'Out-capture the AI or checkmate before timeout',
            'goal_ar': 'شطرنج خاطف (60-90ث)', 'goal_en': 'Rapid chess (60-90s)',
            'asset': 'assets/games/game_chess_blitz.html', 'min_seconds': 15, 'min_score': 5, 'lb_points': 25, 'accent': '#10B981',
        },
        'billiards_pro': {
            'key': 'billiards_pro', 'category': 'classic',
            'title_ar': 'بلياردو نيشان', 'title_en': 'Pro Billiards',
            'desc_ar': 'صوّب بالعصا وأدخل الكرات قبل نفاد الضربات', 'desc_en': 'Cue shot angles & pocket targets',
            'goal_ar': 'أدخل الكرات ضمن الضربات', 'goal_en': 'Pocket target balls',
            'asset': 'assets/games/game_billiards_pro.html', 'min_seconds': 12, 'min_score': 4, 'lb_points': 20, 'accent': '#059669',
        },
        'carrom_king': {
            'key': 'carrom_king', 'category': 'classic',
            'title_ar': 'كيرم نيشان', 'title_en': 'Royal Carrom',
            'desc_ar': 'حرك المضرب وأدخل الأقراص والملكة الحمراء', 'desc_en': 'Flick striker & pocket pucks + Queen',
            'goal_ar': 'حقق النقاط المستهدفة', 'goal_en': 'Hit carrom target score',
            'asset': 'assets/games/game_carrom_king.html', 'min_seconds': 12, 'min_score': 15, 'lb_points': 20, 'accent': '#EA580C',
        },
        'archery_pro': {
            'key': 'archery_pro', 'category': 'reflex',
            'title_ar': 'رماية السهام', 'title_en': 'Bullseye Archery',
            'desc_ar': 'واجه سرعة الرياح وصوّب نحو مركز الهدف', 'desc_en': 'Compensate wind and nail bullseyes',
            'goal_ar': 'احصد النقاط في السهام', 'goal_en': 'Hit target score in arrows',
            'asset': 'assets/games/game_archery_pro.html', 'min_seconds': 12, 'min_score': 35, 'lb_points': 18, 'accent': '#E11D48',
        },
        '2048_rush': {
            'key': '2048_rush', 'category': 'puzzle',
            'title_ar': 'تحدي 2048', 'title_en': '2048 Rush',
            'desc_ar': 'ادمج الأرقام قبل نفاد عدد الحركات المتاح', 'desc_en': 'Merge tiles within move cap',
            'goal_ar': 'صل لـ 128 أو النقاط المطلوبة', 'goal_en': 'Reach 128 or target score',
            'asset': 'assets/games/game_2048.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 24, 'accent': '#F59E0B',
        },
        'brick_breaker': {
            'key': 'brick_breaker', 'category': 'arcade',
            'title_ar': 'كاسر الطوب', 'title_en': 'Brick Breaker',
            'desc_ar': 'حطّم الطوب المدرع بالكرة السريعة', 'desc_en': 'Shatter armored multi-hit bricks',
            'goal_ar': 'حطّم عدد الطوب المطلوب', 'goal_en': 'Break target bricks',
            'asset': 'assets/games/game_brick_breaker.html', 'min_seconds': 15, 'min_score': 20, 'lb_points': 18, 'accent': '#3B82F6',
        },
        'turbo_dodge': {
            'key': 'turbo_dodge', 'category': 'arcade',
            'title_ar': 'سباق التفادي', 'title_en': 'Turbo Dodge',
            'desc_ar': 'اصمد في المسارات وتفادَ الحواجز السريعة', 'desc_en': 'Survive track speed & grab stars',
            'goal_ar': 'صمود زمني + جمع نجوم', 'goal_en': 'Survive time + grab stars',
            'asset': 'assets/games/game_turbo_dodge.html', 'min_seconds': 18, 'min_score': 12, 'lb_points': 17, 'accent': '#10B981',
        },
        'memory_flip': {
            'key': 'memory_flip', 'category': 'puzzle',
            'title_ar': 'تطابق الذاكرة', 'title_en': 'Memory Flip',
            'desc_ar': 'طابق جميع البطاقات ضمن المهلة والحركات', 'desc_en': 'Match all pairs under time & move cap',
            'goal_ar': 'طابق كل الـ 8 أزواج', 'goal_en': 'Match all 8 pairs',
            'asset': 'assets/games/game_memory_flip.html', 'min_seconds': 12, 'min_score': 1, 'lb_points': 15, 'accent': '#8B5CF6',
        },
        'neon_snake': {
            'key': 'neon_snake', 'category': 'classic',
            'title_ar': 'ثعبان النيون', 'title_en': 'Neon Snake',
            'desc_ar': 'التهم الكرات مع تجنب الحواجز والجدران', 'desc_en': 'Eat orbs & dodge arena barriers',
            'goal_ar': 'اجمع الكرات المطلوبة', 'goal_en': 'Collect required orbs',
            'asset': 'assets/games/game_neon_snake.html', 'min_seconds': 12, 'min_score': 30, 'lb_points': 16, 'accent': '#22C55E',
        },
        'flappy_hop': {
            'key': 'flappy_hop', 'category': 'reflex',
            'title_ar': 'القفز الطائر', 'title_en': 'Flappy Hop',
            'desc_ar': 'اعبر الأعمدة الضيقة بتحكم دقيق', 'desc_en': 'Thread tight pillars cleanly',
            'goal_ar': 'اعبر 4 / 8 / 12 عموداً', 'goal_en': 'Pass 4 / 8 / 12 gates',
            'asset': 'assets/games/game_flappy_hop.html', 'min_seconds': 10, 'min_score': 4, 'lb_points': 16, 'accent': '#0EA5E9',
        },
        'block_tetris': {
            'key': 'block_tetris', 'category': 'puzzle',
            'title_ar': 'مكعبات نيشان', 'title_en': 'Block Drop',
            'desc_ar': 'أكمل الصفوف الأفقية بالكامل للفوز', 'desc_en': 'Clear full horizontal rows to win',
            'goal_ar': 'أكمل 3 / 4 / 5 صفوف', 'goal_en': 'Clear 3 / 4 / 5 rows',
            'asset': 'assets/games/game_block_tetris.html', 'min_seconds': 15, 'min_score': 3, 'lb_points': 22, 'accent': '#6366F1',
        },
        'whack_spark': {
            'key': 'whack_spark', 'category': 'reflex',
            'title_ar': 'صائد الشرار', 'title_en': 'Whack Spark',
            'desc_ar': 'اجمع الشرارات بسرعة قبل نفاد المؤقت', 'desc_en': 'Hit fast targets before round timer',
            'goal_ar': 'حقق الهدف قبل نهاية الوقت', 'goal_en': 'Beat score before timeout',
            'asset': 'assets/games/game_whack_spark.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 12, 'accent': '#EAB308',
        },
        'color_switch_tap': {
            'key': 'color_switch_tap', 'category': 'reflex',
            'title_ar': 'تطابق الألوان', 'title_en': 'Color Catch',
            'desc_ar': 'طابق الألوان المتساقطة بسرعة بديهة', 'desc_en': 'Match rapid falling orb colors',
            'goal_ar': 'التقط العدد المطلوب', 'goal_en': 'Catch target color orbs',
            'asset': 'assets/games/game_color_catch.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 13, 'accent': '#EC4899',
        },
        'bubble_pop': {
            'key': 'bubble_pop', 'category': 'puzzle',
            'title_ar': 'فقاعات الألوان', 'title_en': 'Bubble Pop',
            'desc_ar': 'كوّن سلاسل كبيرة ضمن حركات محدودة', 'desc_en': 'Trigger big clusters inside move cap',
            'goal_ar': 'حقّق الهدف ضمن النقرات', 'goal_en': 'Hit target within taps',
            'asset': 'assets/games/game_bubble_pop.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 16, 'accent': '#06B6D4',
        },
        'math_blitz': {
            'key': 'math_blitz', 'category': 'puzzle',
            'title_ar': 'سباق الحساب', 'title_en': 'Math Blitz',
            'desc_ar': 'احسب المعادلات بسرعة قبل انتهاء مهلة السؤال', 'desc_en': 'Solve timed equations under pressure',
            'goal_ar': 'أجب على المسائل المطلوبة', 'goal_en': 'Solve target equations',
            'asset': 'assets/games/game_math_blitz.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 15, 'accent': '#14B8A6',
        },
        'stack_tower': {
            'key': 'stack_tower', 'category': 'reflex',
            'title_ar': 'برج التوازن', 'title_en': 'Stack Tower',
            'desc_ar': 'أسقط الطوابق بدقة للوصول للقمة', 'desc_en': 'Stack floors to reach summit height',
            'goal_ar': 'صل إلى 8 / 10 / 12 طابقاً', 'goal_en': 'Reach 8 / 10 / 12 floors',
            'asset': 'assets/games/game_stack_tower.html', 'min_seconds': 12, 'min_score': 40, 'lb_points': 14, 'accent': '#F97316',
        },
        'space_blaster': {
            'key': 'space_blaster', 'category': 'arcade',
            'title_ar': 'مدافع الفضاء', 'title_en': 'Space Blaster',
            'desc_ar': 'دمّر النيازك المدرعة واصمد بالميدان', 'desc_en': 'Destroy armored meteor waves',
            'goal_ar': 'دمّر أسراب النيازك', 'goal_en': 'Destroy target meteors',
            'asset': 'assets/games/game_space_blaster.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 18, 'accent': '#38BDF8',
        },
        'simon_echo': {
            'key': 'simon_echo', 'category': 'puzzle',
            'title_ar': 'صدى الأضواء', 'title_en': 'Signal Echo',
            'desc_ar': 'احفظ التسلسلات الطويلة وأعدها بلا خطأ', 'desc_en': 'Memorize & repeat longer sequences',
            'goal_ar': 'أكمل 4 / 5 / 6 تسلسلات', 'goal_en': 'Clear 4 / 5 / 6 patterns',
            'asset': 'assets/games/game_simon_echo.html', 'min_seconds': 15, 'min_score': 30, 'lb_points': 19, 'accent': '#A855F7',
        },
        'tic_tac_pro': {
            'key': 'tic_tac_pro', 'category': 'classic',
            'title_ar': 'تحدي X-O الذكي', 'title_en': 'Smart X vs O',
            'desc_ar': 'انتصر على خصم الذكاء الاصطناعي التكتيكي', 'desc_en': 'Defeat tactical AI across boards',
            'goal_ar': 'حقق الانتصارات المطلوبة', 'goal_en': 'Win required rounds vs AI',
            'asset': 'assets/games/game_tic_tac_pro.html', 'min_seconds': 12, 'min_score': 20, 'lb_points': 12, 'accent': '#F43F5E',
        },
        'penalty_kick': {
            'key': 'penalty_kick', 'category': 'classic',
            'title_ar': 'ركلات الترجيح', 'title_en': 'Penalty Pro',
            'desc_ar': 'سجّل الأهداف المطلوبة ضمن الركلات المحدودة', 'desc_en': 'Score target goals within limited kicks',
            'goal_ar': 'سجّل الأهداف من الركلات', 'goal_en': 'Score goals in limited kicks',
            'asset': 'assets/games/game_penalty_kick.html', 'min_seconds': 12, 'min_score': 30, 'lb_points': 14, 'accent': '#16A34A',
        },
        'air_pong': {
            'key': 'air_pong', 'category': 'classic',
            'title_ar': 'تنس النيون', 'title_en': 'Neon Pong',
            'desc_ar': 'تفوّق على الخصم بتسجيل أهداف حقيقية', 'desc_en': 'Outscore AI in real goal duel',
            'goal_ar': 'سجّل 4 / 5 / 6 أهداف', 'goal_en': 'Score 4 / 5 / 6 goals',
            'asset': 'assets/games/game_air_pong.html', 'min_seconds': 15, 'min_score': 20, 'lb_points': 18, 'accent': '#2563EB',
        },
        'fruit_slice': {
            'key': 'fruit_slice', 'category': 'reflex',
            'title_ar': 'تقطيع الفواكه', 'title_en': 'Fruit Slash',
            'desc_ar': 'قطّع العدد المطلوب قبل انتهاء الوقت', 'desc_en': 'Slice target fruits before time ends',
            'goal_ar': 'قطّع الفواكه المطلوبة', 'goal_en': 'Slice target fruit count',
            'asset': 'assets/games/game_fruit_slice.html', 'min_seconds': 15, 'min_score': 40, 'lb_points': 14, 'accent': '#FB7185',
        },
        'mines_safe': {
            'key': 'mines_safe', 'category': 'puzzle',
            'title_ar': 'كاسح الألغام', 'title_en': 'Safe Mines',
            'desc_ar': 'اكشف المربعات الآمنة وسط حقل الألغام الكثيف', 'desc_en': 'Navigate dense minefield safely',
            'goal_ar': 'اكشف المربعات المطلوبة', 'goal_en': 'Reveal required safe tiles',
            'asset': 'assets/games/game_mines_safe.html', 'min_seconds': 15, 'min_score': 30, 'lb_points': 22, 'accent': '#64748B',
        },
        'tap_jump_runner': {
            'key': 'tap_jump_runner', 'category': 'arcade',
            'title_ar': 'العدّاء القافز', 'title_en': 'Dash Runner',
            'desc_ar': 'اصمد للوقت المحدد واجمع العملات فوق الأشواك', 'desc_en': 'Survive distance & grab gold coins',
            'goal_ar': 'صمود + جمع عملات محددة', 'goal_en': 'Survive + collect target coins',
            'asset': 'assets/games/game_dash_runner.html', 'min_seconds': 18, 'min_score': 30, 'lb_points': 17, 'accent': '#D946EF',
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
    def _today_lb_wins_count(cls, user_id, today):
        return GameRewardSession.objects.filter(
            user_id=user_id,
            leaderboard_awarded=True,
            completed_at__date=today,
        ).count()

    @staticmethod
    def calculate_dynamic_lb_points(game_cfg, elapsed_seconds, safe_score):
        """
        Quality-based weekly leaderboard scoring:
        Rewards base points + speed efficiency (elapsed close to min_seconds)
        + performance margin (score exceeding min_score).
        """
        base_lb = int(game_cfg.get('lb_points', 15))
        min_sec = max(8, int(game_cfg.get('min_seconds', 12)))
        min_sc = max(1, int(game_cfg.get('min_score', 10)))

        base_pts = max(8, round(base_lb * 0.65))
        speed_cap = 7 if base_lb >= 20 else 6
        skill_cap = 8 if base_lb >= 20 else 6
        max_pts = base_pts + speed_cap + skill_cap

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
        if bonus_sum >= 10:
            q_ar, q_en = 'أداء أسطوري فائق ⚡', 'Legendary Run ⚡'
        elif bonus_sum >= 6:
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
            base_lb = int(g.get('lb_points', 15))
            base_pts = max(8, round(base_lb * 0.65))
            max_pts = base_pts + (7 if base_lb >= 20 else 6) + (8 if base_lb >= 20 else 6)
            item = dict(g)
            item['lb_min'] = base_pts
            item['lb_max'] = max_pts
            item['quality_hint_ar'] = 'حسب سرعة الفوز وجودة الأداء'
            item['quality_hint_en'] = 'Based on speed & play quality'
            out.append(item)
        return out

    @classmethod
    def _award_session_lb_points_locked(cls, locked_user, session, game_cfg, today, elapsed_seconds=None, safe_score=None):
        """Awards quality-based leaderboard points once per completed session (inside atomic lock)."""
        if session.leaderboard_awarded:
            return {'points_added': 0, 'breakdown': None}
        if cls._today_lb_wins_count(locked_user.id, today) >= cls.MAX_DAILY_LEADERBOARD_WINS:
            return {'points_added': 0, 'cap_reached': True, 'breakdown': None}

        eff_elapsed = elapsed_seconds if elapsed_seconds is not None else game_cfg.get('min_seconds', 15)
        eff_score = safe_score if safe_score is not None else max(session.score, game_cfg.get('min_score', 10))
        calc = cls.calculate_dynamic_lb_points(game_cfg, eff_elapsed, eff_score)
        lb_pts = calc['total']

        lb_res = LeaderboardService.award_points(locked_user, lb_pts)
        lb_res['breakdown'] = calc
        session.leaderboard_awarded = True
        session.leaderboard_points = lb_pts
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
        max_claims = cls.MAX_DAILY_REWARDED_CLAIMS
        remaining = max(0, max_claims - daily_claims)
        ads_supported = cls._is_ad_box_allowed_for_user(user)
        lb_info = LeaderboardService.get_leaderboard_payload(user, limit=3)

        return {
            'status': 'success',
            'total_points': user.points,
            'points_per_usd': cls.get_points_per_usd(),
            'daily_claims': daily_claims,
            'max_daily_claims': max_claims,
            'remaining_claims': remaining,
            'bonus_20_unlocked': False,
            'bonus_20_claimed': False,
            'ads_supported_country': ads_supported,
            'unity_config': cls.get_unity_config(),
            'week_key': lb_info['week_key'],
            'week_seconds_remaining': lb_info['seconds_remaining'],
            'week_prizes': lb_info['prizes'],
            'my_week_score': lb_info['my_score'],
            'my_week_wins': lb_info['my_wins'],
            'my_week_rank': lb_info['my_rank'],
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
        remaining = max(0, cls.MAX_DAILY_REWARDED_CLAIMS - daily_claims)

        return {
            'status': 'success',
            'session_token': str(session.session_token),
            'game_key': game_key,
            'min_seconds': game_cfg['min_seconds'],
            'min_score': game_cfg['min_score'],
            'lb_points': game_cfg.get('lb_points', 15),
            'remaining_claims': remaining,
            'max_daily_claims': cls.MAX_DAILY_REWARDED_CLAIMS,
            'bonus_20_unlocked': False,
            'bonus_20_claimed': False,
        }

    @classmethod
    def record_game_win(cls, user, session_token, score=0, won=True, client_ip=None):
        """
        Records a completed win immediately at round end and credits Weekly Leaderboard Points
        regardless of whether the player watches the optional Mystery Box ad.
        """
        if not won:
            return {'status': 'error', 'message': 'أكمل هدف الجولة أولاً لتسجيل الفوز.'}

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

            if session.leaderboard_awarded:
                lb_info = LeaderboardService.get_leaderboard_payload(locked_user, limit=1)
                return {
                    'status': 'success',
                    'lb_points_earned': 0,
                    'already_recorded': True,
                    'my_week_score': lb_info['my_score'],
                    'my_week_rank': lb_info['my_rank'],
                    'can_claim_box': session.status != 'claimed' and cls._is_ad_box_allowed_for_user(locked_user) and cls._today_claimed_count(locked_user.id, today) < cls.MAX_DAILY_REWARDED_CLAIMS,
                }

            if (now - session.started_at) > timedelta(minutes=cls.SESSION_TTL_MINUTES):
                session.status = 'expired'
                session.save(update_fields=['status'])
                return {'status': 'error', 'message': 'انتهت مهلة جلسة اللعب، يرجى بدء جولة جديدة.'}

            elapsed_seconds = (now - session.started_at).total_seconds()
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

        lb_added = lb_res.get('points_added', 0)
        if 'my_week_score' not in lb_res:
            payload = LeaderboardService.get_leaderboard_payload(locked_user, limit=1)
            my_score = payload['my_score']
            my_rank = payload['my_rank']
        else:
            my_score = lb_res['my_week_score']
            my_rank = lb_res['my_week_rank']

        daily_claims = cls._today_claimed_count(locked_user.id, today)
        can_claim = (
            session.status != 'claimed'
            and cls._is_ad_box_allowed_for_user(locked_user)
            and daily_claims < cls.MAX_DAILY_REWARDED_CLAIMS
        )

        return {
            'status': 'success',
            'lb_points_earned': lb_added,
            'lb_breakdown': lb_res.get('breakdown'),
            'cap_reached': lb_res.get('cap_reached', False),
            'my_week_score': my_score,
            'my_week_rank': my_rank,
            'can_claim_box': can_claim,
            'daily_claims': daily_claims,
            'max_daily_claims': cls.MAX_DAILY_REWARDED_CLAIMS,
            'remaining_claims': max(0, cls.MAX_DAILY_REWARDED_CLAIMS - daily_claims),
        }

    @classmethod
    def claim_game_session_reward(cls, user, session_token, score=0, won=True, client_ip=None):
        if not won:
            return {
                'status': 'error',
                'message': 'أكمل الجولة أو حقق الفوز أولاً لفتح صندوق النقاط.',
            }

        try:
            parsed_uuid = uuid.UUID(str(session_token))
        except (TypeError, ValueError):
            return {'status': 'error', 'message': 'رمز جلسة اللعب غير صالح.'}

        if not cls._is_ad_box_allowed_for_user(user):
            return {
                'status': 'error',
                'message': 'مكافآت الإعلانات غير متاحة لهذا الحساب حالياً — يمكنك اللعب والمنافسة بالصدارة مجاناً.',
            }

        cooldown_key = f'reward_claim_cd_{user.id}'
        if cache.get(cooldown_key):
            return {
                'status': 'error',
                'message': 'يرجى الانتظار بضع ثوانٍ قبل المطالبة بمكافأة جديدة.',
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

        with db_transaction.atomic():
            locked_user = User.objects.select_for_update().get(id=user.id)
            try:
                session = GameRewardSession.objects.select_for_update().get(
                    session_token=parsed_uuid,
                    user=locked_user,
                )
            except GameRewardSession.DoesNotExist:
                return {'status': 'error', 'message': 'جلسة اللعب غير موجودة.'}

            if session.status not in ('started', 'won'):
                return {'status': 'error', 'message': 'تم استخدام جلسة اللعب هذه مسبقاً أو انتهت صلاحيتها.'}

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
                    'message': f"المدة قصيرة جداً! العب لمدة {game_cfg['min_seconds']} ثانية على الأقل لفتح الصندوق.",
                }

            if safe_score < game_cfg['min_score']:
                return {
                    'status': 'error',
                    'message': 'أكمل التحدي وحقق الحد الأدنى من التقدم في الجولة لفتح الصندوق.',
                }

            daily_claims = cls._today_claimed_count(locked_user.id, today)
            if daily_claims >= cls.MAX_DAILY_REWARDED_CLAIMS:
                return {
                    'status': 'error',
                    'message': f'وصلت للحد الأقصى لمكافآت اليوم ({cls.MAX_DAILY_REWARDED_CLAIMS} صندوقاً). تابع اللعب للترفيه وعد غداً للمزيد!',
                }

            new_daily_claims = daily_claims + 1
            is_combo_box = False
            points_won = cls._calculate_mystery_box_points(locked_user.country, is_combo_box=False)

            locked_user.points += points_won
            locked_user.daily_tickets_earned = new_daily_claims
            locked_user.last_ticket_reset = today
            locked_user.save(update_fields=['points', 'daily_tickets_earned', 'last_ticket_reset'])

            lb_res = cls._award_session_lb_points_locked(
                locked_user,
                session,
                game_cfg,
                today,
                elapsed_seconds=elapsed_seconds,
                safe_score=safe_score,
            )

            session.status = 'claimed'
            session.completed_at = session.completed_at or now
            session.score = max(session.score, safe_score)
            session.won = True
            session.reward_points = points_won
            session.is_combo_box = False
            if client_ip:
                session.ip_address = client_ip
            session.save(update_fields=[
                'status', 'completed_at', 'score', 'won', 'reward_points',
                'is_combo_box', 'leaderboard_awarded', 'leaderboard_points', 'ip_address',
            ])

            PointLedger.objects.create(
                user=locked_user,
                amount=points_won,
                source='Game',
                description=f"مكافأة صندوق لعبة: {game_cfg['title_ar']}",
            )
            AdView.objects.create(user=locked_user, viewed_at=today, ad_type='Rewarded')

        cache.set(cooldown_key, 1, timeout=cls.REWARDED_CLAIM_COOLDOWN_SECONDS)
        if client_ip:
            ip_key = f'ip_reward_claims_{today}_{client_ip}'
            try:
                if not cache.add(ip_key, 1, timeout=86400):
                    cache.incr(ip_key)
            except Exception:
                cache.set(ip_key, cache.get(ip_key, 0) + 1, timeout=86400)

        remaining = max(0, cls.MAX_DAILY_REWARDED_CLAIMS - new_daily_claims)
        lb_added = lb_res.get('points_added', 0)
        if 'my_week_score' not in lb_res:
            lb_payload = LeaderboardService.get_leaderboard_payload(locked_user, limit=1)
            my_week_score = lb_payload['my_score']
            my_week_rank = lb_payload['my_rank']
        else:
            my_week_score = lb_res['my_week_score']
            my_week_rank = lb_res['my_week_rank']

        logger.info(
            f"User {locked_user.username} claimed {points_won} pts (+{lb_added} lb) from {session.game_key} "
            f"(daily={new_daily_claims}/{cls.MAX_DAILY_REWARDED_CLAIMS})"
        )

        return {
            'status': 'success',
            'message': f'مبروك! فتحت الصندوق وحصلت على +{points_won} نقطة',
            'points_won': points_won,
            'total_points': locked_user.points,
            'lb_points_earned': lb_added,
            'my_week_score': my_week_score,
            'my_week_rank': my_week_rank,
            'is_combo_box': False,
            'daily_claims': new_daily_claims,
            'max_daily_claims': cls.MAX_DAILY_REWARDED_CLAIMS,
            'remaining_claims': remaining,
            'bonus_20_unlocked': False,
            'bonus_20_claimed': False,
        }

    @classmethod
    def claim_daily_20_bonus(cls, user):
        """
        Ad-free milestone gift box unlocked after opening 20 boxes in one day.
        Uses GameRewardSession(game_key='daily_20_bonus') to guarantee once-per-day atomic claim without extra migrations.
        """
        today = timezone.localdate()
        high_ecpm = cls._is_high_ecpm_country(user.country)
        roll = secrets.randbelow(100) + 1
        if high_ecpm:
            points_won = 5 if roll <= 50 else (6 if roll <= 85 else 8)
        else:
            points_won = 3 if roll <= 60 else (4 if roll <= 90 else 5)

        with db_transaction.atomic():
            locked_user = User.objects.select_for_update().get(id=user.id)
            daily_claims = cls._today_claimed_count(locked_user.id, today)
            if daily_claims < cls.MAX_DAILY_REWARDED_CLAIMS:
                rem = cls.MAX_DAILY_REWARDED_CLAIMS - daily_claims
                return {
                    'status': 'error',
                    'message': f'يتبقى لك فتح {rem} صندوق لفتح صندوق الهدية المجاني بدون إعلان.',
                }
            if cls._today_bonus_20_claimed(locked_user.id, today):
                return {
                    'status': 'error',
                    'message': 'تم استلام صندوق الهدية اليومي اليوم بالفعل! عد غداً لمجموعة جديدة.',
                }

            now = timezone.now()
            locked_user.points += points_won
            locked_user.save(update_fields=['points'])
            GameRewardSession.objects.create(
                user=locked_user,
                game_key='daily_20_bonus',
                status='claimed',
                score=cls.MAX_DAILY_REWARDED_CLAIMS,
                won=True,
                is_combo_box=True,
                reward_points=points_won,
                completed_at=now,
            )
            PointLedger.objects.create(
                user=locked_user,
                amount=points_won,
                source='Game',
                description='صندوق الهدية المجاني لإكمال 20 صندوقاً يومياً',
            )

        logger.info(f"User {locked_user.username} claimed Ad-Free Daily 20-Box Bonus: +{points_won} pts")
        return {
            'status': 'success',
            'message': f'مبروك! حصلت على +{points_won} نقطة من صندوق الهدية المجاني بدون إعلان!',
            'points_won': points_won,
            'total_points': locked_user.points,
            'bonus_20_unlocked': False,
            'bonus_20_claimed': True,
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
