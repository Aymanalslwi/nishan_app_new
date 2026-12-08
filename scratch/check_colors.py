import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

root_match = re.search(r':root\s*\{[^}]*\}', text)
if root_match:
    print("CURRENT :ROOT:")
    print(root_match.group(0))

idx = text.find('ai-hub-card')
if idx != -1:
    print("\nCURRENT AI HUB CARD HTML:")
    print(text[idx-30:idx+450])
