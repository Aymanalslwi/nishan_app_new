with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    text = f.read()

words_to_check = ['الرسمية', 'رسمي', 'رسمية']
for w in words_to_check:
    print(f'Count of "{w}":', text.count(w))
