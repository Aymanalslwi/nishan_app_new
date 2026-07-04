import os, re, sys
sys.stdout.reconfigure(encoding='utf-8')
arabic_re = re.compile(r'[\u0600-\u06FF]+')
for root, dirs, files in os.walk('lib'):
    for f in files:
        if f.endswith('.dart'):
            path = os.path.join(root, f)
            try:
                with open(path, 'r', encoding='utf-8') as fp:
                    for i, line in enumerate(fp):
                        if arabic_re.search(line):
                            # skip if the arabic string is clearly in a comment
                            if '//' in line and line.find('//') < line.find(arabic_re.search(line).group()):
                                continue
                            if '///' in line:
                                continue
                            if '*' in line:
                                continue
                            print(f"{path}:{i+1}:{line.strip()}")
            except: pass
