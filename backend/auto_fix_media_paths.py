import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import Category, Game, Package

def fix_media():
    print("🎨 Running auto-fix for Category, Game, and Package images...")
    
    # 1. Categories
    category_defaults = {
        'ألعاب الجوال': 'categories/cat_games.png',
        'برامج التواصل والبث': 'categories/cat_social.png',
        'بطاقات المتاجر والتسوق': 'categories/cat_cards.png',
        'الاشتراكات الرقمية': 'categories/cat_streaming.png',
        'تفعيلات البرامج': 'categories/software.png',
    }
    
    for cat in Category.objects.all():
        if not cat.image or not cat.image.name:
            for name_key, img_path in category_defaults.items():
                if name_key in cat.name or cat.name in name_key:
                    cat.image = img_path
                    cat.save()
                    print(f"Updated Category {cat.name} -> {img_path}")
                    break
        elif cat.image and cat.image.name:
            print(f"Category {cat.name} already has image: {cat.image.name}")

    # 2. Games
    game_defaults = {
        'pubg': 'games/pubg.png',
        'ff': 'games/freefire.png',
        'freefire': 'games/freefire.png',
        'cod': 'games/cod.png',
        'roblox': 'games/roblox.png',
        'ml': 'games/mobile_legends.png',
        'ludo': 'games/ludo.png',
        'yalla': 'games/yalla.png',
        'bigo': 'games/bigo.png',
        'tiktok': 'games/tiktok.png',
        'likee': 'games/likee.png',
        'jawaker': 'games/jawaker.png',
    }

    for game in Game.objects.all():
        if not game.icon_path or not game.icon_path.name:
            gid = str(game.id).lower()
            gname = str(game.name).lower()
            matched = False
            for k, img_path in game_defaults.items():
                if k in gid or k in gname:
                    game.icon_path = img_path
                    game.save()
                    print(f"Updated Game {game.name} -> {img_path}")
                    matched = True
                    break
            if not matched:
                # Default game icon
                game.icon_path = 'categories/cat_games.png'
                game.save()
                print(f"Set default icon for Game {game.name}")

    # 3. Packages
    for pkg in Package.objects.all():
        if not pkg.image or not pkg.image.name:
            game = pkg.game
            if game and game.icon_path and game.icon_path.name:
                pkg.image = game.icon_path.name
                pkg.save()
                print(f"Updated Package {pkg.name} -> {game.icon_path.name}")
            else:
                pkg.image = 'categories/cat_cards.png'
                pkg.save()

    print("✅ All image paths checked and restored successfully!")

if __name__ == '__main__':
    fix_media()
