import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    html = f.read()

# Replace lines 3423 to 3507 in free_fire_check.html
# Find the exact block
old_block_regex = re.compile(
    r'// AI Evaluation / Roast.*?'
    r'document\.getElementById\(\'resNickname\'\)',
    re.DOTALL
)

new_block = """// Comprehensive AI Review Hub
            const roastElem = document.getElementById('aiRoastText');
            if (roastElem) {
                roastElem.innerHTML = FFIntelligenceEngine.generateComprehensiveReport(data);
            }

            // Account Status Note
            const statusNoteWrap = document.getElementById('aiStatusNoteWrap');
            const statusNoteText = document.getElementById('aiStatusNoteText');
            if (statusNoteWrap && statusNoteText) {
                if (intel && intel.account_status_note) {
                    statusNoteText.innerText = intel.account_status_note;
                    statusNoteWrap.style.display = 'block';
                } else {
                    statusNoteWrap.style.display = 'none';
                }
            }

            document.getElementById('resNickname')"""

match = old_block_regex.search(html)
if match:
    print("Found old block! Length:", len(match.group(0)))
    html = old_block_regex.sub(new_block, html, count=1)
    with open(path, 'w', encoding='utf-8') as out:
        out.write(html)
    print("Successfully replaced old block!")
else:
    print("Failed to find old block!")
