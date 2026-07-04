import os
import re

views_path = 'backend/dashboard/views.py'
with open(views_path, 'r', encoding='utf-8') as f:
    content = f.read()

new_context = '''    context = {
        'total_sales': total_sales,
        'profit': profit,
        'success_rate': success_rate,
        'active_users': active_users,
        'new_users': new_users,
        'successful_orders': successful_orders,
        'failed_orders': failed_orders,
        'top_game': top_game,
        'recent_transactions': recent_transactions,
        'chart_labels': chart_labels,
        'chart_data': chart_data,
        'active_tab': request.GET.get('tab', 'overview'),
    }
    return render(request, 'dashboard/index.html', context)'''

# Using regex to replace from users_list = [] all the way down to return render
pattern = r'    users_list = \[\][\s\S]*?return render\(request, \'dashboard/index\.html\', context\)'
if re.search(pattern, content):
    content = re.sub(pattern, new_context, content)
    with open(views_path, 'w', encoding='utf-8') as f:
        f.write(content)
    print("Successfully cleaned up dashboard_home context")
else:
    print("Pattern not found in views.py")
