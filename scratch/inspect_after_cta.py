with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

idx_cta = text.find('recharge-cta-banner')
idx_footer = text.find('Footer')
print("--- After recharge-cta-banner to Footer ---")
print(text[idx_cta:idx_footer])
