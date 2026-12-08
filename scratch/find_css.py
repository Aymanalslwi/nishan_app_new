with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    for i, line in enumerate(f, 1):
        if '.mode-tabs-container' in line or '.stats-tabs' in line:
            print(f'{i}: {line.strip()[:80]}')
