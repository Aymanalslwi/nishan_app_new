from ..models import User, Game, Transaction, Package
from django.db import transaction as db_transaction
from django.db.models import F
from django.utils import timezone
import logging
import threading
import time

logger = logging.getLogger(__name__)

# Backoff polling schedule (~9 minutes total) so delayed Mega Center orders still auto-complete
_POLL_INTERVALS_SECONDS = [3, 5, 8, 12, 20, 30, 45, 60, 60, 60, 120, 120]


def _is_syncable_mega_order_id(provider_response):
    if not provider_response:
        return False
    val = str(provider_response).strip()
    if not val:
        return False
    if val.startswith('MOCK-') or val == 'إرسال الطلب للمزود...' or val.startswith('معالجة يدوية'):
        return False
    return True


def _notify_and_sync_firestore(tx, fs_status, title, body):
    from dashboard.models import Notification
    from dashboard.firebase_service import send_push_notification, update_transaction_status_in_firestore

    try:
        update_transaction_status_in_firestore(
            str(tx.id),
            fs_status,
            delivery_code=tx.delivery_code,
            provider_response=tx.provider_response
        )
    except Exception as fe:
        logger.error(f"Firestore update failed for tx {tx.id}: {fe}")

    try:
        notif = Notification.objects.create(
            title=title,
            body=body,
            target_user=tx.user,
            notification_type='system',
            related_id=tx.id
        )
        if tx.user.fcm_token:
            try:
                send_push_notification(tx.user.fcm_token, notif.title, notif.body, {
                    'type': 'system',
                    'related_id': str(tx.id),
                    'target_user_id': str(tx.user.id)
                })
            except Exception as ne:
                logger.error(f"FCM failed for tx {tx.id}: {ne}")
    except Exception as e:
        logger.error(f"Notification creation failed for tx {tx.id}: {e}")


def process_mega_center_order_async(transaction_id, package_id, player_identifier, amount_int):
    from api.models import Transaction, PointLedger, Package, User
    from api.services.mega_center_service import MegaCenterService

    try:
        tx = Transaction.objects.select_related('user', 'game').get(id=transaction_id)
        package = Package.objects.select_related('game').get(id=package_id)

        # Place order with Mega Center
        result = MegaCenterService.place_order(
            package=package,
            player_identifier=player_identifier,
            reference_id=str(tx.id),
            user_phone=getattr(tx.user, 'phone_number', None),
        )

        if result['status'] == 'error':
            should_notify = False
            with db_transaction.atomic():
                tx = Transaction.objects.select_for_update().select_related('user', 'game').get(id=transaction_id)
                if tx.status == 'Pending':
                    User.objects.filter(id=tx.user_id).update(points=F('points') + amount_int)
                    PointLedger.objects.create(
                        user=tx.user,
                        amount=amount_int,
                        source='Refund',
                        description=f"إرجاع نقاط بسبب فشل شحن {tx.game.name}"
                    )
                    tx.status = 'Failed'
                    tx.provider_response = result.get('message', 'خطأ غير معروف من المزود')
                    tx.save(update_fields=['status', 'provider_response'])
                    should_notify = True

            if should_notify:
                _notify_and_sync_firestore(
                    tx,
                    'rejected',
                    'فشل طلب الشحن',
                    f'نعتذر، لم يتم تنفيذ طلبك لـ {tx.game.name}. تم إرجاع {tx.amount} نقطة إلى حسابك.'
                )
            return

        # Order accepted by Mega Center
        order_id = result.get('order_id', '')
        delivery_code = result.get('delivery_code')
        immediate_status = result.get('order_status', 'Pending')

        with db_transaction.atomic():
            tx = Transaction.objects.select_for_update().select_related('user', 'game').get(id=transaction_id)
            if tx.status != 'Pending':
                return
            tx.provider_response = order_id if order_id else result.get('raw_response', '')
            if delivery_code:
                tx.delivery_code = delivery_code
            if delivery_code or immediate_status == 'Completed':
                tx.status = 'Completed'
            tx.save(update_fields=['provider_response', 'delivery_code', 'status'])

        if tx.status == 'Completed':
            _notify_and_sync_firestore(
                tx,
                'completed',
                'تم تنفيذ الشحن!',
                f'تم تنفيذ طلبك لـ {tx.game.name} بنجاح!'
            )
            return

        # Sync initial 'pending' state with provider order ID to Firestore
        try:
            from dashboard.firebase_service import update_transaction_status_in_firestore
            update_transaction_status_in_firestore(
                str(tx.id),
                'pending',
                delivery_code=tx.delivery_code,
                provider_response=tx.provider_response
            )
        except Exception as fe:
            logger.error(f"Firestore initial pending update failed for tx {tx.id}: {fe}")

        # Extended backoff polling until Mega Center marks Completed/Failed
        if _is_syncable_mega_order_id(tx.provider_response):
            for wait_seconds in _POLL_INTERVALS_SECONDS:
                time.sleep(wait_seconds)
                updated_tx = TopupService.sync_transaction(transaction_id)
                if not updated_tx or updated_tx.status != 'Pending':
                    break
    except Exception as e:
        logger.error(f"Error in process_mega_center_order_async for tx {transaction_id}: {e}")


