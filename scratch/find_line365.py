import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    lines = f.readlines()

script_start = 0
for idx, line in enumerate(lines):
    if '<script' in line:
        script_start = idx
        break

target_idx = script_start + 365
print(f"Script starts at line {script_start+1}")
print(f"Target line is ~{target_idx+1}")
for i in range(max(0, target_idx - 15), min(len(lines), target_idx + 15)):
    print(f"{i+1}: {lines[i]}", end='')
