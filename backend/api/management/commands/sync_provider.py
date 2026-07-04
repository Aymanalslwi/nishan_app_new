from django.core.management.base import BaseCommand
from api.models import Category, Game, Package
from api.provider_service import B2BProviderService
import logging

logger = logging.getLogger(__name__)

class Command(BaseCommand):
    help = 'Syncs Categories, Games, and Packages from the B2B API Provider'

    def handle(self, *args, **kwargs):
        self.stdout.write(self.style.NOTICE('Starting sync from B2B Provider...'))
        
        provider = B2BProviderService()
        
        # 1. Fetch Categories
        self.stdout.write('Fetching categories...')
        categories_data = provider.fetch_categories()
        
        # Create a mapping for category IDs
        cat_map = {}
        for index, cat_data in enumerate(categories_data):
            # Try to get or create category based on name (or external ID in a real scenario)
            cat, created = Category.objects.get_or_create(
                name=cat_data['name'],
                defaults={'sort_order': index + 1}
            )
            cat_map[cat_data['id']] = cat
            if created:
                self.stdout.write(self.style.SUCCESS(f'Created new category: {cat.name}'))

        # 2. Fetch Products (Games/Apps)
        self.stdout.write('Fetching products...')
        products_data = provider.fetch_products()
        
        for prod_data in products_data:
            cat = cat_map.get(prod_data['category_id'])
            if not cat:
                continue
                
            # Get or create the Game
            game, created = Game.objects.get_or_create(
                id=prod_data['product_id'],
                defaults={
                    'name': prod_data['name'],
                    'category': cat,
                }
            )
            if created:
                self.stdout.write(self.style.SUCCESS(f'Created new game: {game.name}'))
            
            # Sync Packages
            # Clear existing packages for this game to replace with fresh pricing
            game.packages.all().delete()
            
            for pkg_data in prod_data['packages']:
                # Automatically calculate retail price by adding a margin to wholesale
                # Or use the provider's retail price suggestion
                margin = 1.10 # 10% profit margin
                selling_price = pkg_data.get('wholesale_price', pkg_data['retail_price']) * margin
                
                Package.objects.create(
                    game=game,
                    name=pkg_data['name'],
                    price=int(selling_price),
                    note='تم المزامنة من المزود'
                )
            
            self.stdout.write(self.style.SUCCESS(f'Synced packages for {game.name}'))

        self.stdout.write(self.style.SUCCESS('✅ Successfully synced catalog from B2B Provider.'))
