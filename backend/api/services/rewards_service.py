from datetime import date, timedelta
import logging
import secrets
import uuid

from django.conf import settings
from django.core.cache import cache
from django.db import transaction as db_transaction
from django.utils import timezone

from ..models import AdView, GameRewardSession, PointLedger, Setting, User

logger = logging.getLogger(__name__)


class RewardsService:
    DEFAULT_POINTS_PER_USD = 2000
    MAX_DAILY_REWARDED_CLAIMS = 18
    REWARDED_CLAIM_COOLDOWN_SECONDS = 12
    SESSION_TTL_MINUTES = 30
    MAX_ACTIVE_SESSIONS_PER_USER = 3
    MAX_DAILY_IP_CLAIMS = 45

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
        '2048_rush': {
            'key': '2048_rush', 'category': 'puzzle',
            'title_ar': 'تحدي 2048', 'title_en': '2048 Rush',
            'desc_ar': 'ادمج الأرقام المتشابهة بذكاء', 'desc_en': 'Merge matching number tiles',
            'goal_ar': 'صل للبلاطة 64 أو 120 نقطة', 'goal_en': 'Hit tile 64 or 120 pts',
            'asset': 'assets/games/game_2048.html', 'min_seconds': 15, 'min_score': 24, 'accent': '#F59E0B',
        },
        'brick_breaker': {
            'key': 'brick_breaker', 'category': 'arcade',
            'title_ar': 'كاسر الطوب', 'title_en': 'Brick Breaker',
            'desc_ar': 'حطّم الكتل بالكرة المتصاعدة', 'desc_en': 'Smash blocks with precision bounce',
            'goal_ar': 'حطّم 15 طوبة (150 نقطة)', 'goal_en': 'Break 15 bricks',
            'asset': 'assets/games/game_brick_breaker.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#3B82F6',
        },
        'turbo_dodge': {
            'key': 'turbo_dodge', 'category': 'arcade',
            'title_ar': 'سباق التفادي', 'title_en': 'Turbo Dodge',
            'desc_ar': 'تجاوز الحواجز واجمع النجوم', 'desc_en': 'Weave past barriers and grab stars',
            'goal_ar': 'اجمع 100 نقطة في الطريق', 'goal_en': 'Score 100 pts on track',
            'asset': 'assets/games/game_turbo_dodge.html', 'min_seconds': 15, 'min_score': 10, 'accent': '#10B981',
        },
        'memory_flip': {
            'key': 'memory_flip', 'category': 'puzzle',
            'title_ar': 'تطابق الذاكرة', 'title_en': 'Memory Flip',
            'desc_ar': 'طابق الـ 8 أزواج قبل نفاد الوقت', 'desc_en': 'Match all 8 pairs before timeout',
            'goal_ar': 'طابق الـ 8 أزواج كلها', 'goal_en': 'Match all 8 pairs',
            'asset': 'assets/games/game_memory_flip.html', 'min_seconds': 12, 'min_score': 1, 'accent': '#8B5CF6',
        },
        'neon_snake': {
            'key': 'neon_snake', 'category': 'classic',
            'title_ar': 'ثعبان النيون', 'title_en': 'Neon Snake',
            'desc_ar': 'اجمع الكرات المضيئة وطوّل الثعبان', 'desc_en': 'Eat glowing orbs and grow your snake',
            'goal_ar': 'التهم 8 كرات (80 نقطة)', 'goal_en': 'Eat 8 orbs (80 pts)',
            'asset': 'assets/games/game_neon_snake.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#22C55E',
        },
        'flappy_hop': {
            'key': 'flappy_hop', 'category': 'reflex',
            'title_ar': 'القفز الطائر', 'title_en': 'Flappy Hop',
            'desc_ar': 'اعبر بين الأعمدة بضغطات موزونة', 'desc_en': 'Tap cleanly to glide through pillars',
            'goal_ar': 'اعبر 8 أعمدة بنجاح', 'goal_en': 'Pass 8 gates cleanly',
            'asset': 'assets/games/game_flappy_hop.html', 'min_seconds': 15, 'min_score': 5, 'accent': '#0EA5E9',
        },
        'block_tetris': {
            'key': 'block_tetris', 'category': 'puzzle',
            'title_ar': 'مكعبات نيشان', 'title_en': 'Block Drop',
            'desc_ar': 'رتّب القطع وأكمل صفوفاً كاملة', 'desc_en': 'Rotate falling blocks and clear lines',
            'goal_ar': 'اجمع 80 نقطة أو أكمل الصفوف', 'goal_en': 'Score 80 pts or clear lines',
            'asset': 'assets/games/game_block_tetris.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#6366F1',
        },
        'whack_spark': {
            'key': 'whack_spark', 'category': 'reflex',
            'title_ar': 'صائد الشرار', 'title_en': 'Whack Spark',
            'desc_ar': 'التقط البرق الذهبي وتجنب القنابل', 'desc_en': 'Tap golden bolts, avoid red bombs',
            'goal_ar': 'اجمع 100 نقطة من الشرارات', 'goal_en': 'Collect 100 pts',
            'asset': 'assets/games/game_whack_spark.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#EAB308',
        },
        'color_switch_tap': {
            'key': 'color_switch_tap', 'category': 'reflex',
            'title_ar': 'تطابق الألوان', 'title_en': 'Color Catch',
            'desc_ar': 'بدّل لون القاعدة لالتقاط الكرات', 'desc_en': 'Match base color to falling orbs',
            'goal_ar': 'التقط 10 كرات مطابقة', 'goal_en': 'Catch 10 matching orbs',
            'asset': 'assets/games/game_color_catch.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#EC4899',
        },
        'bubble_pop': {
            'key': 'bubble_pop', 'category': 'puzzle',
            'title_ar': 'فقاعات الألوان', 'title_en': 'Bubble Pop',
            'desc_ar': 'فجّر مجموعات الفقاعات المتجاورة', 'desc_en': 'Pop connected color groups fast',
            'goal_ar': 'فجّر الفقاعات حتى 100 نقطة', 'goal_en': 'Reach 100 pts popping',
            'asset': 'assets/games/game_bubble_pop.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#06B6D4',
        },
        'math_blitz': {
            'key': 'math_blitz', 'category': 'puzzle',
            'title_ar': 'سباق الحساب', 'title_en': 'Math Blitz',
            'desc_ar': 'أجب عن المسائل الحسابية بسرعة', 'desc_en': 'Solve rapid math rounds vs the clock',
            'goal_ar': 'حل 8 مسائل حسابية صحيحة', 'goal_en': 'Solve 8 equations',
            'asset': 'assets/games/game_math_blitz.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#14B8A6',
        },
        'stack_tower': {
            'key': 'stack_tower', 'category': 'reflex',
            'title_ar': 'برج التوازن', 'title_en': 'Stack Tower',
            'desc_ar': 'أسقط الكتل فوق بعضها بدقة عالية', 'desc_en': 'Drop moving blocks cleanly on top',
            'goal_ar': 'ابنِ البرج حتى 8 طوابق', 'goal_en': 'Stack up to 8 floors',
            'asset': 'assets/games/game_stack_tower.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#F97316',
        },
        'space_blaster': {
            'key': 'space_blaster', 'category': 'arcade',
            'title_ar': 'مدافع الفضاء', 'title_en': 'Space Blaster',
            'desc_ar': 'حرّك المركبة ودمّر أسراب النيازك', 'desc_en': 'Pilot your craft and blast meteor waves',
            'goal_ar': 'دمّر 10 نيازك في الفضاء', 'goal_en': 'Destroy 10 meteors',
            'asset': 'assets/games/game_space_blaster.html', 'min_seconds': 15, 'min_score': 40, 'accent': '#38BDF8',
        },
        'simon_echo': {
            'key': 'simon_echo', 'category': 'puzzle',
            'title_ar': 'صدى الأضواء', 'title_en': 'Signal Echo',
            'desc_ar': 'احفظ تسلسل الأضواء وأعد النقر عليه', 'desc_en': 'Memorize and repeat light sequences',
            'goal_ar': 'أكمل 4 تسلسلات مضيئة', 'goal_en': 'Complete 4 sequences',
            'asset': 'assets/games/game_simon_echo.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#A855F7',
        },
        'tic_tac_pro': {
            'key': 'tic_tac_pro', 'category': 'classic',
            'title_ar': 'تحدي X-O الذكي', 'title_en': 'Smart X vs O',
            'desc_ar': 'تحدّ الخصم الذكي في جولات سريعة', 'desc_en': 'Play tactical X-O rounds vs AI',
            'goal_ar': 'اهزم AI أو اجمع 30 نقطة', 'goal_en': 'Score 30 pts vs AI',
            'asset': 'assets/games/game_tic_tac_pro.html', 'min_seconds': 12, 'min_score': 10, 'accent': '#F43F5E',
        },
        'penalty_kick': {
            'key': 'penalty_kick', 'category': 'classic',
            'title_ar': 'ركلات الترجيح', 'title_en': 'Penalty Pro',
            'desc_ar': 'سدد الكرات وتجاوز الحارس لـ 5 جولات', 'desc_en': 'Aim shots past the keeper to score',
            'goal_ar': 'سجّل 5 أهداف في المرمى', 'goal_en': 'Score 5 goals',
            'asset': 'assets/games/game_penalty_kick.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#16A34A',
        },
        'air_pong': {
            'key': 'air_pong', 'category': 'classic',
            'title_ar': 'تنس النيون', 'title_en': 'Neon Pong',
            'desc_ar': 'مباراة سرعة ضد خصم الذكاء الاصطناعي', 'desc_en': 'Fast neon table duel against AI',
            'goal_ar': 'اجمع 60 نقطة قبل الخصم', 'goal_en': 'Reach 60 pts before AI',
            'asset': 'assets/games/game_air_pong.html', 'min_seconds': 15, 'min_score': 20, 'accent': '#2563EB',
        },
        'fruit_slice': {
            'key': 'fruit_slice', 'category': 'reflex',
            'title_ar': 'تقطيع الفواكه', 'title_en': 'Fruit Slash',
            'desc_ar': 'اقطع الفواكه المتطايرة واحذر القنابل', 'desc_en': 'Swipe flying fruits, dodge bombs',
            'goal_ar': 'قطّع 10 فواكه دون أخطاء', 'goal_en': 'Slice 10 fruits safely',
            'asset': 'assets/games/game_fruit_slice.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#FB7185',
        },
        'mines_safe': {
            'key': 'mines_safe', 'category': 'puzzle',
            'title_ar': 'كاسح الألغام', 'title_en': 'Safe Mines',
            'desc_ar': 'اكشف المربعات الآمنة بذكاء تكتيكي', 'desc_en': 'Reveal safe tiles using number clues',
            'goal_ar': 'اكشف 14 مربعاً آمناً', 'goal_en': 'Reveal 14 safe tiles',
            'asset': 'assets/games/game_mines_safe.html', 'min_seconds': 15, 'min_score': 25, 'accent': '#64748B',
        },
        'tap_jump_runner': {
            'key': 'tap_jump_runner', 'category': 'arcade',
            'title_ar': 'العدّاء القافز', 'title_en': 'Dash Runner',
            'desc_ar': 'اقفز فوق الأشواك واجمع العملات', 'desc_en': 'Leap over spikes and grab coins',
            'goal_ar': 'اجمع 100 نقطة بالركض', 'goal_en': 'Reach 100 pts dashing',
            'asset': 'assets/games/game_dash_runner.html', 'min_seconds': 15, 'min_score': 30, 'accent': '#D946EF',
        },
    }

    @classmethod
    def get_points_per_usd(cls):
        try:
            setting = Setting.objects.filter(key='POINTS_PER_USD').first()
            if setting and str(setting.value).strip().isdigit():
                val = int(str(setting.value).strip())
                return max(1000, val)
        except Exception:
            pass
        return cls.DEFAULT_POINTS_PER_USD

    @classmethod
    def _is_blocked_country(cls, country):
        if not country:
            return False
        c = country.lower().strip()
        return any(b in c for b in cls.BLOCKED_AD_COUNTRIES)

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
        ).count()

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
        combo_progress = daily_claims % 5
        is_next_combo = remaining > 0 and ((daily_claims + 1) % 5 == 0)
        ads_supported = not cls._is_blocked_country(user.country)

        return {
            'status': 'success',
            'total_points': user.points,
            'points_per_usd': cls.get_points_per_usd(),
            'daily_claims': daily_claims,
            'max_daily_claims': max_claims,
            'remaining_claims': remaining,
            'combo_progress': combo_progress,
            'combo_target': 5,
            'is_next_combo': is_next_combo,
            'ads_supported_country': ads_supported,
            'games': list(cls.GAME_CATALOG.values()),
            # Backward-compatible fields for older UI readers
            'tickets': 0,
            'daily_tickets_earned': daily_claims,
            'max_daily_tickets': max_claims,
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
            'remaining_claims': remaining,
            'max_daily_claims': cls.MAX_DAILY_REWARDED_CLAIMS,
            'combo_progress': daily_claims % 5,
            'is_next_combo': remaining > 0 and ((daily_claims + 1) % 5 == 0),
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

        if cls._is_blocked_country(user.country):
            return {
                'status': 'error',
                'message': 'مكافآت الإعلانات غير متوفرة في منطقتك حالياً — يمكنك اللعب للترفيه وكسب النقاط عبر الشحن.',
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

            if session.status != 'started':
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
            is_combo_box = (new_daily_claims % 5 == 0)
            points_won = cls._calculate_mystery_box_points(locked_user.country, is_combo_box=is_combo_box)

            locked_user.points += points_won
            locked_user.daily_tickets_earned = new_daily_claims
            locked_user.last_ticket_reset = today
            locked_user.save(update_fields=['points', 'daily_tickets_earned', 'last_ticket_reset'])

            session.status = 'claimed'
            session.completed_at = now
            session.score = safe_score
            session.won = True
            session.reward_points = points_won
            session.is_combo_box = is_combo_box
            if client_ip:
                session.ip_address = client_ip
            session.save(update_fields=[
                'status', 'completed_at', 'score', 'won', 'reward_points', 'is_combo_box', 'ip_address'
            ])

            box_tag = ' (صندوق الكومبو الذهبي)' if is_combo_box else ''
            PointLedger.objects.create(
                user=locked_user,
                amount=points_won,
                source='Game',
                description=f"مكافأة لعبة: {game_cfg['title_ar']}{box_tag}"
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
        logger.info(
            f"User {locked_user.username} claimed {points_won} pts from {session.game_key} "
            f"(combo={is_combo_box}, daily={new_daily_claims}/{cls.MAX_DAILY_REWARDED_CLAIMS})"
        )

        return {
            'status': 'success',
            'message': f'مبروك! فتحت الصندوق وحصلت على {points_won} نقطة',
            'points_won': points_won,
            'total_points': locked_user.points,
            'is_combo_box': is_combo_box,
            'daily_claims': new_daily_claims,
            'max_daily_claims': cls.MAX_DAILY_REWARDED_CLAIMS,
            'remaining_claims': remaining,
            'combo_progress': new_daily_claims % 5,
            'is_next_combo': remaining > 0 and ((new_daily_claims + 1) % 5 == 0),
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
        if cls._is_blocked_country(user.country):
            return {
                'status': 'error',
                'message': 'مكافآت الإعلانات غير متوفرة في منطقتك حالياً.'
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
            'message': 'تم إلغاء نظام التذاكر — يمكنك الآن اللعب مباشرة مجاناً في قسم المكافآت.'
        }

    @staticmethod
    def play_game(user, game_name, points=None):
        return {
            'status': 'error',
            'message': 'يرجى تحديث التطبيق لأحدث إصدار للعب بجلسات المكافآت الجديدة.'
        }
