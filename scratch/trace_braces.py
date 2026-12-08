import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

script_match = re.search(r'<script\b[^>]*>(.*?)</script>', content, re.DOTALL)
if script_match:
    script = script_match.group(1)
    lines = script.splitlines()
    stack = []
    
    # We can trace braces line by line (ignoring comments/strings approximately)
    in_block_comment = False
    for line_idx, line in enumerate(lines, 1):
        i = 0
        in_str = None
        while i < len(line):
            ch = line[i]
            if in_block_comment:
                if ch == '*' and i + 1 < len(line) and line[i+1] == '/':
                    in_block_comment = False
                    i += 2
                    continue
                i += 1
                continue
            if in_str:
                if ch == '\\':
                    i += 2
                    continue
                if ch == in_str:
                    in_str = None
                i += 1
                continue
            
            if ch == '/' and i + 1 < len(line) and line[i+1] == '/':
                break # line comment
            if ch == '/' and i + 1 < len(line) and line[i+1] == '*':
                in_block_comment = True
                i += 2
                continue
            if ch in ('"', "'", '`'):
                in_str = ch
                i += 1
                continue
            
            if ch == '{':
                stack.append((line_idx, i, line.strip()))
            elif ch == '}':
                if not stack:
                    print(f"Extra closing brace at line {line_idx}: {line.strip()}")
                else:
                    stack.pop()
            i += 1

    if stack:
        print(f"Unclosed braces remaining: {len(stack)}")
        for l_num, col, txt in stack[-5:]:
            print(f"  Line {l_num}: {txt[:80]}")
    else:
        print("Braces matched cleanly (with string/comment parser)!")
