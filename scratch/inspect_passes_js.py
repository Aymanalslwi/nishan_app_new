with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

pos = text.find('// 7. Passes & History')
print(text[pos+1800:pos+3500])
