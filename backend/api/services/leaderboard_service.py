from datetime import datetime, timedelta, timezone as dt_timezone
import logging

from django.conf import settings
from django.db import transaction as db_transaction
from django.db.models import F
from django.utils import timezone

from ..models import PointLedger, Setting, User, WeeklyLeaderboardCycle, WeeklyLeaderboardEntry

logger = logging.getLogger(__name__)

# Arabia Standard Time (UTC+3): Friday 10:00 PM weekly prize reset
ARABIA_TZ = dt_timezone(timedelta(hours=3))


class LeaderboardService:
    DEFAULT_PRIZES = (2000, 2000, 2000, 1500, 1500, 1000, 1000, 1000, 1000, 1000)
    MAX_LEADERBOARD_ENTRIES = 10

    @staticmethod
    def are_prizes_enabled():
        try:
            s = Setting.objects.filter(key='LB_PRIZES_ENABLED').first()
            return bool(s and str(s.value).strip().lower() in ('true', '1', 'yes', 'on'))
        except Exception:
            return False

    @staticmethod
    def resolve_user_avatar(user):
        avatar = getattr(user, 'avatar', None)
        if not avatar:
            return ''
        try:
            url = str(avatar.url or '').strip()
            if not url:
                return ''
            if url.startswith('http://') or url.startswith('https://'):
                return url
            base = getattr(settings, 'BACKEND_URL', 'https://nishan-app.site').rstrip('/')
            return f"{base}{url if url.startswith('/') else '/' + url}"
        except Exception:
            return ''

    @classmethod
    def get_prizes(cls):
        if not cls.are_prizes_enabled():
            return tuple(0 for _ in range(cls.MAX_LEADERBOARD_ENTRIES))
        prizes = []
        for idx in range(cls.MAX_LEADERBOARD_ENTRIES):
            val = cls.DEFAULT_PRIZES[idx]
            try:
                s = Setting.objects.filter(key=f'LB_PRIZE_{idx + 1}').first()
                if s and str(s.value).strip().isdigit():
                    val = max(0, int(str(s.value).strip()))
            except Exception:
                pass
            prizes.append(val)
        return tuple(prizes)

    @staticmethod
    def get_current_week_info(now_utc=None):
        """
        Returns (week_key, week_start_utc, week_end_utc) anchored at Friday 22:00 UTC+3.
        """
        if now_utc is None:
            now_utc = timezone.now()
        local_now = now_utc.astimezone(ARABIA_TZ)
        days_until_friday = (4 - local_now.weekday()) % 7
        if days_until_friday == 0 and (local_now.hour > 22 or (local_now.hour == 22 and (local_now.minute > 0 or local_now.second > 0))):
            days_until_friday = 7

        friday_date = (local_now + timedelta(days=days_until_friday)).date()
        end_local = datetime(friday_date.year, friday_date.month, friday_date.day, 22, 0, 0, tzinfo=ARABIA_TZ)
        if local_now >= end_local:
            friday_date = friday_date + timedelta(days=7)
            end_local = datetime(friday_date.year, friday_date.month, friday_date.day, 22, 0, 0, tzinfo=ARABIA_TZ)

        start_local = end_local - timedelta(days=7)
        return friday_date.isoformat(), start_local.astimezone(dt_timezone.utc), end_local.astimezone(dt_timezone.utc)

    @classmethod
    def ensure_current_cycle(cls, now_utc=None):
        week_key, _, end_utc = cls.get_current_week_info(now_utc)
        p1, p2, p3 = cls.get_prizes()[:3]
        cycle, created = WeeklyLeaderboardCycle.objects.get_or_create(
            week_key=week_key,
            defaults={
                'ends_at': end_utc,
                'prize_1st': p1,
                'prize_2nd': p2,
                'prize_3rd': p3,
            },
        )
        if not created and not cycle.settled and (cycle.prize_1st != p1 or cycle.prize_2nd != p2 or cycle.prize_3rd != p3):
            cycle.prize_1st, cycle.prize_2nd, cycle.prize_3rd = p1, p2, p3
            cycle.save(update_fields=['prize_1st', 'prize_2nd', 'prize_3rd'])
        return cycle

    @classmethod
    def settle_due_weeks(cls, now_utc=None):
        """
        Idempotently settles any closed Friday 10:00 PM UTC+3 weekly cycles and delivers prizes to top 3 players.
        """
        if now_utc is None:
            now_utc = timezone.now()

        due_ids = list(
            WeeklyLeaderboardCycle.objects.filter(settled=False, ends_at__lte=now_utc)
            .values_list('id', flat=True)
        )
        if not due_ids:
            return []

        settled_weeks = []
        for cid in due_ids:
            with db_transaction.atomic():
                cycle = WeeklyLeaderboardCycle.objects.select_for_update().get(id=cid)
                if cycle.settled or cycle.ends_at > now_utc:
                    continue

                prizes_active = cls.are_prizes_enabled()
                top_entries = list(
                    WeeklyLeaderboardEntry.objects.filter(week_key=cycle.week_key, score__gt=0)
                    .select_related('user')
                    .order_by('-score', '-wins_count', 'updated_at')[:cls.MAX_LEADERBOARD_ENTRIES]
                )
                prizes = cls.get_prizes() if prizes_active else tuple(0 for _ in range(cls.MAX_LEADERBOARD_ENTRIES))
                winners_summary = []

                for rank_idx, entry in enumerate(top_entries):
                    prize = prizes[rank_idx] if (prizes_active and rank_idx < len(prizes)) else 0
                    rank_num = rank_idx + 1
                    if prize > 0:
                        locked_user = User.objects.select_for_update().get(id=entry.user_id)
                        locked_user.points += prize
                        locked_user.save(update_fields=['points'])
                        PointLedger.objects.create(
                            user=locked_user,
                            amount=prize,
                            source='DailyReward',
                            description=f'جائزة المركز #{rank_num} في صدارة الأسبوع ({cycle.week_key})',
                        )
                        try:
                            from dashboard.models import Notification
                            from dashboard.firebase_service import send_push_notification
                            title = f'🏆 مبروك! المركز #{rank_num} في الصدارة الأسبوعية'
                            body = f'ربحت +{prize} نقطة لتفوقك في ألعاب نيشان هذا الأسبوع!'
                            Notification.objects.create(
                                title=title,
                                body=body,
                                target_user=locked_user,
                                notification_type='offer',
                            )
                            if locked_user.fcm_token:
                                send_push_notification(locked_user.fcm_token, title, body, {'type': 'offer'})
                        except Exception as ne:
                            logger.warning(f"Leaderboard push notification skipped: {ne}")

                    winners_summary.append({
                        'rank': rank_num,
                        'username': entry.user.username,
                        'account_id': entry.user.account_id or '',
                        'avatar': cls.resolve_user_avatar(entry.user),
                        'score': entry.score,
                        'wins_count': entry.wins_count,
                        'prize': prize,
                    })

                cycle.settled = True
                cycle.settled_at = now_utc
                cycle.winners_summary = winners_summary
                cycle.save(update_fields=['settled', 'settled_at', 'winners_summary'])
                settled_weeks.append({'week_key': cycle.week_key, 'winners': winners_summary})
                logger.info(f"Settled weekly leaderboard {cycle.week_key}: {len(winners_summary)} winners")

        return settled_weeks

    @classmethod
    def award_points(cls, user, lb_points, now_utc=None, increment_wins=True):
        if now_utc is None:
            now_utc = timezone.now()
        cls.settle_due_weeks(now_utc)
        cycle = cls.ensure_current_cycle(now_utc)

        pts = max(1, int(lb_points))
        inc_w = 1 if increment_wins else 0
        with db_transaction.atomic():
            entry, created = WeeklyLeaderboardEntry.objects.select_for_update().get_or_create(
                week_key=cycle.week_key,
                user=user,
                defaults={'score': pts, 'wins_count': inc_w},
            )
            if not created:
                WeeklyLeaderboardEntry.objects.filter(id=entry.id).update(
                    score=F('score') + pts,
                    wins_count=F('wins_count') + inc_w,
                )
                entry.refresh_from_db()

        rank = cls.get_user_rank(cycle.week_key, entry)
        return {
            'week_key': cycle.week_key,
            'points_added': pts,
            'my_week_score': entry.score,
            'my_week_wins': entry.wins_count,
            'my_week_rank': rank,
        }

    @staticmethod
    def get_user_rank(week_key, entry):
        higher = WeeklyLeaderboardEntry.objects.filter(
            week_key=week_key,
            score__gt=entry.score,
        ).count()
        tie_better = WeeklyLeaderboardEntry.objects.filter(
            week_key=week_key,
            score=entry.score,
            wins_count__gt=entry.wins_count,
        ).count()
        return higher + tie_better + 1

    @classmethod
    def get_leaderboard_payload(cls, user, limit=10):
        now_utc = timezone.now()
        cls.settle_due_weeks(now_utc)
        cycle = cls.ensure_current_cycle(now_utc)
        capped_limit = min(max(1, int(limit or cls.MAX_LEADERBOARD_ENTRIES)), cls.MAX_LEADERBOARD_ENTRIES)

        top_qs = list(
            WeeklyLeaderboardEntry.objects.filter(week_key=cycle.week_key, score__gt=0)
            .select_related('user')
            .order_by('-score', '-wins_count', 'updated_at')[:capped_limit]
        )
        entries = []
        for idx, e in enumerate(top_qs, start=1):
            entries.append({
                'rank': idx,
                'username': e.user.username,
                'account_id': e.user.account_id or '',
                'avatar': cls.resolve_user_avatar(e.user),
                'score': e.score,
                'wins_count': e.wins_count,
                'is_me': (user is not None and e.user_id == user.id),
            })

        my_score = 0
        my_wins = 0
        my_rank = None
        if user is not None:
            my_entry = WeeklyLeaderboardEntry.objects.filter(week_key=cycle.week_key, user=user).first()
            if my_entry and my_entry.score > 0:
                my_score = my_entry.score
                my_wins = my_entry.wins_count
                my_rank = cls.get_user_rank(cycle.week_key, my_entry)

        # Score needed to displace the #10 spot when at least 10 active competitors exist
        tenth_entry = (
            WeeklyLeaderboardEntry.objects.filter(week_key=cycle.week_key, score__gt=0)
            .order_by('-score', '-wins_count', 'updated_at')[cls.MAX_LEADERBOARD_ENTRIES - 1 : cls.MAX_LEADERBOARD_ENTRIES]
        )
        tenth_score = tenth_entry[0].score if tenth_entry else 0
        stars_to_top10 = max(0, (tenth_score + 1) - my_score) if (len(top_qs) >= cls.MAX_LEADERBOARD_ENTRIES and (my_rank is None or my_rank > cls.MAX_LEADERBOARD_ENTRIES)) else 0

        prizes_enabled = cls.are_prizes_enabled()
        secs_left = max(0, int((cycle.ends_at - now_utc).total_seconds()))

        return {
            'status': 'success',
            'week_key': cycle.week_key,
            'ends_at': cycle.ends_at.isoformat(),
            'seconds_remaining': secs_left,
            'prizes_enabled': prizes_enabled,
            'prizes': list(cls.get_prizes()) if prizes_enabled else [],
            'max_entries': cls.MAX_LEADERBOARD_ENTRIES,
            'entries': entries,
            'my_rank': my_rank,
            'my_score': my_score,
            'my_wins': my_wins,
            'tenth_score': tenth_score,
            'stars_to_top10': stars_to_top10,
            'last_week': None,
        }
