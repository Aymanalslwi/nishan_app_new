with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

pos = text.find('const FFIntelligenceEngine = {')
print(text[pos+4500:pos+8000])
