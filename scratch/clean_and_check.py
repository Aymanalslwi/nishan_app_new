import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Clean up the trailing chunk after </html> or after </script></body>
# In our previous step, after </script>\n</body>\n\n</html was the misplaced passes chunk
split_idx = content.find('</html')
if split_idx != -1:
    before_html_close = content[:split_idx]
    # Check if there is </html> before
    content = before_html_close + "</html>"
    print("Cleaned trailing misplaced chunk from the end of file!")

# 2. Check if passesSection is still inside panel_seasons or if we need to retrieve it
# Let's inspect where wishlistSection is currently
wishlist_start = content.find('<!-- Wishlist Section -->')
if wishlist_start == -1:
    wishlist_start = content.find('<div id="wishlistSection"')

panel_seasons_start = content.find('id="panel_seasons"')

print("wishlist_start:", wishlist_start)
print("panel_seasons_start:", panel_seasons_start)
