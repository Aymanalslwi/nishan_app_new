with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

idx_cta = text.find('CTA Banner')
print("--- 400 chars before CTA Banner to 200 chars after ---")
print(text[max(0, idx_cta - 400):idx_cta + 200])
