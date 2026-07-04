with open('api/views.py', 'r', encoding='utf-8') as f:
    lines = f.readlines()

# We want to keep lines up to 601 (which is index 0 to 600)
# And we want to keep lines from 796 onwards (which is index 796 to end)
# Wait, line 601 in 1-indexed is index 600.
# Let's just find the exact indices!
start_idx = -1
end_idx = -1

for i, line in enumerate(lines):
    if line.startswith('from dashboard.models import Notification'):
        if start_idx == -1:
            start_idx = i # The first occurrence is around line 602
        else:
            end_idx = i # The second occurrence is around line 797

if start_idx != -1 and end_idx != -1:
    new_lines = lines[:start_idx] + lines[end_idx:]
    with open('api/views.py', 'w', encoding='utf-8') as f:
        f.writelines(new_lines)
    print("Fixed api/views.py successfully!")
else:
    print("Could not find the markers!")
