with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

pos = text.find('// 6. Wishlist Items')
if pos == -1:
    pos = text.find('const wishGrid = document.getElementById')
print(text[pos-100:pos+1500])
