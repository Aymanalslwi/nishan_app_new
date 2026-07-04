import os
import re

base_path = 'backend/dashboard/templates/dashboard/'
with open(os.path.join(base_path, 'index.html'), 'r', encoding='utf-8') as f:
    content = f.read()

def create_page(tab_regex, title, json_var, output_filename):
    match = re.search(f'(<!-- ====.*{tab_regex}.*?==== -->[\\s\\S]*?)(?=<!-- ====|$)', content, re.IGNORECASE)
    if match:
        tab_content = match.group(1)
        # Remove the <template x-if="tab === '...'"> and </template> wrap if exists
        tab_content = re.sub(r'<template x-if="tab === \'[a-zA-Z_]+\'">', '', tab_content)
        tab_content = re.sub(r'</template>', '', tab_content)
        # Remove x-show="tab === ..." if it exists
        tab_content = re.sub(r'x-show="tab === \'[a-zA-Z_]+\'"', '', tab_content)
        # Remove x-cloak
        tab_content = tab_content.replace('x-cloak', '')
        
        page_html = f"""{{% extends 'dashboard/base.html' %}}

{{% block title %}}{title} - Nishan Admin{{% endblock %}}

{{% block content %}}
<div x-data="dashboardStore()" class="space-y-6 relative min-h-[calc(100vh-8rem)]">
    <!-- Glowing background blobs -->
    <div class="absolute top-10 left-10 w-96 h-96 bg-primary/10 rounded-full blur-3xl pointer-events-none -z-10"></div>
    <div class="absolute bottom-20 right-20 w-80 h-80 bg-secondary/15 rounded-full blur-3xl pointer-events-none -z-10"></div>

    <!-- Embedded DB Data as JSON -->
    <script id="{json_var}-data" type="application/json">{{{{ {json_var}_json|safe }}}}</script>

    {tab_content.strip()}
</div>
{{% endblock %}}
"""
        with open(os.path.join(base_path, output_filename), 'w', encoding='utf-8') as f:
            f.write(page_html)
        print(f"Created {output_filename}")
        return match.group(1)
    return None

u_content = create_page('TAB 2: USERS', 'المستخدمين', 'users', 'users.html')
t_content = create_page('TAB 3: TRANSACTIONS', 'الطلبات', 'transactions', 'transactions.html')
s_content = create_page('TAB 4: SETTINGS', 'الإعدادات', 'settings', 'settings.html')
n_content = create_page('TAB 7: NOTIFICATIONS', 'الإشعارات', 'notifications', 'notifications.html')

# Now strip them from index.html
if u_content: content = content.replace(u_content, '')
if t_content: content = content.replace(t_content, '')
if s_content: content = content.replace(s_content, '')
if n_content: content = content.replace(n_content, '')

# Also remove the json script tags from index.html since they are no longer needed there
content = re.sub(r'<script id="(users|transactions|settings|notifications)-data".*?</script>\n?', '', content)

with open(os.path.join(base_path, 'index.html'), 'w', encoding='utf-8') as f:
    f.write(content)
print("Updated index.html")
