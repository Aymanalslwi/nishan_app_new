import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import Category, Game
import json

data = {}
for c in Category.objects.all():
    data[f"cat_{c.id}"] = str(c.image)

for g in Game.objects.all():
    data[f"game_{g.id}"] = str(g.icon_path)

with open('db_images.json', 'w', encoding='utf-8') as f:
    json.dump(data, f, ensure_ascii=False, indent=2)
