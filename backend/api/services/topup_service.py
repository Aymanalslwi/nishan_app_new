from ..models import User, Game, Transaction, Package
import logging
import threading

logger = logging.getLogger(__name__)


def process_mega_center_order_async(transaction_id, package_id, player_identifier, amount_int):
    from api.models import Transaction, PointLedger, Package
    from api.services.mega_center_service import MegaCenterService
    from dashboard.models import Notification
    from dashboard.firebase_service import send_push_notification, update_transaction_status_in_firestore
    
    try:
        tx = Transaction.objects.get(id=transaction_id)
        package = Package.objects.get(id=package_id)
        
        # Place order
        result = MegaCenterService.place_order(
            package=package,
            player_identifier=player_identifier,
            reference_id=str(tx.id)
        )
        
        if result['status'] == 'error':
            # Refund points
            user = tx.user
            user.points += amount_int
            user.save()
            
            PointLedger.objects.create(
                user=user,
                amount=amount_int,
                source='Refund',
                description=f"إرجاع نقاط بسبب فشل شحن {tx.game.name}"
            )
            
            tx.status = 'Failed'
            tx.provider_response = result.get('message', 'خطأ غير معروف من المزود')
            tx.save()
            
            # Send system notification to user
            body_msg = f'نعتذر، لم يتم تنفيذ طلبك لـ {tx.game.name}. تم إرجاع {tx.amount} نقطة إلى حسابك.'
            notif = Notification.objects.create(
                title='فشل طلب الشحن',
                body=body_msg,
                target_user=user,
                notification_type='system',
                related_id=tx.id
            )
            
            # Update Firestore status to 'rejected' so dialog updates in real-time
            try:
                update_transaction_status_in_firestore(str(tx.id), 'rejected', provider_response=tx.provider_response)
            except Exception as fe:
                logger.error(f"Firestore update failed in background thread: {fe}")
                
            if user.fcm_token:
                try:
                    send_push_notification(user.fcm_token, notif.title, notif.body, {
                        'type': 'system', 
                        'related_id': str(tx.id), 
                        'target_user_id': str(user.id)
                    })
                except Exception as ne:
                    logger.error(f"FCM failed in background thread: {ne}")
        else:
            tx.provider_response = result.get('order_id', '')
            delivery_code = result.get('delivery_code')
            if delivery_code:
                tx.delivery_code = delivery_code
                tx.status = 'Completed'
            tx.save()
            
            # Update Firestore status to 'completed' or keep as 'pending'
            fs_status = 'completed' if tx.status == 'Completed' else 'pending'
            try:
                update_transaction_status_in_firestore(
                    str(tx.id), 
                    fs_status, 
                    delivery_code=tx.delivery_code, 
                    provider_response=tx.provider_response
                )
            except Exception as fe:
                logger.error(f"Firestore update failed in background thread: {fe}")
                
            # If completed, send system notification
            if tx.status == 'Completed':
                user = tx.user
                notif = Notification.objects.create(
                    title='تم تنفيذ الشحن!',
                    body=f'تم تنفيذ طلبك لـ {tx.game.name} بنجاح!',
                    target_user=user,
                    notification_type='system',
                    related_id=tx.id
                )
                if user.fcm_token:
                    try:
                        send_push_notification(user.fcm_token, notif.title, notif.body, {
                            'type': 'system', 
                            'related_id': str(tx.id), 
                            'target_user_id': str(user.id)
                        })
                    except Exception as ne:
                        logger.error(f"FCM failed in background thread: {ne}")
    except Exception as e:
        logger.error(f"Error in process_mega_center_order_async background thread: {e}")


