from django.core.management.base import BaseCommand
from api.services.topup_service import TopupService


class Command(BaseCommand):
    help = 'Sync all Pending Mega Center topup orders and update status/Firestore/notifications.'

    def add_arguments(self, parser):
        parser.add_argument('--limit', type=int, default=50, help='Maximum pending orders to check per run')

    def handle(self, *args, **options):
        limit = options['limit']
        result = TopupService.sync_all_pending_transactions(limit=limit)
        self.stdout.write(
            self.style.SUCCESS(
                f"Checked {result['checked']} pending orders; updated {result['updated']}."
            )
        )
