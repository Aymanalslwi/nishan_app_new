with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

pos = text.rfind('legal-disclaimer-box')
print(text[pos-200:pos+500])
