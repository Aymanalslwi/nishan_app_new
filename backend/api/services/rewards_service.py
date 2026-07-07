from ..models import User, AdView, PointLedger
from datetime import date
from django.conf import settings
import logging
import random

logger = logging.getLogger(__name__)

class RewardsService:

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
        weak_countries = ['Egypt', 'Algeria', 'Iraq', 'Syria', 'Yemen', 'Morocco', 'Tunisia', 'Sudan', 'Jordan', 'Lebanon', 'مصر', 'الجزائر', 'العراق', 'سوريا', 'اليمن', 'المغرب', 'تونس', 'السودان', 'الاردن', 'لبنان']
        
        is_weak = False
        if country:
            for wc in weak_countries:
                if wc.lower() in country.lower():
                    is_weak = True
                    break
                    
        rand = random.randint(1, 100)
        if is_weak:
            if rand <= 30: return 0
            elif rand <= 80: return 1 # 30 + 50 = 80
            elif rand <= 92: return 2 # 80 + 12 = 92
            elif rand <= 98: return 3 # 92 + 6 = 98
            else: return 4            # 98 + 2 = 100 (0% chance for 5)
        else:
            # Gulf/Pro countries
            if rand <= 15: return 0
            elif rand <= 35: return 1 # 15 + 20 = 35
            elif rand <= 60: return 2 # 35 + 25 = 60
            elif rand <= 85: return 3 # 60 + 25 = 85
            elif rand <= 95: return 4 # 85 + 10 = 95
            else: return 5

    @staticmethod
    def get_tickets_status(user):
        RewardsService._check_daily_reset(user)
        return {
            'status': 'success',
            'tickets': user.tickets,
            'daily_tickets_earned': user.daily_tickets_earned,
            'max_daily_tickets': 20
        }

    @staticmethod
    def claim_ticket_ad(user):
        RewardsService._check_daily_reset(user)
        
        if user.daily_tickets_earned >= 20:
            return {
                'status': 'error',
                'message': 'لقد استنفدت الحد الأقصى للإعلانات اليوم (20 إعلان). عد غداً!'
            }
            
        user.tickets += 1
        user.daily_tickets_earned += 1
        user.points += 1
        user.save()

        # Log point transaction in PointLedger
        PointLedger.objects.create(
            user=user,
            amount=1,
            source='Ad',
            description='تم الحصول على نقطة من مشاهدة إعلان'
        )
        
        today = date.today()
        AdView.objects.create(user=user, viewed_at=today)
        
        logger.info(f"User {user.username} claimed ticket & point. Total tickets: {user.tickets}, Points: {user.points}, Daily: {user.daily_tickets_earned}/20")
        
        return {
            'status': 'success',
            'message': 'تم إضافة تذكرة ونقطة بنجاح!',
            'tickets': user.tickets,
            'daily_tickets_earned': user.daily_tickets_earned
        }

    @staticmethod
    def claim_bonus_tickets(user, amount=10):
        # Bypasses the daily limit completely
        user.tickets += amount
        user.save()
        
        today = date.today()
        AdView.objects.create(user=user, viewed_at=today)
        
        logger.info(f"User {user.username} claimed {amount} BONUS tickets. Total tickets: {user.tickets}")
        
        return {
            'status': 'success',
            'message': f'تم إضافة {amount} تذاكر بنجاح!',
            'tickets': user.tickets,
            'daily_tickets_earned': user.daily_tickets_earned # stays unchanged
        }

    @staticmethod
    def _calculate_wheel_scratch_luck_points():
        rand = random.randint(1, 100)
        if rand <= 35:
            return 1       # 35%
        elif rand <= 75:
            return 2       # 40% (Total 1-2 points is 75%, highest chance)
        elif rand <= 89:
            return 3       # 14%
        elif rand <= 99:
            return 0       # 10% (Total 0-3 points is 24%, lower chance)
        else:
            return random.choice([4, 5]) # 1% (Extremely rare/near impossible)

    @staticmethod
    def play_game(user, game_name, points=None):
        """
        Consume 1 ticket to play Wheel, Scratch, or Soccer
        """
        RewardsService._check_daily_reset(user)
        
        if user.tickets < 1:
            return {
                'status': 'error',
                'message': 'ليس لديك تذاكر كافية. يرجى مشاهدة إعلان للحصول على تذكرة.'
            }
            
        # Deduct ticket
        user.tickets -= 1
        
        # Calculate points
        if game_name in ['تحدي الأبطال', 'X vs O'] and points is not None:
            points_won = min(int(points), 5) # Max 5 points for skill games
        elif game_name in ['عجلة الحظ', 'بطاقة الخدش']:
            points_won = RewardsService._calculate_wheel_scratch_luck_points()
        else:
            points_won = RewardsService._calculate_geo_luck_points(user.country)
        
        # Add points
        user.points += points_won
        user.save()
        
        PointLedger.objects.create(
            user=user, amount=points_won, source='Game', description=f'مكافأة لعبة: {game_name}'
        )
        
        return {
            'status': 'success',
            'message': f'مبروك! ربحت {points_won} نقاط',
            'points_won': points_won,
            'total_points': user.points,
            'tickets': user.tickets
        }

    @staticmethod
    def claim_streak(user, is_weekly_box=False):
        """
        Streak directly gives 1 ticket daily, or 5 tickets for the weekly box (day 7).
        """
        tickets_won = 5 if is_weekly_box else 1
        
        user.tickets += tickets_won
        user.save()
        
        today = date.today()
        AdView.objects.create(user=user, viewed_at=today)
        
        return {
            'status': 'success',
            'message': f'مبروك! ربحت {tickets_won} تذاكر من الاستريك',
            'tickets_won': tickets_won,
            'total_tickets': user.tickets
        }

    @staticmethod
    def convert_points_to_balance(user, points_to_convert=1200):
        """
        Convert points to balance (1200 points = $1 logic if needed)
        """
        if user.points < points_to_convert:
            return {
                'status': 'error',
                'message': f'Insufficient points. Need {points_to_convert}, have {user.points}'
            }

        user.points -= points_to_convert
        
        # Assuming 1200 points = $1
        balance_to_add = points_to_convert / 1200.0
        user.balance += balance_to_add
        user.save()

        logger.info(f"User {user.username} converted {points_to_convert} points to ${balance_to_add}")

        return {
            'status': 'success',
            'message': f'Converted {points_to_convert} points to ${balance_to_add}',
            'new_points': user.points,
            'new_balance': user.balance
        }
