import json
import os

input_file = os.path.join(os.path.dirname(__file__), 'datadump.json')
output_file = os.path.join(os.path.dirname(__file__), 'clean_dump.json')

# Try reading as utf-8 first, then utf-16
try:
    with open(input_file, 'r', encoding='utf-8') as f:
        data = json.load(f)
except UnicodeError:
    with open(input_file, 'r', encoding='utf-16') as f:
        data = json.load(f)

# Keep only essential models
allowed_models = [
    'api.category',
    'api.game',
    'api.package',
    'api.promotion',
    'api.gameinputtype'
]

clean_data = [item for item in data if item.get('model') in allowed_models]

with open(output_file, 'w', encoding='utf-8') as f:
    json.dump(clean_data, f, indent=2)

print(f"Filtered {len(data)} records down to {len(clean_data)} essential records.")
