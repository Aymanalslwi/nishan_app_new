with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

pos = text.rfind('const wishGrid = document.getElementById')
print(text[pos:pos+1200])
