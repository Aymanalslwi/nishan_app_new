with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

import re
print("standalonePassesCard pos:", text.find('standalonePassesCard'))
print("standaloneWishlistCard pos:", text.find('standaloneWishlistCard'))
print("</body> pos:", text.find('</body>'))
print("</html> pos:", text.find('</html>'))

# Check which container wraps standalonePassesCard
idx_pass = text.find('standalonePassesCard')
before_pass = text[:idx_pass]
# Count open/close divs before pass
opens = before_pass.count('<div')
closes = before_pass.count('</div>')
print(f"Open divs before pass: {opens - closes}")

# Check AI report block ID
for m in re.finditer(r'تقييم الحساب|ذكاء|استخبارات', text):
    start = max(0, m.start() - 100)
    end = min(len(text), m.end() + 200)
    print("AI match context snippet:", text[start:end][:120].replace('\n', ' '))
    break

# Check if there is trailing code after </html>
after_html = text[text.find('</html>') + 7:].strip()
print("Trailing after </html> len:", len(after_html))
