import urllib.request
import json
url = "https://res.cloudinary.com/rz8yukod/image/upload/v1/media/categories/cat_games.png"
req = urllib.request.Request(url, method='HEAD')
try:
    with urllib.request.urlopen(req) as response:
        result = {"status": response.status}
except urllib.error.HTTPError as e:
    result = {"status": e.code}
except Exception as e:
    result = {"status": 0, "error": str(e)}

with open('cloud_head.json', 'w') as f:
    json.dump(result, f)
