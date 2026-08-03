import urllib.request
try:
    url = "https://nishan-app-new.onrender.com/media/categories/cat_games.png"
    code = urllib.request.urlopen(url).getcode()
    print(f"URL: {url} - Status: {code}")
except Exception as e:
    print(f"Error: {e}")
