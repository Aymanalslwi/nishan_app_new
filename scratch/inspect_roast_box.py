path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

idx = text.find('نسخ التقرير للمشاركة')
print(text[idx:idx+800])
