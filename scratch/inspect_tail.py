path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

html_end_pos = text.find('</html>')
print("</html> position:", html_end_pos)
print("Total length:", len(text))
if html_end_pos != -1:
    after_html = text[html_end_pos + len('</html>'):]
    print(f"Characters after </html>: {len(after_html)}")
    print("Preview of content after </html>:")
    print(after_html[:500])
