import json

with open('scratch/player_1533256573.json', 'r', encoding='utf-8') as f:
    d = json.load(f)

print("Keys:", list(d.keys()))
print("Wishlist:", d.get('wishlist'))
print("Passes count:", len(d.get('passes', {})))
print("Booyah count:", len(d.get('passes', {}).get('booyah_passes', [])))
print("Elite count:", len(d.get('passes', {}).get('elite_passes', [])))
