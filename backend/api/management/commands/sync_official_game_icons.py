import re
from pathlib import Path
from django.conf import settings
from django.core.management.base import BaseCommand
from django.db import transaction
from api.cache_utils import bump_catalog_version
from api.models import Game, Package


class Command(BaseCommand):
    help = "Sync official game icons and verified Mega Center input_types into Game & Package rows."

    # Verified directly against live Mega Center servicelist API (Requires field)
    VERIFIED_INPUT_TYPES = {
        'free_fire_garena_pin': 'none',      # Digital Card / PIN (Requires: [])
        'play_staion_network_usa': 'none',   # Digital Card / PIN (Requires: [])
        'imo_live': 'phone',                 # Requires: mobile
        'games_offers': 'phone',             # Requires: mobile
        'clash_of_clans': 'email',           # Requires: email + mobile
        'hay_day_diamonds': 'email',         # Requires: email + mobile
    }

    def handle(self, *args, **options):
        official_dir = Path(settings.MEDIA_ROOT) / 'games' / 'official'
        icon_map = {}
        if official_dir.exists():
            for f in official_dir.iterdir():
                if f.is_file() and f.suffix.lower() in {'.png', '.jpg', '.jpeg', '.webp'}:
                    icon_map[f.stem] = f"games/official/{f.name}"

        updated_games = 0
        updated_types = 0
        with transaction.atomic():
            for game in Game.objects.all().only('id', 'icon_path', 'input_type'):
                changed_fields = []
                safe_stem = re.sub(r'[^a-zA-Z0-9_.-]+', '_', str(game.id))
                target = icon_map.get(game.id) or icon_map.get(safe_stem)
                if not target and game.id == 'pubg_mobile_direct_topup':
                    cur_val = str(game.icon_path or '')
                    if 'anime' in cur_val or 'wallpaper' in cur_val or not cur_val:
                        target = 'games/pubg.png'
                if target and str(game.icon_path or '') != target:
                    game.icon_path = target
                    changed_fields.append('icon_path')
                    updated_games += 1

                expected_type = self.VERIFIED_INPUT_TYPES.get(game.id)
                if expected_type and game.input_type != expected_type:
                    game.input_type = expected_type
                    changed_fields.append('input_type')
                    updated_types += 1

                if changed_fields:
                    game.save(update_fields=changed_fields)

            # Ensure digital-card games show accurate note on packages & inherit official game icon
            updated_pkgs = 0
            for pkg in Package.objects.select_related('game').only('id', 'image', 'note', 'game__id', 'game__icon_path', 'game__input_type'):
                pkg_fields = []
                g_icon = str(getattr(pkg.game, 'icon_path', '') or '')
                if g_icon:
                    cur_img = str(pkg.image or '')
                    should_sync = (
                        not cur_img
                        or 'wallpaper' in cur_img
                        or 'anime' in cur_img
                        or '1000127370' in cur_img
                        or (cur_img.startswith('games/') and cur_img != g_icon)
                    )
                    if should_sync:
                        pkg.image = g_icon
                        pkg_fields.append('image')
                if getattr(pkg.game, 'input_type', None) == 'none' and (pkg.note or '').strip() == 'شحن مباشر':
                    pkg.note = 'كود تفعيل رقمي'
                    pkg_fields.append('note')
                if pkg_fields:
                    pkg.save(update_fields=pkg_fields)
                    updated_pkgs += 1

        if updated_games or updated_types or updated_pkgs:
            bump_catalog_version()
        self.stdout.write(
            self.style.SUCCESS(
                f"Official catalog synced: {updated_games} icons, {updated_types} input_types, {updated_pkgs} packages updated ({len(icon_map)} icon files)."
            )
        )
