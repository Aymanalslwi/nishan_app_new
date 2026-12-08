with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

idx_layer5 = text.find('LAYER 5')
idx_body = text.find('</body>')
chunk = text[idx_layer5:idx_body]

import re
# Find all top-level sections or headers in this chunk
for m in re.finditer(r'<!--\s*([^-]+)\s*-->', chunk):
    comment = m.group(1).strip()
    if any(k in comment for k in ['Promo', 'Banner', 'LAYER', 'Footer', 'script', 'Card']):
        print(f"Comment at pos {m.start() + idx_layer5}: {comment}")

# Check unclosed divs at </body>
stack = []
for m in re.finditer(r'(<div\b[^>]*>)|(</div>)', text[:idx_body]):
    if m.group(1):
        stack.append(m.group(1))
    else:
        if stack:
            stack.pop()

print("Unclosed divs at </body>:", len(stack))
for t in stack:
    print("  ", t[:80])
