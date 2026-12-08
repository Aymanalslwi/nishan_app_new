with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    for i, line in enumerate(f, 1):
        if 'skills' in line and ('document.' in line or 'getElementById' in line or 'forEach' in line or '<div' in line):
            print(f'{i}: {line.strip()[:90]}')
