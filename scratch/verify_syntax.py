import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

print("File length:", len(content))

# Check resultContainer
rc_matches = re.findall(r'id=["\']resultContainer["\'][^>]*', content)
print("resultContainer:", rc_matches)

# Check all script tags
scripts = re.findall(r'<script\b[^>]*>(.*?)</script>', content, re.DOTALL)
print(f"Total script tags: {len(scripts)}")
for i, s in enumerate(scripts):
    ob = s.count('{')
    cb = s.count('}')
    op = s.count('(')
    cp = s.count(')')
    print(f"Script {i}: {{: {ob}, }}: {cb} (diff: {ob-cb}) | (: {op}, ): {cp} (diff: {op-cp})")

# Check for keywords user wanted removed: "الموقع الرسمي", "الغريم", 1v1 / "المواجهة"
forbidden = ["الموقع الرسمي", "الغريم", "المواجهة"]
for word in forbidden:
    count = content.count(word)
    print(f"Word '{word}' count: {count}")
    if count > 0:
        lines = [line.strip() for line in content.splitlines() if word in line]
        for l in lines[:5]:
            print(f"  -> {l}")
