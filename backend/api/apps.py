from django.apps import AppConfig


class ApiConfig(AppConfig):
    default_auto_field = 'django.db.models.BigAutoField'
    name = 'api'

    def ready(self):
        # Only start background tasks if we are not in management commands like migrate/makemigrations
        import sys
        if 'runserver' in sys.argv or 'gunicorn' in sys.argv or 'mod_wsgi' in sys.argv or not any(cmd in sys.argv for cmd in ['migrate', 'makemigrations', 'collectstatic']):
            try:
                from .services.background_tasks import start_background_tasks
                start_background_tasks()
            except Exception:
                pass
