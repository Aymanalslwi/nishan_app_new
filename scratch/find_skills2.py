with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    for i, line in enumerate(f, 1):
        if 'skills' in line.lower():
            print(f'{i}: {line.strip()[:80]}')
