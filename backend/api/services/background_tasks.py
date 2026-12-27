import threading
import time
import logging
from django.db import close_old_connections, connections

logger = logging.getLogger(__name__)

_wakeup_event = threading.Event()
_has_pending_hint = True  # Run one check on server startup in case restart left pending orders
_started = False
_start_lock = threading.Lock()

IDLE_SLEEP_SECONDS = 6 * 3600  # 6 hours idle sleep -> allows Neon scale-to-zero cleanly
SETTLE_INTERVAL_SECONDS = 6 * 3600


def notify_pending_topup():
    """Wake the background sync loop immediately when a new Pending topup order is created."""
    global _has_pending_hint
    _has_pending_hint = True
    _wakeup_event.set()


def sync_pending_transactions_loop():
    """
    Neon Scale-to-Zero friendly background worker:
    - Polls Mega Center pending orders ONLY while active pending orders exist (25s -> 45s -> 90s).
    - Sleeps silently (0 DB queries, all connections closed) when idle so Neon auto-suspends cleanly.
    - Runs weekly leaderboard settlement at most once every 6 hours.
    """
    global _has_pending_hint
    from api.services.topup_service import TopupService
    from api.services.leaderboard_service import LeaderboardService

    # Brief startup delay so Gunicorn workers finish booting before the first check
    _wakeup_event.wait(timeout=15)
    last_settle_ts = 0.0
    consecutive_pending_polls = 0

    while True:
        _wakeup_event.clear()
        still_pending = False
        try:
            now_ts = time.monotonic()
            need_settle = (now_ts - last_settle_ts) >= SETTLE_INTERVAL_SECONDS
            need_pending = _has_pending_hint

            if need_pending or need_settle:
                close_old_connections()
                if need_pending:
                    res = TopupService.sync_all_pending_transactions(limit=50)
                    checked = int((res or {}).get('checked', 0))
                    updated = int((res or {}).get('updated', 0))
                    still_pending = (checked - updated) > 0
                    _has_pending_hint = still_pending

                if need_settle:
                    LeaderboardService.settle_due_weeks()
                    last_settle_ts = now_ts
        except Exception as e:
            logger.error(f"Error in global sync loop: {e}")
            still_pending = False
        finally:
            try:
                close_old_connections()
                connections.close_all()
            except Exception:
                pass

        if still_pending:
            consecutive_pending_polls += 1
            wait_sec = 25 if consecutive_pending_polls <= 4 else (45 if consecutive_pending_polls <= 10 else 90)
        else:
            consecutive_pending_polls = 0
            wait_sec = IDLE_SLEEP_SECONDS

        _wakeup_event.wait(timeout=wait_sec)


def start_background_tasks():
    global _started
    with _start_lock:
        if _started:
            return
        _started = True
    thread = threading.Thread(target=sync_pending_transactions_loop, daemon=True)
    thread.start()
