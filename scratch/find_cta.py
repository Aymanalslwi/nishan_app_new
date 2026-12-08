path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

idx_cta = text.find('جاهز لشحن هذا')
print("CTA position:", idx_cta)
if idx_cta != -1:
    print(text[idx_cta-300:idx_cta+50])
