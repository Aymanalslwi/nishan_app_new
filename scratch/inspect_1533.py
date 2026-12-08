import sys, os, json
sys.path.insert(0, os.path.abspath('backend'))
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
import django; django.setup()
from api.services.free_fire_check_service import FreeFireCheckService

res = FreeFireCheckService.lookup_player('1533256573', '')
print('Status:', res.get('status'))
print('Nickname:', res.get('nickname'))
print('Region:', res.get('region'))
print('Keys in res:', list(res.keys()) if res else None)