class TopupService:
    @staticmethod
    def create_topup(user, game_id, player_identifier, amount, package_id=None):
        """
        Create a mock topup transaction
        """
        try:
            # Get game
            game = Game.objects.get(id=game_id)
        except Game.DoesNotExist:
            return {
                'status': 'error',
                'message': 'Game not found'
            }
            
        # Check if input is required based on game settings
        if game.input_type != 'none' and not player_identifier:
            return {
                'status': 'error',
                'message': 'Input required for this product'
            }

        # Resolve package and price
        package_name = None
        applied_promo = None
        package = None
        if package_id:
            try:
                package = Package.objects.get(id=package_id)
                package_name = package.name
                amount_int = package.discount_price
                applied_promo = package.resolved_promotion
            except Package.DoesNotExist:
                return {
                    'status': 'error',
                    'message': 'Package not found'
                }
        else:
            # Security: If game has active packages, package_id MUST be provided
            if game.packages.filter(is_active=True).exists():
                return {
                    'status': 'error',
                    'message': 'يرجى اختيار باقة محددة للشحن'
                }
            try:
                amount_int = int(amount)
            except Exception:
                return {'status': 'error', 'message': 'Invalid amount'}

        # Validate amount
        if amount_int <= 0:
            return {
                'status': 'error',
                'message': 'Amount must be positive'
            }

        # Check balance
        if user.points < amount_int:
            return {
                'status': 'error',
                'message': 'رصيد نقاطك غير كافٍ لإتمام العملية'
            }

        # Deduct points
        user.points -= amount_int
        user.save()
        
        # Add to ledger
        from api.models import PointLedger
        PointLedger.objects.create(
            user=user,
            amount=-amount_int,
            source='Store',
            description=f"طلب شحن {game.name} - {package_name}" if package_name else f"طلب شحن {game.name}"
        )

        # Create successful transaction (starts as Pending)
        transaction = Transaction.objects.create(
            user=user,
            game=game,
            player_identifier=player_identifier,
            amount=amount_int,
            package_name=package_name,
            applied_promotion=applied_promo,
            status='Pending',
            provider_response='إرسال الطلب للمزود...'
        )

        # Connect to Mega Center API in the background (asynchronously)
        if package:
            from django.db import close_old_connections
            
            def run_async():
                close_old_connections()
                try:
                    process_mega_center_order_async(transaction.id, package.id, player_identifier, amount_int)
                finally:
                    close_old_connections()
            
            threading.Thread(target=run_async, daemon=True).start()
        else:
            transaction.provider_response = 'معالجة يدوية (لا توجد باقة محددة)'
            transaction.save()

        game.usage_count += 1
        game.save(update_fields=['usage_count'])

        logger.info(f"Topup created for user {user.username}: {amount_int} points for {game.name}. Status: {transaction.status}")

        return {
            'status': 'success',
            'message': 'تم إرسال طلب الشحن بنجاح' if transaction.status == 'Pending' else 'تم شحن البطاقة وتسليمها فوراً',
            'transaction': {
                'id': transaction.id,
                'game_id': game.id,
                'game_name': game.name,
                'player_identifier': player_identifier,
                'amount': amount_int,
                'status': transaction.status,
                'delivery_code': transaction.delivery_code,
                'created_at': transaction.created_at.isoformat(),
                'input_type': game.input_type
            },
            'new_points': user.points
        }

    @staticmethod
    def get_user_transactions(user):
        """Get all transactions for a user and sync pending ones with Mega Center"""
        transactions = Transaction.objects.filter(user=user).order_by('-created_at')
        
        # Check if we should sync pending transactions
        pending_txs = transactions.filter(status='Pending')
        if pending_txs.exists():
            from .mega_center_service import MegaCenterService
            from api.models import PointLedger
            
            for tx in pending_txs:
                order_id = tx.provider_response
                # Ensure it's a valid Mega Center order ID and not a mock/empty placeholder
                if order_id and not order_id.startswith('MOCK-') and order_id != 'إرسال الطلب للمزود...' and not order_id.startswith('معالجة يدوية'):
                    status_result = MegaCenterService.check_order_status(order_id)
                    new_status = status_result.get('status')
                    
                    if new_status in ['Completed', 'Failed'] and new_status != tx.status:
                        tx.status = new_status
                        if new_status == 'Failed':
                            # Refund user
                            user.points += tx.amount
                            user.save()
                            PointLedger.objects.create(
                                user=user,
                                amount=tx.amount,
                                source='Admin',
                                description=f"استرجاع نقاط: فشل شحن {tx.game.name}"
                            )
                        elif new_status == 'Completed':
                            delivery_code = status_result.get('delivery_code')
                            if delivery_code:
                                tx.delivery_code = delivery_code
                        tx.save()
                        
        return transactions
