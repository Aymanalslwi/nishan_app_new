path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

p_seasons = text.find('id="panel_seasons"')
p_guild = text.find('id="panel_guild"')
print(text[p_seasons-50:p_guild])
