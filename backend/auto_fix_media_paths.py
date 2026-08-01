import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import Category, Game, Package

def fix_media():
    print("🎨 Running auto-fix for Category, Game, and Package images...")
    
    # 1. Categories mapping based on exact DB names and keywords
    category_defaults = [
        (['شحن الالعاب', 'ألعاب', 'games'], 'categories/cat_games.png'),
        (['برامج التواصل والدردشه', 'تواصل', 'دردشه', 'social'], 'categories/cat_social.png'),
        (['برامج البث الرقمي', 'بث', 'اشتراكات', 'streaming'], 'categories/cat_streaming.png'),
        (['البطائق الالكتروني', 'بطائق', 'بطاقات', 'cards'], 'categories/cat_cards.png'),
        (['تفعيلات البرامج', 'برامج', 'software'], 'categories/software.png'),
    ]
    
    for cat in Category.objects.all():
        updated = False
        cat_name = str(cat.name).lower()
        for keywords, img_path in category_defaults:
            if any(kw.lower() in cat_name for kw in keywords):
                cat.image = img_path
                cat.save()
                print(f"✅ Updated Category '{cat.name}' -> {img_path}")
                updated = True
                break
        if not updated:
            cat.image = 'categories/cat_games.png'
            cat.save()
            print(f"✅ Set default for Category '{cat.name}' -> categories/cat_games.png")

    # 2. Games mapping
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
        gid = str(game.id).lower()
        gname = str(game.name).lower()
        matched = False
        for k, img_path in game_defaults.items():
            if k in gid or k in gname:
                game.icon_path = img_path
                game.save()
                print(f"✅ Updated Game '{game.name}' -> {img_path}")
                matched = True
                break
        if not matched:
            game.icon_path = 'categories/cat_games.png'
            game.save()

    # 3. Packages mapping
    for pkg in Package.objects.all():
        game = pkg.game
        if game and game.icon_path and game.icon_path.name:
            pkg.image = game.icon_path.name
            pkg.save()
        else:
            pkg.image = 'categories/cat_cards.png'
            pkg.save()

    print("✅ All image paths updated and synchronized successfully!")

if __name__ == '__main__':
    fix_media()
