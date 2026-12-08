with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

idx_pass = text.find('standalonePassesCard')
print("--- 1500 to 500 chars before standalonePassesCard ---")
print(text[max(0, idx_pass - 1500):idx_pass - 500])
