with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

import re
matches = [m.start() for m in re.finditer(r'\.wishlist-grid|\.wish-card', text)]
print("CSS matches:", len(matches))
for p in matches:
    print(text[p:p+300])
