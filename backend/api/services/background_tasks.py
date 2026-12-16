import threading
import time
import logging
from django.db import close_old_connections

logger = logging.getLogger(__name__)


def sync_pending_transactions_loop():
    """Background loop that continuously syncs pending topups and Friday weekly leaderboard prizes."""
    from api.services.topup_service import TopupService
    from api.services.leaderboard_service import LeaderboardService

    while True:
        try:
            time.sleep(20)
            close_old_connections()
            TopupService.sync_all_pending_transactions(limit=50)
            LeaderboardService.settle_due_weeks()
        except Exception as e:
            logger.error(f"Error in global sync loop: {e}")
        finally:
            close_old_connections()


def start_background_tasks():
    thread = threading.Thread(target=sync_pending_transactions_loop, daemon=True)
    thread.start()
