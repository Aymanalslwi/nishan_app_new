import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import Game, Package

with open('inspect_output.txt', 'w', encoding='utf-8') as f:
    f.write("=== GAMES ===\n")
    for g in Game.objects.all():
        f.write(f"ID: {g.id} | Name: {g.name} | Active: {g.is_active}\n")
        f.write(f"  Name Ar: {g.name_ar} | Name En: {g.name_en}\n")
        
    f.write("\n=== PACKAGES ===\n")
    for p in Package.objects.all()[:100]: # show first 100 packages
        f.write(f"ID: {p.id} | Game: {p.game.name} | Name: {p.name} | Active: {p.is_active}\n")
        f.write(f"  Name Ar: {p.name_ar} | Name En: {p.name_en} | Note: {p.note} | Note Ar: {p.note_ar} | Note En: {p.note_en}\n")
