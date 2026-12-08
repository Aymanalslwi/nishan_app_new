with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

import re
idx_pass = text.find('standalonePassesCard')
idx_body = text.find('<body')
chunk = text[idx_body:idx_pass]

stack = []
for m in re.finditer(r'(<div\b[^>]*>)|(</div>)', chunk):
    if m.group(1):
        stack.append((m.group(1), m.start()))
    else:
        if stack:
            stack.pop()

print(f"Total unclosed divs between <body> and standalonePassesCard: {len(stack)}")
for tag, pos in stack:
    print(f"Pos {pos + idx_body}: {tag[:100]}")
