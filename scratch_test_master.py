import urllib.request

ranks_to_test = [
    "br/M1-280x280.png", "cs/M1-280x280.png",
    "br/GM1-280x280.png", "cs/GM1-280x280.png",
    "br/C1-280x280.png", "cs/C1-280x280.png",
    "br/E1-280x280.png", "cs/E1-280x280.png",
    "br/Mestre-280x280.png", "cs/Mestre-280x280.png",
    "br/Desafiante-280x280.png", "cs/Desafiante-280x280.png",
    "br/Grandmaster-280x280.png", "cs/Grandmaster-280x280.png",
    "br/Master-280x280.png", "cs/Master-280x280.png",
    "br/B1-280x280.png", "br/S1-280x280.png", "br/G1-280x280.png",
    "cs/H1-280x280.png",
]

base = "https://www.freefiremania.com.br/images/patentes/"
for path in ranks_to_test:
    url = base + path
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"})
        with urllib.request.urlopen(req, timeout=2) as r:
            print(f"OK [{r.status}] {path}")
    except Exception:
        pass
