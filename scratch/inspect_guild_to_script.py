path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

# Find where panel_guild ends
idx_guild = text.find('id="panel_guild"')
print("panel_guild starts at:", idx_guild)
if idx_guild != -1:
    idx_script = text.find('<script>')
    between = text[idx_guild:idx_script]
    print(f"Between panel_guild and script: {len(between)} chars")
    # print line by line
    lines = between.splitlines()
    for l in lines[:40]:
        print("  ", l)
    print("...")
    for l in lines[-30:]:
        print("  ", l)
