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

def fix_file(filepath, import_stmt):
    full_path = os.path.join(frontend_dir, filepath)
    if not os.path.exists(full_path):
        print(f"Skipping {full_path}")
        return
        
    with open(full_path, 'r', encoding='utf-8') as f:
        content = f.read()

    # Add import if missing
    if "app_translations.dart" not in content:
        content = f"{import_stmt}\n{content}"

    # Remove all "const Text(context.tr"
    content = re.sub(r'const\s+Text\s*\(\s*context\.tr', r'Text(context.tr', content)
    content = re.sub(r'const\s+Text\s*\(\s*\n\s*context\.tr', r'Text(\n                            context.tr', content)
    
    # Remove const before [] that contains context.tr
    # Note: we just replace children: const [ -> children: [ and items: const [ -> items: [ everywhere to be safe
    content = content.replace("children: const [", "children: [")
    content = content.replace("items: const [", "items: [")

    # Remove const before context.tr
    content = re.sub(r'const\s+context\.tr', r'context.tr', content)
    
    with open(full_path, 'w', encoding='utf-8') as f:
        f.write(content)

for f in files_l1:
    fix_file(f, "import '../l10n/app_translations.dart';")

for f in files_l2:
    fix_file(f, "import '../../l10n/app_translations.dart';")

print("All files updated successfully.")
