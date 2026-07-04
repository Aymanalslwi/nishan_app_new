import requests
import logging

logger = logging.getLogger(__name__)

class B2BProviderService:
    """
    A service class to interact with a B2B API Provider like LikeCard or Reloadly.
    This handles fetching catalog and placing orders programmatically.
    """
    
    def __init__(self, api_key=None, api_secret=None, base_url="https://api.example-provider.com/v1"):
        # TODO: Replace with actual provider credentials from your Django Settings or Environment Variables
        self.api_key = api_key or "MOCK_API_KEY"
        self.api_secret = api_secret or "MOCK_API_SECRET"
        self.base_url = base_url
        
        # Headers typically used in B2B APIs
        self.headers = {
            "Authorization": f"Bearer {self.api_key}",
            "Content-Type": "application/json"
        }

    def fetch_categories(self):
        """
        Fetch all available categories from the Provider.
        """
        # MOCK IMPLEMENTATION
        # In production:
        # response = requests.get(f"{self.base_url}/categories", headers=self.headers)
        # return response.json()
        
        logger.info("Mocking fetch_categories from B2B Provider...")
        return [
            {"id": "c1", "name": "ألعاب الجوال"},
            {"id": "c2", "name": "برامج التواصل والبث"},
            {"id": "c3", "name": "بطاقات المتاجر والتسوق"},
            {"id": "c4", "name": "الاشتراكات الرقمية"},
            {"id": "c5", "name": "تفعيلات البرامج"}
        ]

    def fetch_products(self, category_id=None):
        """
        Fetch all products (games/apps) and their packages.
        """
        # MOCK IMPLEMENTATION
        logger.info(f"Mocking fetch_products for category {category_id} from B2B Provider...")
        
        # This would normally be a massive list of thousands of products returned from the API
        return [
            {
                "product_id": "p_pubg",
                "name": "PUBG Mobile",
                "category_id": "c1",
                "image_url": "https://img.icons8.com/color/96/pubg.png",
                "packages": [
                    {"pkg_id": "pkg_1", "name": "60 UC", "wholesale_price": 45, "retail_price": 60},
                    {"pkg_id": "pkg_2", "name": "325 UC", "wholesale_price": 280, "retail_price": 325}
                ]
            }
        ]

    def check_balance(self):
        """
        Check merchant balance on the provider's platform.
        """
        # MOCK IMPLEMENTATION
        # In production:
        # response = requests.get(f"{self.base_url}/balance", headers=self.headers)
        # return response.json()['balance']
        logger.info("Checking merchant balance...")
        return 5000.00 # Example: 5000 USD/SAR balance

    def place_order(self, package_id, player_id=None, quantity=1):
        """
        Execute a top-up or purchase a gift card.
        """
        # MOCK IMPLEMENTATION
        logger.info(f"Placing order for package {package_id}, Player ID: {player_id}, Qty: {quantity}")
        
        # In production:
        # payload = {"package_id": package_id, "player_id": player_id, "qty": quantity}
        # response = requests.post(f"{self.base_url}/orders", json=payload, headers=self.headers)
        # return response.json()
        
        # Return a simulated success response
        return {
            "status": "success",
            "order_id": "ORD-987654321",
            "message": "Order processed successfully",
            "details": {
                "serial_code": "XXXX-YYYY-ZZZZ" if not player_id else None,
                "player_id": player_id
            }
        }
