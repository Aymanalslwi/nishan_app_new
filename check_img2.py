import urllib.request
import json
url = "https://nishan-app-new.onrender.com/media/categories/cat_games.png"
try:
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
    response = urllib.request.urlopen(req)
    result = {"status": response.getcode(), "length": len(response.read())}
except urllib.error.HTTPError as e:
    result = {"status": e.code, "error": str(e)}
except Exception as e:
    result = {"status": 0, "error": str(e)}

with open('img_status.json', 'w') as f:
    json.dump(result, f)
