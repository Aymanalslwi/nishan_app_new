import urllib.request
import json
url = "https://nishan-app-new.onrender.com/media/categories/cat_games.png"
req = urllib.request.Request(url, method='HEAD')
try:
    with urllib.request.urlopen(req) as response:
        result = {"status": response.status, "headers": dict(response.headers)}
except urllib.error.HTTPError as e:
    result = {"status": e.code, "reason": e.reason}
except Exception as e:
    result = {"status": 0, "error": str(e)}

with open('img_head.json', 'w') as f:
    json.dump(result, f, indent=2)
