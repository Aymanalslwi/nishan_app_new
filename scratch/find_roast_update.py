with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

import re
matches = [m.start() for m in re.finditer(r'aiRoastText', text)]
for p in matches:
    print("--- around pos", p, "---")
    print(text[p-50:p+300])
