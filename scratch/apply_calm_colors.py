import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Update :root
new_root = """        :root {
            /* Sleek Dark Obsidian Palette - Calm, Elegant, Eye-friendly */
            --bg-base: #060b19;
            --bg-card: #0b152d;
            --bg-card-secondary: #0f1c3d;
            --bg-card-border: rgba(255, 255, 255, 0.08);
            --bg-input: #081226;
            --border-subtle: rgba(255, 255, 255, 0.1);
            --gold-primary: #f59e0b;
            --gold-dark: #d97706;
            --gold-glow: rgba(245, 158, 11, 0.25);
            --fire-orange: #f97316;
            --fire-red: #ef4444;
            --cyan-glow: #06b6d4;
            --purple-glow: #8b5cf6;
            --text-heading: #f8fafc;
            --text-body: #e2e8f0;
            --text-muted: #94a3b8;
            --text-main: #f8fafc;
            --accent-green: #10b981;
            --accent-blue: #3b82f6;
            --danger: #ef4444;
            --card-shadow: 0 10px 25px -5px rgba(0, 0, 0, 0.5), 0 8px 10px -6px rgba(0, 0, 0, 0.5);
            --btn-shadow: 0 4px 14px 0 rgba(245, 158, 11, 0.35);
            --radius-sm: 8px;
            --radius-md: 14px;
            --radius-lg: 20px;
            --border-radius-md: 14px;
            --border-radius-lg: 20px;
        }"""

content = re.sub(r':root\s*\{[^}]*\}', new_root.strip(), content, count=1)

# 2. Update .ai-hub-card HTML to be sleek, calm, and readable
old_ai_card_pattern = re.compile(
    r'<div class="ai-hub-card" id="aiRoastBox".*?<!-- Comprehensive AI Review Hub -->.*?'
    r'<div class="ai-hub-card"[^>]*>.*?</div>\s*</div>\s*</div>',
    re.DOTALL
)

# Let's locate the ai-hub-card directly
ai_card_start = content.find('<div class="ai-hub-card"')
if ai_card_start != -1:
    # find where this div ends
    # It has closing tags
    ai_hub_end = content.find('<!-- Account Header / Banner & Avatar -->', ai_card_start)
    if ai_hub_end == -1:
        # fallback search
        ai_hub_end = content.find('<div class="profile-card"', ai_card_start)
    
    if ai_hub_end != -1:
        ai_hub_chunk = content[ai_card_start:ai_hub_end]
        print(f"Found AI Hub chunk, length: {len(ai_hub_chunk)}")
        
        new_ai_hub_html = """<div class="ai-hub-card" id="aiRoastBox" style="background: linear-gradient(135deg, #0e1c3b 0%, #15264f 100%); padding: 22px 24px; border-radius: var(--border-radius-lg); box-shadow: var(--card-shadow); border: 1px solid rgba(245, 158, 11, 0.25); margin-bottom: 24px; position: relative; overflow: hidden;">
                        <div style="position: absolute; top: -15px; right: -15px; font-size: 80px; opacity: 0.05; transform: rotate(15deg); pointer-events: none;">🤖</div>
                        <div class="ai-hub-header" style="display: flex; align-items: center; gap: 14px; margin-bottom: 16px; border-bottom: 1px solid rgba(255, 255, 255, 0.08); padding-bottom: 14px;">
                            <div style="font-size: 26px; background: rgba(245, 158, 11, 0.15); border: 1px solid rgba(245, 158, 11, 0.4); border-radius: 12px; padding: 6px 12px;">🧠</div>
                            <div>
                                <h3 style="margin: 0; color: #fbbf24; font-size: 18px; font-weight: 800;">التحليل الشامل بالذكاء الاصطناعي</h3>
                                <div style="font-size: 13px; color: #94a3b8; margin-top: 2px;">تقرير موحد يقرأ كافة تفاصيل وإحصائيات الحساب</div>
                            </div>
                        </div>
                        <div id="aiRoastText" style="font-size: 15px; line-height: 1.85; color: #e2e8f0; font-weight: 500;">
                            جاري استخراج التقييم الشامل للحساب بواسطة الذكاء الاصطناعي...
                        </div>
                        <div class="account-status-badge" id="aiStatusNoteWrap" style="display: none; margin-top: 16px; font-size: 13px; color: #fecaca; background: rgba(239, 68, 68, 0.15); padding: 10px 16px; border-radius: 10px; border: 1px solid rgba(239, 68, 68, 0.3);">
                            <span>⚠️ </span><span id="aiStatusNoteText" style="font-weight: 600;"></span>
                        </div>
                        
                        <div style="margin-top: 18px; display: flex; justify-content: flex-end;">
                             <button type="button" class="btn-share-vip" onclick="copyVipBragText()" style="background: #059669; border: none; padding: 9px 18px; border-radius: 10px; color: white; font-weight: 700; cursor: pointer; display: flex; gap: 8px; align-items: center; box-shadow: 0 4px 12px rgba(5, 150, 105, 0.3); transition: all 0.2s;">
                                <span>📋</span>
                                <span>نسخ التقرير للمشاركة</span>
                            </button>
                        </div>
                    </div>
                """
        content = content[:ai_card_start] + new_ai_hub_html + content[ai_hub_end:]
        print("Updated AI Hub card successfully!")

with open(path, 'w', encoding='utf-8') as out:
    out.write(content)
print("File updated with calm, elegant color palette.")
