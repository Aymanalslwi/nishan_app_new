with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    for i, line in enumerate(f, 1):
        for w in ['رسمي', 'الرسمية', 'رسمية']:
            if w in line:
                print(f'{i}: {line.strip()[:100]}')
                break
