import re
import sys

def process():
    try:
        with open('backend/dashboard/templates/dashboard/index.html', 'r', encoding='utf-8') as f:
            lines = f.readlines()
        
        new_lines = []
        in_tab = False
        div_depth = 0
        
        for line in lines:
            if not in_tab and ('x-show=\"tab ===' in line or 'x-show=\'tab ===' in line):
                match = re.search(r'x-show=[\"\']tab === [\'\"]([a-zA-Z_]+)[\'\"][\"\']', line)
                if match:
                    tab_name = match.group(1)
                    if tab_name in ['overview', 'users', 'transactions', 'settings', 'promocodes', 'feedbacks', 'notifications']:
                        new_line = re.sub(r'x-show=[\"\']tab === [\'\"][a-zA-Z_]+[\'\"][\"\']', '', line)
                        new_lines.append(f'    <template x-if="tab === \'{tab_name}\'">\n')
                        new_lines.append(new_line)
                        in_tab = True
                        div_depth = line.count('<div') - line.count('</div')
                        continue
            
            if in_tab:
                div_depth += line.count('<div') - line.count('</div')
                new_lines.append(line)
                if div_depth <= 0:
                    new_lines.append('    </template>\n')
                    in_tab = False
            else:
                new_lines.append(line)
                
        with open('backend/dashboard/templates/dashboard/index.html', 'w', encoding='utf-8') as f:
            f.writelines(new_lines)
        print("Success")
    except Exception as e:
        print("Error:", e)

process()
