import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import Game, Package, Category

def run():
    print("Updating Categories...")
    cats = list(Category.objects.order_by('id'))
    for i, cat in enumerate(cats, 1):
        Category.objects.filter(id=cat.id).update(sort_order=i)
    print(f"Updated {len(cats)} Categories.")

    print("Updating Games...")
    games = list(Game.objects.order_by('created_at'))
    for i, game in enumerate(games, 1):
        Game.objects.filter(id=game.id).update(sort_order=i)
    print(f"Updated {len(games)} Games.")

    print("Updating Packages...")
    pkg_count = 0
    for game in games:
        pkgs = list(Package.objects.filter(game=game).order_by('id'))
        for i, pkg in enumerate(pkgs, 1):
            Package.objects.filter(id=pkg.id).update(sort_order=i)
            pkg_count += 1
    print(f"Updated {pkg_count} Packages.")

if __name__ == "__main__":
    run()
