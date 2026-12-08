path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# The junk starts with `const hsNum = parseFloat(stats.headshot_rate || 0);` right after the first `};`
marker_start = "const hsNum = parseFloat(stats.headshot_rate || 0);"
marker_end = "// 3. ROAST TONE TOGGLE"

start_pos = content.find(marker_start)
end_pos = content.find(marker_end)

if start_pos != -1 and end_pos != -1:
    print(f"Removing leftover block from {start_pos} to {end_pos} (length: {end_pos - start_pos})")
    content = content[:start_pos] + "\n        " + content[end_pos:]
    with open(path, 'w', encoding='utf-8') as out:
        out.write(content)
    print("Successfully removed duplicate leftover engine code!")
else:
    print(f"Could not find markers: start={start_pos}, end={end_pos}")
