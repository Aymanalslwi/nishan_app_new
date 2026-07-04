import os
import re

frontend_dir = r"c:\Users\user\Desktop\aps\nishan_app_new\frontend\lib"

# Files needing import '../l10n/app_translations.dart';
level_1_files = [
    r"screens\auth_screen.dart",
    r"screens\home_screen.dart",
    r"screens\settings_screen.dart",
]

# Files needing import '../../l10n/app_translations.dart';
level_2_files = [
    r"widgets\rewards\lucky_wheel_dialog.dart",
    r"widgets\rewards\scratch_card_dialog.dart",
    r"widgets\rewards\tic_tac_toe_dialog.dart",
    r"widgets\rewards\head_soccer_dialog.dart",
    r"widgets\rewards\head_soccer_game.dart",
    r"widgets\rewards\lucky_ball_dialog.dart",
]

def add_import(filepath, import_stmt):
    full_path = os.path.join(frontend_dir, filepath)
    if not os.path.exists(full_path):
        print(f"Not found: {full_path}")
        return
    with open(full_path, 'r', encoding='utf-8') as f:
        content = f.read()
    if 'app_translations.dart' not in content:
        # insert after first import
        content = re.sub(r'(import .*?;)', r'\1\n' + import_stmt, content, count=1)
        with open(full_path, 'w', encoding='utf-8') as f:
            f.write(content)
        print(f"Added import to {filepath}")

for f in level_1_files:
    add_import(f, "import '../l10n/app_translations.dart';")

for f in level_2_files:
    add_import(f, "import '../../l10n/app_translations.dart';")

# Fix home_screen duplicate navAnimController
home_path = os.path.join(frontend_dir, r"screens\home_screen.dart")
with open(home_path, 'r', encoding='utf-8') as f:
    content = f.read()
content = re.sub(r'  late AnimationController _navAnimController;\n  late AnimationController _navAnimController;', r'  late AnimationController _navAnimController;', content)
with open(home_path, 'w', encoding='utf-8') as f:
    f.write(content)

# Fix settings_screen const issues
settings_path = os.path.join(frontend_dir, r"screens\settings_screen.dart")
with open(settings_path, 'r', encoding='utf-8') as f:
    content = f.read()
content = content.replace("items: const [", "items: [")
content = content.replace("child: const Text(\n                context.tr('logout'),", "child: Text(\n                context.tr('logout'),")
with open(settings_path, 'w', encoding='utf-8') as f:
    f.write(content)

# Fix topup_receipt_dialog const issues
topup_path = os.path.join(frontend_dir, r"widgets\topup_receipt_dialog.dart")
with open(topup_path, 'r', encoding='utf-8') as f:
    content = f.read()
content = content.replace("const Text(\n                            context.tr('player_id_label'),", "Text(\n                            context.tr('player_id_label'),")
content = content.replace("child: const Text(\n                          context.tr('ok_got_it_btn'),", "child: Text(\n                          context.tr('ok_got_it_btn'),")
with open(topup_path, 'w', encoding='utf-8') as f:
    f.write(content)

print("Done fixing issues.")
