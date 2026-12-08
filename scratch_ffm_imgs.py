import urllib.request
import re

url = "https://www.freefiremania.com.br/profile/1533256573.html"
req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"})
try:
    with urllib.request.urlopen(req, timeout=6) as r:
        html = r.read().decode('utf-8', errors='ignore')
        imgs = re.findall(r'<img[^>]+src=["\']([^"\']+)["\']', html)
        print("Images found on FreeFireMania:", len(imgs))
        for img in imgs[:30]:
            print("  ", img)
except Exception as e:
    print("Error:", e)
