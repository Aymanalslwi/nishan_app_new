import os
import django
from django.db import connection

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import SupportTicket, SupportMessage

with connection.schema_editor() as schema_editor:
    try:
        schema_editor.create_model(SupportTicket)
        print("SupportTicket table created.")
    except Exception as e:
        print(f"Error creating SupportTicket: {e}")

    try:
        schema_editor.create_model(SupportMessage)
        print("SupportMessage table created.")
    except Exception as e:
        print(f"Error creating SupportMessage: {e}")