class TopupService:
    @staticmethod
    def create_topup(user, game_id, player_identifier, amount, package_id=None):
        """
        Create a topup transaction atomically and dispatch to Mega Center asynchronously.
        """
        try:
            game = Game.objects.get(id=game_id)
        except Game.DoesNotExist:
            return {'status': 'error', 'message': 'Game not found'}

        if game.input_type != 'none' and not player_identifier:
            return {'status': 'error', 'message': 'Input required for this product'}

        package_name = None
        applied_promo = None
        package = None
        if package_id:
            try:
                package = Package.objects.get(id=package_id)
                if package.game_id != game.id:
                    return {'status': 'error', 'message': 'الباقة المختارة لا تتبع لهذه اللعبة'}
                if not package.is_active:
                    return {'status': 'error', 'message': 'هذه الباقة غير متاحة حالياً'}
                package_name = package.name
                amount_int = package.discount_price
                applied_promo = package.resolved_promotion
            except Package.DoesNotExist:
                return {'status': 'error', 'message': 'Package not found'}
        else:
            if game.packages.filter(is_active=True).exists():
                return {'status': 'error', 'message': 'يرجى اختيار باقة محددة للشحن'}
            try:
                amount_int = int(amount)
            except Exception:
                return {'status': 'error', 'message': 'Invalid amount'}

        if amount_int <= 0:
            return {'status': 'error', 'message': 'Amount must be positive'}

        from api.models import PointLedger

        # Atomic lock on user row prevents concurrent double-spend race conditions
        with db_transaction.atomic():
            locked_user = User.objects.select_for_update().get(id=user.id)
            if locked_user.points < amount_int:
                return {'status': 'error', 'message': 'رصيد نقاطك غير كافٍ لإتمام العملية'}

            locked_user.points -= amount_int
            locked_user.save(update_fields=['points'])

            PointLedger.objects.create(
                user=locked_user,
                amount=-amount_int,
                source='Store',
                description=f"طلب شحن {game.name} - {package_name}" if package_name else f"طلب شحن {game.name}"
            )

            tx = Transaction.objects.create(
                user=locked_user,
                game=game,
                player_identifier=player_identifier,
                amount=amount_int,
                package_name=package_name,
                applied_promotion=applied_promo,
                status='Pending',
                provider_response='إرسال الطلب للمزود...' if package else 'معالجة يدوية (لا توجد باقة محددة)'
            )

            Game.objects.filter(id=game.id).update(usage_count=F('usage_count') + 1)
            new_points = locked_user.points

        # Dispatch Mega Center call after DB commit so the background thread sees the committed row
        if package:
            from django.db import close_old_connections

            def run_async():
                close_old_connections()
                try:
                    process_mega_center_order_async(tx.id, package.id, player_identifier, amount_int)
                finally:
                    close_old_connections()

            threading.Thread(target=run_async, daemon=True).start()
            try:
                from api.services.background_tasks import notify_pending_topup
                notify_pending_topup()
            except Exception:
                pass

        logger.info(f"Topup created for user {user.username}: {amount_int} points for {game.name}. Status: {tx.status}")

        return {
            'status': 'success',
            'message': 'تم إرسال طلب الشحن بنجاح' if tx.status == 'Pending' else 'تم شحن البطاقة وتسليمها فوراً',
            'transaction': {
                'id': tx.id,
                'game_id': game.id,
                'game_name': game.name,
                'player_identifier': player_identifier,
                'amount': amount_int,
                'status': tx.status,
                'delivery_code': tx.delivery_code,
                'created_at': tx.created_at.isoformat(),
                'input_type': game.input_type
            },
            'new_points': new_points
        }

    @staticmethod
    def sync_transaction(tx_id):
        """
        Safely sync a single Pending transaction with Mega Center using atomic row locks
        to prevent double refunds or duplicate notifications.
        """
        from .mega_center_service import MegaCenterService
        from api.models import PointLedger

        try:
            tx = Transaction.objects.select_related('user', 'game').get(id=tx_id)
        except Transaction.DoesNotExist:
            return None

        if tx.status != 'Pending':
            return tx

        order_id = tx.provider_response

        # 1. Handle orphaned orders stuck in 'إرسال الطلب للمزود...' for > 5 minutes
        if order_id == 'إرسال الطلب للمزود...':
            if (timezone.now() - tx.created_at).total_seconds() > 300:
                transitioned = False
                with db_transaction.atomic():
                    locked_tx = Transaction.objects.select_for_update().select_related('user', 'game').get(id=tx_id)
                    if locked_tx.status == 'Pending' and locked_tx.provider_response == 'إرسال الطلب للمزود...':
                        locked_tx.status = 'Failed'
                        locked_tx.provider_response = 'فشل الاتصال بالمزود (نهاية المهلة - لا يوجد استجابة)'
                        locked_tx.save(update_fields=['status', 'provider_response'])
                        User.objects.filter(id=locked_tx.user_id).update(points=F('points') + locked_tx.amount)
                        PointLedger.objects.create(
                            user=locked_tx.user,
                            amount=locked_tx.amount,
                            source='Refund',
                            description=f"استرجاع نقاط: تجاوز مهلة شحن {locked_tx.game.name}"
                        )
                        tx = locked_tx
                        transitioned = True
                if transitioned:
                    _notify_and_sync_firestore(
                        tx,
                        'rejected',
                        'فشل طلب الشحن',
                        f'نعتذر، لم يتم تنفيذ طلبك لـ {tx.game.name}. تم إرجاع {tx.amount} نقطة إلى حسابك.'
                    )
            return tx

        # 2. Query Mega Center outside DB lock
        if not _is_syncable_mega_order_id(order_id):
            return tx

        status_result = MegaCenterService.check_order_status(order_id)
        new_status = status_result.get('status')

        if new_status not in ('Completed', 'Failed'):
            return tx

        # 3. Apply status transition atomically so concurrent pollers never double-refund
        transitioned = False
        with db_transaction.atomic():
            locked_tx = Transaction.objects.select_for_update().select_related('user', 'game').get(id=tx_id)
            if locked_tx.status != 'Pending':
                return locked_tx

            locked_tx.status = new_status
            if new_status == 'Failed':
                User.objects.filter(id=locked_tx.user_id).update(points=F('points') + locked_tx.amount)
                PointLedger.objects.create(
                    user=locked_tx.user,
                    amount=locked_tx.amount,
                    source='Refund',
                    description=f"استرجاع نقاط: فشل شحن {locked_tx.game.name}"
                )
            elif new_status == 'Completed':
                delivery_code = status_result.get('delivery_code')
                if delivery_code:
                    locked_tx.delivery_code = delivery_code
            locked_tx.save(update_fields=['status', 'delivery_code'])
            tx = locked_tx
            transitioned = True

        if transitioned:
            if tx.status == 'Completed':
                _notify_and_sync_firestore(
                    tx,
                    'completed',
                    'تم تنفيذ الشحن!',
                    f'تم تنفيذ طلبك لـ {tx.game.name} بنجاح!'
                )
            else:
                _notify_and_sync_firestore(
                    tx,
                    'rejected',
                    'فشل طلب الشحن',
                    f'نعتذر، لم يتم تنفيذ طلبك لـ {tx.game.name}. تم استرجاع {tx.amount} نقطة إلى حسابك.'
                )
        return tx

    @staticmethod
    def sync_all_pending_transactions(limit=50):
        """Sync all Pending transactions across all users (for management command / cron)."""
        pending_ids = list(
            Transaction.objects.filter(status='Pending')
            .order_by('created_at')
            .values_list('id', flat=True)[:limit]
        )
        updated_count = 0
        for tx_id in pending_ids:
            tx = TopupService.sync_transaction(tx_id)
            if tx and tx.status != 'Pending':
                updated_count += 1
        return {'checked': len(pending_ids), 'updated': updated_count}

    @staticmethod
    def get_user_transactions(user):
        """Get all transactions for a user and sync any pending ones with Mega Center."""
        pending_ids = list(
            Transaction.objects.filter(user=user, status='Pending')
            .order_by('-created_at')
            .values_list('id', flat=True)[:15]
        )
        for tx_id in pending_ids:
            TopupService.sync_transaction(tx_id)

        return Transaction.objects.filter(user=user).select_related('game').order_by('-created_at')
