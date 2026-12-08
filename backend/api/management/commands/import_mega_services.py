import json
import os
import requests
import base64
import re
from django.core.management.base import BaseCommand
from django.conf import settings
from django.utils.text import slugify
from api.models import Game, Package, Category

class Command(BaseCommand):
    help = 'Import and synchronize services/packages from Mega Center API'

    def handle(self, *args, **options):
        self.stdout.write(self.style.WARNING("Starting Mega Center services import..."))

        # Load credentials (env variables first, then fallback to config.json)
        username = os.environ.get("MEGA_CENTER_USERNAME")
        api_key = os.environ.get("MEGA_CENTER_API_KEY")
        mock_mode_str = os.environ.get("MOCK_MODE")
        
        config_path = os.path.join(settings.BASE_DIR, 'config.json')
        config = {}
        if os.path.exists(config_path):
            with open(config_path, 'r', encoding='utf-8') as f:
                config = json.load(f)

        if not username or not api_key:
            username = config.get("MEGA_CENTER_USERNAME")
            api_key = config.get("MEGA_CENTER_API_KEY")
            mock_mode = config.get("MOCK_MODE", True)
        else:
            mock_mode = mock_mode_str.lower() == 'true' if mock_mode_str else False

        # Point Calculation Settings (Configurable with defaults: 1 USD = 1000 Points, 15% Markup, +100 Flat Points)
        usd_to_points_rate = int(os.environ.get("USD_TO_POINTS_RATE") or config.get("USD_TO_POINTS_RATE", 1000))
        markup_percent = float(os.environ.get("MARKUP_PERCENT") or config.get("MARKUP_PERCENT", 15))
        flat_markup_points = int(os.environ.get("FLAT_MARKUP_POINTS") or config.get("FLAT_MARKUP_POINTS", 100))

        services = []
        is_mock_import = True

        if not mock_mode and username and api_key:
            self.stdout.write(self.style.SUCCESS(f"Connecting to Mega Center API for User: {username}..."))
            try:
                # Prepare Basic Auth Header
                auth_str = f"{username}:{api_key}"
                auth_bytes = auth_str.encode('utf-8')
                auth_b64 = base64.b64encode(auth_bytes).decode('utf-8')
                
                headers = {
                    'Authorization': f'Basic {auth_b64}',
                    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                    'Accept': 'application/json, text/plain, */*'
                }
                
                payload = {
                    'request': 'servicelist'
                }
                
                response = requests.post(
                    'https://megatec-center.com/api/rest.php', 
                    data=payload, 
                    headers=headers,
                    timeout=15
                )
                
                if response.status_code == 200:
                    resp_json = response.json()
                    if resp_json.get('status') is True:
                        services = resp_json.get('ServiceList', [])
                        is_mock_import = False
                        self.stdout.write(self.style.SUCCESS(f"Successfully retrieved {len(services)} services from API."))
                    else:
                        self.stdout.write(self.style.ERROR(f"API Error: {resp_json.get('message', 'Unknown error')}"))
                else:
                    self.stdout.write(self.style.ERROR(f"HTTP Error: {response.status_code}"))
                    self.stdout.write(self.style.ERROR(f"Response Content: {response.text[:800]}"))
            except Exception as e:
                self.stdout.write(self.style.ERROR(f"Connection failed: {e}"))

        # Fallback to Mock Data if no credentials or connection failed
        if is_mock_import:
            self.stdout.write(self.style.WARNING("Running in MOCK mode or connection failed. Importing test services..."))
            services = [
                # PUBG Direct (Requires ID)
                {
                    "ServiceGroup": "شحن ببجي موبايل (مباشر)",
                    "ServiceApiID": 1101,
                    "ServiceName": "شدات ببجي موبايل [60] UC",
                    "Price": 0.92,
                    "Requires": [{"fieldname": "player_id", "required": True}]
                },
                {
                    "ServiceGroup": "شحن ببجي موبايل (مباشر)",
                    "ServiceApiID": 1102,
                    "ServiceName": "شدات ببجي موبايل [325] UC",
                    "Price": 4.50,
                    "Requires": [{"fieldname": "player_id", "required": True}]
                },
                # Free Fire Direct (Requires ID)
                {
                    "ServiceGroup": "شحن فري فاير (مباشر)",
                    "ServiceApiID": 1201,
                    "ServiceName": "مجوهرات فري فاير [100] جوهرة",
                    "Price": 0.99,
                    "Requires": [{"fieldname": "player_id", "required": True}]
                },
                # Google Play Cards (Requires NONE -> Digital Card)
                {
                    "ServiceGroup": "بطاقات جوجل بلاي",
                    "ServiceApiID": 2201,
                    "ServiceName": "بطاقة جوجل بلاي بقيمة 5 دولار",
                    "Price": 4.95,
                    "Requires": []
                },
                {
                    "ServiceGroup": "بطاقات جوجل بلاي",
                    "ServiceApiID": 2202,
                    "ServiceName": "بطاقة جوجل بلاي بقيمة 10 دولار",
                    "Price": 9.90,
                    "Requires": []
                },
                # Netflix Subscriptions (Requires NONE -> Digital Card)
                {
                    "ServiceGroup": "اشتراكات نتفليكس",
                    "ServiceApiID": 3301,
                    "ServiceName": "بطاقة تفعيل نتفليكس 1 شهر (أساسي)",
                    "Price": 12.00,
                    "Requires": []
                }
            ]

        # Process and import the services
        imported_games = 0
        imported_packages = 0

        # Alphanumeric slug generator for Arabic/English strings
        def make_safe_id(text):
            cleaned = re.sub(r'[^\w\s-]', '', text).strip().lower()
            return re.sub(r'[-\s]+', '_', cleaned)

        for s in services:
            service_group = s.get('ServiceGroup', 'أخرى').strip()
            service_id = str(s.get('ServiceApiID'))
            service_name = s.get('ServiceName', '').strip()
            price_usd = float(s.get('Price', 0.0))
            requires = s.get('Requires', [])

            # 1. Determine input type based on requirements
            input_type = 'none' # Default is Digital Card (no input)
            if requires:
                fields = [r.get('fieldname', '').lower() for r in requires if r.get('required')]
                if 'player_id' in fields or 'player_identifier' in fields or 'id' in fields:
                    input_type = 'id'
                elif 'phone' in fields or 'phone_number' in fields:
                    input_type = 'phone'
                elif 'email' in fields:
                    input_type = 'email'
                elif fields:
                    input_type = 'id'

            # 2. Get or create Game/App (Represented by the ServiceGroup)
            game_id = make_safe_id(service_group)
            if not game_id:
                game_id = f"group_{service_id}"

            game, game_created = Game.objects.get_or_create(
                id=game_id,
                defaults={
                    'name': service_group,
                    'name_ar': service_group,
                    'input_type': input_type,
                    'category': None, # Uncategorized by default as requested!
                    'is_active': False # Inactive by default
                }
            )
            if game_created:
                imported_games += 1

            # 3. Calculate points cost from USD price with custom configurable rules
            points_price = int(round((price_usd * usd_to_points_rate) * (1.0 + markup_percent / 100.0) + flat_markup_points))

            # 4. Create or update the Package under the Game
            package, pkg_created = Package.objects.get_or_create(
                provider_service_id=service_id,
                defaults={
                    'game': game,
                    'name': service_name,
                    'name_ar': service_name,
                    'price': points_price,
                    'is_active': False, # Inactive by default
                    'note': "شحن مباشر" if input_type != 'none' else "كود تفعيل رقمي"
                }
            )
            
            # If package already exists, do not overwrite the price to preserve user's manual pricing
            if not pkg_created:
                # We only update the name if we want, but it's safer to leave everything as the user configured it.
                # package.name = service_name
                # package.save()
                pass
            else:
                imported_packages += 1

        self.stdout.write(self.style.SUCCESS(
            f"Import finished successfully!\n"
            f"- Total Games created: {imported_games}\n"
            f"- Total Packages created: {imported_packages}\n"
            f"All services are currently 'Inactive' and 'Uncategorized'. Go to the Admin Panel to organize and activate them."
        ))
