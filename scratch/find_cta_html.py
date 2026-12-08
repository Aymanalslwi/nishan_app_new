with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

pos = text.find('<div class="recharge-cta-banner"')
print(text[pos+800:pos+1800])
