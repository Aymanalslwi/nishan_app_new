import urllib.request

test_ranks = [
    # BR
    "https://www.freefiremania.com.br/images/patentes/br/BRBronze.png",
    "https://www.freefiremania.com.br/images/patentes/br/BRSilver.png",
    "https://www.freefiremania.com.br/images/patentes/br/BRGold.png",
    "https://www.freefiremania.com.br/images/patentes/br/BRPlatinum.png",
    "https://www.freefiremania.com.br/images/patentes/br/BRDiamond.png",
    "https://www.freefiremania.com.br/images/patentes/br/BRHeroic.png",
    "https://www.freefiremania.com.br/images/patentes/br/BRMaster.png",
    "https://www.freefiremania.com.br/images/patentes/br/BRGrandmaster.png",
    "https://www.freefiremania.com.br/images/patentes/br/BRChallenger.png",
    # CS
    "https://www.freefiremania.com.br/images/patentes/cs/CSBronze.png",
    "https://www.freefiremania.com.br/images/patentes/cs/CSSilver.png",
    "https://www.freefiremania.com.br/images/patentes/cs/CSGold.png",
    "https://www.freefiremania.com.br/images/patentes/cs/CSPlatinum.png",
    "https://www.freefiremania.com.br/images/patentes/cs/CSDiamond.png",
    "https://www.freefiremania.com.br/images/patentes/cs/CSHeroic.png",
    "https://www.freefiremania.com.br/images/patentes/cs/CSMaster.png",
    "https://www.freefiremania.com.br/images/patentes/cs/CSGrandmaster.png",
    # Other common patterns
    "https://www.freefiremania.com.br/images/patentes/br/bronze.png",
    "https://www.freefiremania.com.br/images/patentes/br/heroic.png",
    "https://www.freefiremania.com.br/images/patentes/br/master.png",
    "https://www.freefiremania.com.br/images/patentes/br/grandmaster.png",
    # Passes badges
    "https://www.freefiremania.com.br/images/passes-badges/1001000098.png",
    "https://www.freefiremania.com.br/images/passes-badges/1001000097.png",
    "https://www.freefiremania.com.br/images/passes-badges/1001000096.png",
    "https://www.freefiremania.com.br/images/passes-badges/1001000051.png",
    "https://www.freefiremania.com.br/images/passes-badges/1001000001.png",
]

for u in test_ranks:
    try:
        req = urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"})
        with urllib.request.urlopen(req, timeout=3) as r:
            print(f"OK [{r.status}] {u}")
    except Exception as e:
        # print(f"FAIL {u} -> {e}")
        pass
