import os
import re

files_to_replace = {
    r"lib\widgets\rewards\lucky_wheel_dialog.dart": {
        "'عجلة الحظ'": "context.tr('lucky_wheel_title')",
        "'حدث خطأ'": "context.tr('general_error')",
        "'ربحت في عجلة الحظ!'": "context.tr('won_lucky_wheel')",
        "'حظ أوفر في المرة القادمة'": "context.tr('better_luck_next_time')",
        "'نقطة'": "context.tr('point_suffix')",
        "'لف العجلة'": "context.tr('spin_wheel_button')",
        "'1 تذكرة'": "context.tr('one_ticket_cost')"
    },
    r"lib\widgets\rewards\scratch_card_dialog.dart": {
        "'بطاقة الخدش'": "context.tr('scratch_card_title')",
        "'حدث خطأ'": "context.tr('general_error')",
        "'ربحت في بطاقة الخدش!'": "context.tr('won_scratch_card')",
        "'حظ أوفر في المرة القادمة'": "context.tr('better_luck_next_time')",
        "'نقطة'": "context.tr('point_suffix')",
        "'اخدش هنا'": "context.tr('scratch_here')",
        "'امسح البطاقة لتربح'": "context.tr('scratch_to_win')"
    },
    r"lib\widgets\rewards\tic_tac_toe_dialog.dart": {
        "'إكس أو'": "context.tr('tic_tac_toe_title')",
        "'حدث خطأ'": "context.tr('general_error')",
        "'انتصار رائع في اللعبة!'": "context.tr('won_tic_tac_toe')",
        "'تعادل! محاولة جيدة'": "context.tr('tie_tic_tac_toe')",
        "'لقد خسرت، حظاً أوفر!'": "context.tr('loss_tic_tac_toe')",
        "'نقطة'": "context.tr('point_suffix')",
        "'أنت'": "context.tr('you_player')",
        "'البوت'": "context.tr('bot_player')",
        "'يبدأ البوت باللعب...'": "context.tr('bot_starts')",
        "'دورك'": "context.tr('your_turn')",
        "'دور البوت'": "context.tr('bot_turn')",
        "'انتهت اللعبة'": "context.tr('game_over')"
    },
    r"lib\widgets\rewards\head_soccer_dialog.dart": {
        "'تحدي الأبطال'": "context.tr('head_soccer_title')",
        "'حدث خطأ في إضافة النقاط'": "context.tr('error_adding_points')",
        "'هدف تاريخي في تحدي الأبطال!'": "context.tr('won_head_soccer')",
        "'مباراة قوية وانتهت بالتعادل!'": "context.tr('tie_head_soccer')",
        "'غلبك البوت، العب مجدداً'": "context.tr('loss_head_soccer')",
        "'نقطة'": "context.tr('point_suffix')",
        "'تحدي كرة القدم'": "context.tr('head_soccer_title')",
        "'بدء التحدي'": "context.tr('start_challenge_button')",
        "'تذكرة واحدة'": "context.tr('one_ticket_cost')"
    }
}

for file_path, replacements in files_to_replace.items():
    if not os.path.exists(file_path):
        continue
        
    with open(file_path, "r", encoding="utf-8") as f:
        content = f.read()
        
    for old, new in replacements.items():
        content = content.replace(old, new)
        
    if "import '../../l10n/app_translations.dart';" not in content:
        content = content.replace("import '../../utils/app_theme.dart';", "import '../../utils/app_theme.dart';\nimport '../../l10n/app_translations.dart';")
        
    with open(file_path, "w", encoding="utf-8") as f:
        f.write(content)

print("Games translation completed.")
