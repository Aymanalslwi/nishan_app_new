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
            'key': '2048_rush',
            'title_ar': 'تحدي 2048',
            'title_en': '2048 Rush',
            'desc_ar': 'ادمج الأرقام المتشابهة بذكاء وافتح صندوق نقاطك',
            'desc_en': 'Merge matching tiles fast and unlock your mystery box',
            'asset': 'assets/games/game_2048.html',
            'min_seconds': 15,
            'min_score': 24,
            'accent': '#F59E0B',
        },
        'brick_breaker': {
            'key': 'brick_breaker',
            'title_ar': 'كاسر الطوب',
            'title_en': 'Brick Breaker',
            'desc_ar': 'حطّم الكتل بالكرة ولا تدعها تسقط لإكمال المرحلة',
            'desc_en': 'Smash blocks with precision physics to complete the stage',
            'asset': 'assets/games/game_brick_breaker.html',
            'min_seconds': 15,
            'min_score': 20,
            'accent': '#3B82F6',
        },
        'turbo_dodge': {
            'key': 'turbo_dodge',
            'title_ar': 'سباق التفادي',
            'title_en': 'Turbo Dodge',
            'desc_ar': 'تجاوز العقبات السريعة واجمع الشارات حتى خط النهاية',
            'desc_en': 'Weave through fast traffic obstacles and beat the timer',
            'asset': 'assets/games/game_turbo_dodge.html',
            'min_seconds': 15,
            'min_score': 10,
            'accent': '#10B981',
        },
        'memory_flip': {
            'key': 'memory_flip',
            'title_ar': 'تطابق الذاكرة',
            'title_en': 'Memory Flip',
            'desc_ar': 'طابق البطاقات المتشابهة بأسرع وقت قبل نفاد المهلة',
            'desc_en': 'Match every pair before the countdown runs out',
            'asset': 'assets/games/game_memory_flip.html',
            'min_seconds': 12,
            'min_score': 1,
            'accent': '#8B5CF6',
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
