from ..models import User, AdView, PointLedger
from datetime import date
from django.db import transaction as db_transaction
from django.core.cache import cache
import logging
import secrets

logger = logging.getLogger(__name__)


class RewardsService:
    MAX_DAILY_TICKETS = 20
    MAX_DAILY_BONUS_CLAIMS = 1
    MAX_DAILY_STREAK_CLAIMS = 1
    AD_CLAIM_COOLDOWN_SECONDS = 5

    @staticmethod
    def _check_daily_reset(user):
        """Reset daily tickets if a new day has started."""
        today = date.today()
        if user.last_ticket_reset != today:
            user.daily_tickets_earned = 0
            user.last_ticket_reset = today
            user.save(update_fields=['daily_tickets_earned', 'last_ticket_reset'])

    @staticmethod
    def _calculate_geo_luck_points(country):
        weak_countries = [
            'Egypt', 'Algeria', 'Iraq', 'Syria', 'Yemen', 'Morocco', 'Tunisia', 'Sudan', 'Jordan', 'Lebanon',
            'مصر', 'الجزائر', 'العراق', 'سوريا', 'اليمن', 'المغرب', 'تونس', 'السودان', 'الاردن', 'لبنان'
        ]

        is_weak = False
        if country:
            country_lower = country.lower()
            is_weak = any(wc.lower() in country_lower for wc in weak_countries)

        rand = secrets.randbelow(100) + 1
        if is_weak:
            if rand <= 30:
                return 0
            elif rand <= 80:
                return 1
            elif rand <= 92:
                return 2
            elif rand <= 98:
                return 3
            else:
                return 4
        else:
            if rand <= 15:
                return 0
            elif rand <= 35:
                return 1
            elif rand <= 60:
                return 2
            elif rand <= 85:
                return 3
            elif rand <= 95:
                return 4
            else:
                return 5

    @staticmethod
    def get_tickets_status(user):
        RewardsService._check_daily_reset(user)
        return {
            'status': 'success',
            'tickets': user.tickets,
            'daily_tickets_earned': user.daily_tickets_earned,
            'max_daily_tickets': RewardsService.MAX_DAILY_TICKETS
        }

    @staticmethod
    def claim_ticket_ad(user):
        # Anti-spam cooldown to prevent rapid automated ad farming
        cooldown_key = f"ad_claim_cd_{user.id}"
        if cache.get(cooldown_key):
            return {
                'status': 'error',
                'message': 'يرجى الانتظار بضع ثوانٍ قبل المطالبة بإعلان آخر.'
            }

        today = date.today()
        with db_transaction.atomic():
            locked_user = User.objects.select_for_update().get(id=user.id)
            if locked_user.last_ticket_reset != today:
                locked_user.daily_tickets_earned = 0
                locked_user.last_ticket_reset = today

            if locked_user.daily_tickets_earned >= RewardsService.MAX_DAILY_TICKETS:
                return {
                    'status': 'error',
                    'message': 'لقد استنفدت الحد الأقصى للإعلانات اليوم (20 إعلان). عد غداً!'
                }

            locked_user.tickets += 1
            locked_user.daily_tickets_earned += 1
            locked_user.points += 1
            locked_user.save(update_fields=['tickets', 'daily_tickets_earned', 'points', 'last_ticket_reset'])

            PointLedger.objects.create(
                user=locked_user,
                amount=1,
                source='Ad',
                description='حصلت على نقطة من مشاهدة إعلان'
            )
            AdView.objects.create(user=locked_user, viewed_at=today, ad_type='Rewarded')

        cache.set(cooldown_key, 1, timeout=RewardsService.AD_CLAIM_COOLDOWN_SECONDS)

        logger.info(
            f"User {locked_user.username} claimed ticket & point. "
            f"Total tickets: {locked_user.tickets}, Points: {locked_user.points}, "
            f"Daily: {locked_user.daily_tickets_earned}/{RewardsService.MAX_DAILY_TICKETS}"
        )

        return {
            'status': 'success',
            'message': 'تم إضافة تذكرة ونقطة بنجاح!',
            'tickets': locked_user.tickets,
            'daily_tickets_earned': locked_user.daily_tickets_earned
        }

    @staticmethod
    def claim_bonus_tickets(user, amount=10):
        # Enforce strict daily limit (max 1 bonus claim per day) and capped amount
        safe_amount = max(1, min(int(amount), 10))
        today = date.today()

        with db_transaction.atomic():
            locked_user = User.objects.select_for_update().get(id=user.id)
            bonus_today = AdView.objects.filter(
                user=locked_user, viewed_at=today, ad_type='Bonus'
            ).count()
            if bonus_today >= RewardsService.MAX_DAILY_BONUS_CLAIMS:
                return {
                    'status': 'error',
                    'message': 'لقد حصلت على تذاكر المكافأة اليوم بالفعل. عد غداً!'
                }

            locked_user.tickets += safe_amount
            locked_user.save(update_fields=['tickets'])
            AdView.objects.create(user=locked_user, viewed_at=today, ad_type='Bonus')

        logger.info(f"User {locked_user.username} claimed {safe_amount} BONUS tickets. Total tickets: {locked_user.tickets}")

        return {
            'status': 'success',
            'message': f'تم إضافة {safe_amount} تذاكر بنجاح!',
            'tickets': locked_user.tickets,
            'daily_tickets_earned': locked_user.daily_tickets_earned
        }

    @staticmethod
    def _calculate_wheel_scratch_luck_points():
        rand = secrets.randbelow(100) + 1
        if rand <= 20:
            return 0
        elif rand <= 40:
            return 1
        elif rand <= 60:
            return 2
        elif rand <= 80:
            return 3
        elif rand <= 90:
            return 4
        else:
            return 5

    @staticmethod
    def play_game(user, game_name, points=None):
        """
        Atomically consume 1 ticket to play Wheel, Scratch, or skill games.
        """
        today = date.today()
        with db_transaction.atomic():
            locked_user = User.objects.select_for_update().get(id=user.id)
            if locked_user.last_ticket_reset != today:
                locked_user.daily_tickets_earned = 0
                locked_user.last_ticket_reset = today

            if locked_user.tickets < 1:
                return {
                    'status': 'error',
                    'message': 'ليس لديك تذاكر كافية. يرجى مشاهدة إعلان للحصول على تذكرة.'
                }

            locked_user.tickets -= 1

            if game_name in ['تحدي الأبطال', 'X vs O'] and points is not None:
                try:
                    points_won = max(0, min(int(points), 5))
                except (TypeError, ValueError):
                    points_won = 0
            elif game_name in ['عجلة الحظ', 'بطاقة الخدش']:
                points_won = RewardsService._calculate_wheel_scratch_luck_points()
            else:
                points_won = RewardsService._calculate_geo_luck_points(locked_user.country)

            locked_user.points += points_won
            locked_user.save(update_fields=['tickets', 'points', 'daily_tickets_earned', 'last_ticket_reset'])

            PointLedger.objects.create(
                user=locked_user,
                amount=points_won,
                source='Game',
                description=f'مكافأة لعبة: {game_name}'
            )

        return {
            'status': 'success',
            'message': f'مبروك! ربحت {points_won} نقاط',
            'points_won': points_won,
            'total_points': locked_user.points,
            'tickets': locked_user.tickets
        }

    @staticmethod
    def claim_streak(user, is_weekly_box=False):
        """
        Streak gives 1 ticket daily (or 5 for day-7 box), strictly limited to ONCE per day.
        """
        today = date.today()
        tickets_won = 5 if bool(is_weekly_box) else 1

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

            locked_user.tickets += tickets_won
            locked_user.save(update_fields=['tickets'])
            AdView.objects.create(user=locked_user, viewed_at=today, ad_type='Streak')

        return {
            'status': 'success',
            'message': f'مبروك! ربحت {tickets_won} تذاكر من الاستريك',
            'tickets_won': tickets_won,
            'total_tickets': locked_user.tickets
        }

    @staticmethod
    def convert_points_to_balance(user, points_to_convert=1200):
        """
        Atomically convert positive points (>= 1200) to balance.
        """
        try:
            pts = int(points_to_convert)
        except (TypeError, ValueError):
            return {'status': 'error', 'message': 'Invalid points amount'}

        if pts < 1200:
            return {'status': 'error', 'message': 'الحد الأدنى للتحويل هو 1200 نقطة'}

        with db_transaction.atomic():
            locked_user = User.objects.select_for_update().get(id=user.id)
            if locked_user.points < pts:
                return {
                    'status': 'error',
                    'message': f'Insufficient points. Need {pts}, have {locked_user.points}'
                }

            locked_user.points -= pts
            balance_to_add = pts / 1200.0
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
            'message': f'Converted {pts} points to ${balance_to_add}',
            'new_points': locked_user.points,
            'new_balance': locked_user.balance
        }
