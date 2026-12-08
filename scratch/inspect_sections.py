with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    for i, line in enumerate(f, 1):
        if 2230 <= i <= 2976:
            s = line.strip()
            if s.startswith('<!--') or 'id=' in s or '<h1' in s or '<h2' in s or '<h3' in s:
                print(f'{i}: {s[:90]}')
