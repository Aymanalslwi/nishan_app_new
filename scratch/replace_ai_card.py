import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# Let's find the start of ai-hub-card and its end
start_marker = '<div class="ai-hub-card" id="aiRoastBox"'
start_idx = content.find(start_marker)

end_marker = '<!-- Account Header / Banner & Avatar -->'
end_idx = content.find(end_marker)

if start_idx != -1 and end_idx != -1:
    chunk_to_replace = content[start_idx:end_idx]
    print(f"Found chunk from {start_idx} to {end_idx}, length: {len(chunk_to_replace)}")
    
    refined_html = """<div class="ai-hub-card" id="aiRoastBox" style="background: linear-gradient(135deg, #0d1730 0%, #122144 100%); padding: 22px 24px; border-radius: var(--border-radius-lg); box-shadow: 0 10px 30px rgba(0,0,0,0.4); border: 1px solid rgba(245, 158, 11, 0.25); margin-bottom: 24px; position: relative; overflow: hidden;">
                        <div style="position: absolute; top: -15px; right: -15px; font-size: 80px; opacity: 0.04; transform: rotate(15deg); pointer-events: none;">🤖</div>
                        <div class="ai-hub-header" style="display: flex; align-items: center; gap: 14px; margin-bottom: 16px; border-bottom: 1px solid rgba(255, 255, 255, 0.08); padding-bottom: 14px;">
                            <div style="font-size: 26px; background: rgba(245, 158, 11, 0.12); border: 1px solid rgba(245, 158, 11, 0.35); border-radius: 12px; padding: 6px 12px;">🧠</div>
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
                </div>
            """
    content = content[:start_idx] + refined_html + content[end_idx:]
    with open(path, 'w', encoding='utf-8') as out:
        out.write(content)
    print("Successfully replaced ai-hub-card with refined calm version!")
else:
    print(f"Could not locate markers: start={start_idx}, end={end_idx}")
