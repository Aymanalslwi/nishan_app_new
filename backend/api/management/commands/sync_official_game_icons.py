import re
from pathlib import Path
from django.conf import settings
from django.core.management.base import BaseCommand
from django.db import transaction
from api.cache_utils import bump_catalog_version
from api.models import Game, Package


class Command(BaseCommand):
    help = "Sync official game icons from media/games/official/<game_id>.png into Game & Package rows."

    def handle(self, *args, **options):
        official_dir = Path(settings.MEDIA_ROOT) / 'games' / 'official'
        if not official_dir.exists():
            self.stdout.write("No media/games/official directory found; skipping.")
            return

        icon_map = {}
        for f in official_dir.iterdir():
            if f.is_file() and f.suffix.lower() in {'.png', '.jpg', '.jpeg', '.webp'}:
                icon_map[f.stem] = f"games/official/{f.name}"

        if not icon_map:
            self.stdout.write("No icon files found in media/games/official.")
            return

        updated_games = 0
        with transaction.atomic():
            for game in Game.objects.all().only('id', 'icon_path'):
                safe_stem = re.sub(r'[^a-zA-Z0-9_.-]+', '_', str(game.id))
                target = icon_map.get(game.id) or icon_map.get(safe_stem)
                if not target and game.id == 'pubg_mobile_direct_topup':
                    cur_val = str(game.icon_path or '')
                    if 'anime' in cur_val or 'wallpaper' in cur_val or not cur_val:
                        target = 'games/pubg.png'
                if target and str(game.icon_path or '') != target:
                    game.icon_path = target
                    game.save(update_fields=['icon_path'])
                    updated_games += 1

            # Ensure packages inherit their parent game's official icon unless custom non-game image set
            updated_pkgs = 0
            for pkg in Package.objects.select_related('game').only('id', 'image', 'game__id', 'game__icon_path'):
                g_icon = str(getattr(pkg.game, 'icon_path', '') or '')
                if not g_icon:
                    continue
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
                    pkg.save(update_fields=['image'])
                    updated_pkgs += 1

        if updated_games or updated_pkgs:
            bump_catalog_version()
        self.stdout.write(
            self.style.SUCCESS(
                f"Official icons synced: {updated_games} games, {updated_pkgs} packages updated ({len(icon_map)} icon files available)."
            )
        )
