import urllib.request
import re

url = 'https://www.tiktok.com/@salmanalfares0/video/7695775911639059730'
headers = {
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36'
}

req = urllib.request.Request(url, headers=headers)
try:
    with urllib.request.urlopen(req) as response:
        html = response.read().decode('utf-8', errors='ignore')
        
    titles = re.findall(r'<title>(.*?)</title>', html)
    og_desc = re.findall(r'<meta property="og:description" content="(.*?)"', html)
    meta_desc = re.findall(r'<meta name="description" content="(.*?)"', html)
    
    print("Titles:", titles)
    print("OG Desc:", og_desc)
    print("Meta Desc:", meta_desc)
    
    # Check for script json
    items = re.findall(r'"desc":"(.*?)"', html)
    print("Descs in JSON:", items[:5])
except Exception as e:
    print("Error:", e)
