import os
import re
import sqlite3
from pathlib import Path
from django.conf import settings
from django.core.management.base import BaseCommand
from api.cache_utils import bump_catalog_version
from api.models import Category, Game


def _has_token(haystack, keyword):
    pattern = r'(?:^|[\s_\-./()[\]])' + re.escape(keyword) + r'(?:$|[\s_\-./()[\]])'
    return re.search(pattern, haystack) is not None


CATEGORY_ICON_RULES = [
    (('ألعاب', 'الالعاب', 'game'), 'categories/cat_games.png'),
    (('تواصل', 'دردش', 'شحن برامج', 'social', 'chat'), 'categories/cat_social.png'),
    (('بث', 'مشاهدة', 'اشتراك', 'stream', 'subs'), 'categories/cat_streaming.png'),
    (('بطائق', 'بطاق', 'متاجر', 'card', 'gift'), 'categories/cat_cards.png'),
    (('تفعيل', 'برمج', 'software'), 'categories/software.png'),
]

GAME_KEYWORD_RULES = [
    (('pubg', 'ببجي'), 'games/pubg.png'),
    (('midasbuy',), 'games/midasbuy.png'),
    (('free_fire', 'freefire', 'فري فاير', 'garena'), 'games/freefire.png'),
    (('razer',), 'games/razer.png'),
    (('itunes', 'apple', 'آيتونز', 'ايتونز'), 'games/itunes.png'),
    (('google_play', 'gplay', 'جوجل بلاي'), 'games/gplay.png'),
    (('roblox',), 'games/roblox.png'),
    (('minecraft',), 'games/minecraft.png'),
    (('clash',), 'games/clash.png'),
    (('tiktok', 'تيك توك', 'تيكتوك'), 'games/tiktok.png'),
    (('bigo',), 'games/bigo.png'),
    (('likee',), 'games/likee.png'),
    (('tango',), 'games/tango.png'),
    (('shahid', 'شاهد'), 'games/shahid.png'),
    (('netflix', 'نتفليكس'), 'games/netflix.png'),
    (('spacetoon', 'سبيستون'), 'games/spacetoon.png'),
    (('bein',), 'games/bein.png'),
    (('shein', 'شي إن'), 'games/shein.png'),
    (('noon', 'نون'), 'games/noon.png'),
    (('amazon', 'أمازون'), 'games/amazon.png'),
    (('steam', 'ستيم'), 'games/steam.png'),
    (('xbox',), 'games/xbox.png'),
    (('nintendo',), 'games/nintendo.png'),
    (('valorant',), 'games/valorant.png'),
    (('windows',), 'games/windows.png'),
    (('office',), 'games/office.png'),
    (('kaspersky',), 'games/kaspersky.png'),
    (('stc',), 'games/stc.png'),
    (('yaahlan', 'ahlan', 'أهلاً', 'اهلا'), 'games/ahlan.png'),
    (('yalla', 'يلا'), 'games/yalla.png'),
    (('yoho', 'يوهو'), 'games/yoho.png'),
    (('azar',), 'games/azar.png'),
    (('chamet',), 'games/chamet.png'),
    (('hago',), 'games/hago.png'),
    (('sango', 'سانجو'), 'games/sango.png'),
    (('uplive',), 'games/uplive.png'),
    (('discord',), 'games/discord.png'),
    (('snapchat',), 'games/snapchat.png'),
    (('spotify',), 'games/spotify.png'),
    (('youtube',), 'games/youtube.png'),
]


class Command(BaseCommand):
    help = 'Restore saved game and category icon paths from local media & db.sqlite3 backup without clobbering existing uploads.'

    def add_arguments(self, parser):
        parser.add_argument('--dry-run', action='store_true', help='Preview matches without saving to database.')
        parser.add_argument('--force', action='store_true', help='Overwrite existing icon paths too.')

    def handle(self, *args, **options):
        dry_run = options['dry_run']
        force = options['force']
        media_root = Path(settings.MEDIA_ROOT)

        sqlite_map = {}
        sq_path = Path(settings.BASE_DIR) / 'db.sqlite3'
        if sq_path.exists():
            try:
                con = sqlite3.connect(str(sq_path))
                for gid, icon in con.execute("SELECT id, icon_path FROM api_game WHERE icon_path != ''").fetchall():
                    if icon and (media_root / icon).exists():
                        sqlite_map[gid.lower()] = icon
                con.close()
            except Exception as exc:
                self.stdout.write(self.style.WARNING(f'Could not read db.sqlite3: {exc}'))

        cat_updated = 0
        for cat in Category.objects.all():
            if cat.image and not force and (media_root / str(cat.image)).exists():
                continue
            hay = f'{cat.name} {cat.name_ar or ""} {cat.name_en or ""}'.lower()
            matched_rel = None
            for keys, rel in CATEGORY_ICON_RULES:
                if any(_has_token(hay, k) or k in hay for k in keys) and (media_root / rel).exists():
                    matched_rel = rel
                    break
            if matched_rel:
                self.stdout.write(f'[CAT] {cat.id} ({cat.name}) -> {matched_rel}')
                if not dry_run:
                    cat.image = matched_rel
                    cat.save(update_fields=['image'])
                cat_updated += 1

        game_updated = 0
        for game in Game.objects.all():
            current = str(game.icon_path or '').strip()
            if current and not force and (media_root / current).exists():
                continue
            matched_rel = sqlite_map.get(game.id.lower())
            if not matched_rel:
                hay = f'{game.id} {game.name} {game.name_ar or ""} {game.name_en or ""}'.lower()
                for keys, rel in GAME_KEYWORD_RULES:
                    if any(_has_token(hay, k) for k in keys) and (media_root / rel).exists():
                        matched_rel = rel
                        break
            if matched_rel:
                self.stdout.write(f'[GAME] {game.id} ({game.name}) -> {matched_rel}')
                if not dry_run:
                    game.icon_path = matched_rel
                    game.save(update_fields=['icon_path'])
                game_updated += 1

        if not dry_run and (cat_updated or game_updated):
            bump_catalog_version()

        prefix = '[DRY-RUN] ' if dry_run else ''
        self.stdout.write(self.style.SUCCESS(
            f'{prefix}Restored icons: {cat_updated} categories, {game_updated} games.'
        ))
