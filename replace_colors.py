import os
import glob

template_dir = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard'
files = glob.glob(os.path.join(template_dir, '*.html'))

for file_path in files:
    with open(file_path, 'r', encoding='utf-8') as f:
        content = f.read()

    # Pink -> Red
    content = content.replace('pink-500', 'red-500')
    content = content.replace('pink-400', 'red-400')
    content = content.replace('pink-600', 'red-600')
    
    # Purple -> Primary
    content = content.replace('purple-500', 'primary')
    content = content.replace('purple-400', 'primary')
    content = content.replace('purple-600', 'primary')

    # Indigo -> Secondary
    content = content.replace('indigo-500', 'secondary')
    content = content.replace('indigo-400', 'secondary')
    content = content.replace('indigo-600', 'secondary')

    # Write back
    with open(file_path, 'w', encoding='utf-8') as f:
        f.write(content)

print('All files updated.')
