with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

import re
layers = [m.start() for m in re.finditer(r'LAYER\s*\d+', text)]
for idx in layers:
    print(text[idx-20:idx+60].replace('\n', ' '))
