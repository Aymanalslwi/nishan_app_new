with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

pos = text.find('id="aiRoastText"')
start = text.rfind('<div class="ai-roast-card"', 0, pos)
if start == -1:
    start = text.rfind('<div class="profile-card"', 0, pos)
print("AI Card HTML snippet:")
print(text[start:pos+600])
