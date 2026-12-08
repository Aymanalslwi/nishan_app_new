path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

import re
matches = [m.start() for m in re.finditer(r'wishlistGrid', text)]
print("wishlistGrid found at indices:", matches)
for pos in matches:
    print(text[max(0, pos-100):pos+300])
