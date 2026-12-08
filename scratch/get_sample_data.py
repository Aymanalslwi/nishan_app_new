import json
import urllib.request

url = 'https://nishan-app.site/api/free-fire-lookup/?id=2835728867&region=ME'
req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
with urllib.request.urlopen(req) as resp:
    data = json.loads(resp.read().decode())

with open('scratch/sample_player_data.json', 'w', encoding='utf-8') as f:
    json.dump(data, f, ensure_ascii=False, indent=2)

print("Saved sample player data. Keys:", list(data.keys()))
