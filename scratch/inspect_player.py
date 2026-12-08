import json

with open('scratch/player_1533256573.json', 'r', encoding='utf-8') as f:
    d = json.load(f)

print("Player:", d.get('nickname'))
print("ID:", d.get('uid'))
print("Level:", d.get('level'))
print("BR Rank:", d.get('br_rank_title'))
print("Likes:", d.get('likes'))
print("Created:", d.get('created_at'))
print("Last Login:", d.get('last_login'))
print("Squad Stats:", d.get('stats', {}).get('squad'))
print("Skills:", [(s.get('character'), s.get('is_active')) for s in d.get('skills', [])])
print("Passes:", d.get('passes', {}).get('booyah_owned'), "BP owned,", d.get('passes', {}).get('elite_owned'), "EP owned")
