import time
import random


class MockProvider:
    """
    Mock provider for simulating external service responses
    Can be replaced with real provider integration later
    """

    @staticmethod
    def process_topup(game_id, player_id, amount):
        """
        Simulate topup processing with artificial delay
        """
        # Simulate processing delay
        delay = random.uniform(0.5, 1.5)
        time.sleep(delay)

        # Simulate success/failure (90% success rate)
        success = random.random() < 0.9

        if success:
            return {
                'success': True,
                'provider_transaction_id': f'MOCK-{random.randint(100000, 999999)}',
                'message': f'Successfully topped up {amount} for player {player_id} in {game_id}',
                'timestamp': time.time()
            }
        else:
            return {
                'success': False,
                'error_code': 'PROVIDER_ERROR',
                'message': 'Mock provider error - please try again',
                'timestamp': time.time()
            }

    @staticmethod
    def verify_player_id(game_id, player_id):
        """
        Simulate player ID verification
        """
        # In demo mode, all player IDs are valid
        return {
            'valid': True,
            'player_name': f'Player_{player_id[:4]}',
            'game_id': game_id
        }

    @staticmethod
    def get_provider_status():
        """
        Check mock provider status
        """
        return {
            'status': 'online',
            'mode': 'mock',
            'message': 'Mock provider is running in demo mode'
        }
