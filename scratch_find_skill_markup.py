import urllib.request
import re

url = "https://www.freefiremania.com.br/profile/1533256573.html"
req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"})
try:
    with urllib.request.urlopen(req, timeout=6) as r:
        html = r.read().decode('utf-8', errors='ignore')
        # Find skill sections
        skill_matches = re.findall(r'<div[^>]*class="[^"]*skill[^"]*"[^>]*>.*?</div>', html, re.DOTALL | re.IGNORECASE)
        print("Skill divs:", len(skill_matches))
        for s in skill_matches[:5]:
            print("  DIV:", s[:200])

        # Also search for 'habilidade' or 'equiped' or 'avatar'
        matches = re.findall(r'<div[^>]*class="[^"]*(?:habilidade|equip|personag)[^"]*"[^>]*>.*?</div>', html, re.DOTALL | re.IGNORECASE)
        print("Other matches:", len(matches))
        for m in matches[:5]:
            print("  MATCH:", m[:200])
except Exception as e:
    print("Error:", e)
