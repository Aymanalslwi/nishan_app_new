import os
import re

frontend_dir = r"c:\Users\user\Desktop\aps\nishan_app_new\frontend\lib"

files_l1 = [
    r"screens\auth_screen.dart",
    r"screens\home_screen.dart",
    r"screens\settings_screen.dart",
    r"widgets\points_success_dialog.dart",
    r"widgets\rocket_celebration.dart",
    r"widgets\topup_receipt_dialog.dart",
]

files_l2 = [
    r"widgets\rewards\lucky_wheel_dialog.dart",
    r"widgets\rewards\scratch_card_dialog.dart",
    r"widgets\rewards\tic_tac_toe_dialog.dart",
    r"widgets\rewards\head_soccer_dialog.dart",
    r"widgets\rewards\head_soccer_game.dart",
    r"widgets\rewards\lucky_ball_dialog.dart",
]

def add_import(filepath, import_str):
    full_path = os.path.join(frontend_dir, filepath)
    if not os.path.exists(full_path):
        return
    with open(full_path, 'r', encoding='utf-8') as f:
        content = f.read()
        
    if import_str not in content:
        # insert at the top after the first import or library statement
        lines = content.split('\n')
        for i, line in enumerate(lines):
            if line.startswith('import '):
                lines.insert(i + 1, import_str)
                break
        with open(full_path, 'w', encoding='utf-8') as f:
            f.write('\n'.join(lines))
        print(f"Added import to {filepath}")

for f in files_l1:
    add_import(f, "import '../l10n/app_translations.dart';")
for f in files_l2:
    add_import(f, "import '../../l10n/app_translations.dart';")

# Regex to remove const before things that contain context.tr
def fix_const_issues(filepath):
    full_path = os.path.join(frontend_dir, filepath)
    if not os.path.exists(full_path):
        return
    with open(full_path, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # const Text(context.tr -> Text(context.tr
    content = re.sub(r'const\s+Text\s*\(\s*context\.tr', r'Text(context.tr', content)
    # const Text(\n context.tr -> Text(\n context.tr
    content = re.sub(r'const\s+Text\s*\(\s*\n\s*context\.tr', r'Text(\n                            context.tr', content)
    
    # children: const [ -> children: [
    content = re.sub(r'children:\s*const\s*\[', r'children: [', content)
    # items: const [ -> items: [
    content = re.sub(r'items:\s*const\s*\[', r'items: [', content)
    
    # Specific fix for lucky_wheel, scratch_card, head_soccer, etc.
    # Where they might have const Text(...) that encloses a tr
    content = re.sub(r'const\s+Text\s*\(\s*context\.tr', r'Text(context.tr', content)

    # Some consts might be directly before context.tr('...')
    content = re.sub(r'const\s+context\.tr', r'context.tr', content)
    
    with open(full_path, 'w', encoding='utf-8') as f:
        f.write(content)

for f in files_l1 + files_l2:
    fix_const_issues(f)

print("Fixes applied.")
