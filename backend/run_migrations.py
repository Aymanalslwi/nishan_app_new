import os
import django
from django.core.management import call_command

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "core.settings")
django.setup()

print("Making migrations...")
call_command("makemigrations")
print("Migrating...")
call_command("migrate")
print("Done!")
