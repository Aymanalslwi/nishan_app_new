with open('api/views.py', 'r', encoding='utf-8') as f:
    lines = f.readlines()
with open('api/views.py', 'w', encoding='utf-8') as f:
    f.writelines(lines[:628] + lines[798:])
