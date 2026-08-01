import json
import os

def fix_fixture():
    fixture_path = os.path.join(os.path.dirname(__file__), 'api_seed.json')
    if not os.path.exists(fixture_path):
        print("❌ api_seed.json not found!")
        return

    with open(fixture_path, 'r', encoding='utf-8') as f:
        data = json.load(f)

    cat_map = {
        1: 'categories/cat_games.png',
        2: 'categories/cat_social.png',
        3: 'categories/cat_cards.png',
        4: 'categories/cat_streaming.png',
        5: 'categories/software.png',
    }

    game_img_map = {}
    updated_cats = 0
    updated_games = 0
    updated_pkgs = 0

    for item in data:
        model = item.get('model')
        pk = item.get('pk')
        fields = item.get('fields', {})

        # 1. Categories
        if model == 'api.category':
            name = fields.get('name', '')
            if 'ألعاب' in name or 'شحن' in name:
                fields['image'] = 'categories/cat_games.png'
            elif 'تواصل' in name or 'دردشه' in name or 'برامج' in name and 'تواصل' in name:
                fields['image'] = 'categories/cat_social.png'
            elif 'بث' in name or 'اشتراكات' in name:
                fields['image'] = 'categories/cat_streaming.png'
            elif 'بطائ' in name or 'بطاق' in name or 'تسوق' in name:
                fields['image'] = 'categories/cat_cards.png'
            elif 'تفعيل' in name or 'برامج' in name:
                fields['image'] = 'categories/software.png'
            else:
                fields['image'] = cat_map.get(pk, 'categories/cat_games.png')
            updated_cats += 1

        # 2. Games
        elif model == 'api.game':
            gid = str(fields.get('id', pk)).lower()
            gname = str(fields.get('name', '')).lower()
            
            icon = 'categories/cat_games.png'
            if 'pubg' in gid or 'pubg' in gname:
                icon = 'games/pubg.png'
            elif 'ff' in gid or 'freefire' in gid or 'فراي' in gname or 'free' in gname:
                icon = 'games/freefire.png'
            elif 'cod' in gid or 'call' in gname:
                icon = 'games/cod.png'
            elif 'roblox' in gid or 'روبلوكس' in gname:
                icon = 'games/roblox.png'
            elif 'ml' in gid or 'legend' in gname:
                icon = 'games/mobile_legends.png'
            elif 'ludo' in gid or 'لودو' in gname:
                icon = 'games/ludo.png'
            elif 'yalla' in gid or 'يلا' in gname:
                icon = 'games/yalla.png'
            elif 'bigo' in gid or 'بيجو' in gname:
                icon = 'games/bigo.png'
            elif 'tiktok' in gid or 'تيك' in gname:
                icon = 'games/tiktok.png'
            elif 'likee' in gid or 'لايكي' in gname:
                icon = 'games/likee.png'
            elif 'jawaker' in gid or 'جواكر' in gname:
                icon = 'games/jawaker.png'

            fields['icon_path'] = icon
            game_img_map[pk] = icon
            updated_games += 1

        # 3. Packages
        elif model == 'api.package':
            game_pk = fields.get('game')
            pkg_img = game_img_map.get(game_pk, 'categories/cat_cards.png')
            fields['image'] = pkg_img
            updated_pkgs += 1

    with open(fixture_path, 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, indent=2)

    print(f"🎉 SUCCESS! Updated api_seed.json fixture:")
    print(f"   - Categories: {updated_cats}")
    print(f"   - Games: {updated_games}")
    print(f"   - Packages: {updated_pkgs}")

if __name__ == '__main__':
    fix_fixture()
