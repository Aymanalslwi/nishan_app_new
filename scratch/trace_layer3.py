with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

import re
idx_pass = text.find('standalonePassesCard')

# Let's find the profile card before this
idx_layer3 = text.rfind('LAYER 3', 0, idx_pass)
print("LAYER 3 pos:", idx_layer3)
chunk = text[idx_layer3:idx_pass]

# Print tag balance in chunk
opens = [m.group(0) for m in re.finditer(r'<div\b[^>]*>', chunk)]
closes = [m.group(0) for m in re.finditer(r'</div>', chunk)]
print(f"Opens in Layer 3 chunk: {len(opens)}, Closes: {len(closes)}, Diff: {len(opens) - len(closes)}")

# Show unclosed opening tags in this chunk:
stack = []
for m in re.finditer(r'(<div\b[^>]*>)|(</div>)', chunk):
    if m.group(1):
        tag = m.group(1)
        stack.append(tag)
    else:
        if stack:
            stack.pop()

print("Unclosed tags inside Layer 3 before standalonePassesCard:")
for t in stack:
    print("  ", t[:80])
