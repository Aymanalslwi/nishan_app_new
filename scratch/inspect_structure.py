path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

rc_idx = text.find('id="resultContainer"')
script_idx = text.find('<script')
between = text[rc_idx:script_idx]
print('Length between resultContainer and script:', len(between))
print('End of between snippet (last 800 chars):')
print(between[-800:])
