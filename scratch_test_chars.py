import urllib.request

chars = [
    "tatsuya", "hayato", "kelly", "alok", "chrono", "dimitri",
    "wukong", "sonia", "homer", "orion", "k", "moco", "maxim",
    "kenta", "iris", "luna", "suzy", "ignis", "ryden", "kairos",
    "kassie", "lila", "luqueta", "laura", "wolfrahh", "jota",
    "leon", "thiva", "d-bee", "maro", "clu", "rafael", "antonio",
    "caroline", "paloma", "kla", "nikita", "olivia", "ford", "andrew",
    "steffie", "kapella", "notora", "alvaro", "otho", "nairi",
    "shirou", "santino"
]

base = "https://www.freefiremania.com.br/images/personagens/"
for c in chars:
    url = f"{base}{c}.png"
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"})
        with urllib.request.urlopen(req, timeout=2) as r:
            print(f"OK: {c}")
    except Exception:
        # print(f"FAIL: {c}")
        pass
