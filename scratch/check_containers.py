with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

import re

# Find open divs before standalonePassesCard
idx_pass = text.find('standalonePassesCard')
chunk = text[:idx_pass]

# Find all divs with their ids/classes
stack = []
for m in re.finditer(r'(<div\b[^>]*>)|(</div>)', chunk):
    if m.group(1):
        tag = m.group(1)
        # extract id or class
        m_id = re.search(r'id=["\']([^"\']+)["\']', tag)
        m_cls = re.search(r'class=["\']([^"\']+)["\']', tag)
        name = f"id={m_id.group(1)}" if m_id else (f"class={m_cls.group(1)}" if m_cls else "div")
        stack.append(name)
    else:
        if stack:
            stack.pop()

print("Stack wrapping standalonePassesCard:", stack)

# Check after standaloneWishlistCard
idx_wish = text.find('standaloneWishlistCard')
chunk2 = text[:idx_wish]
stack2 = []
for m in re.finditer(r'(<div\b[^>]*>)|(</div>)', chunk2):
    if m.group(1):
        tag = m.group(1)
        m_id = re.search(r'id=["\']([^"\']+)["\']', tag)
        m_cls = re.search(r'class=["\']([^"\']+)["\']', tag)
        name = f"id={m_id.group(1)}" if m_id else (f"class={m_cls.group(1)}" if m_cls else "div")
        stack2.append(name)
    else:
        if stack2:
            stack2.pop()

print("Stack wrapping standaloneWishlistCard:", stack2)

# Check AI evaluation section
for m in re.finditer(r'generateComprehensiveReport|aiRoastText|aiAnalysisText|aiReportText|intel-ai', text):
    print("AI JS/HTML match:", m.group(0), "at pos", m.start())
