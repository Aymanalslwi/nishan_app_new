import urllib.request

ranks_to_test = [
    # Bronze
    "br/BRBronze.png", "br/BRBronze1.png", "br/BRBronze2.png", "br/BRBronze3.png",
    "br/Bronze.png", "br/bronze.png", "br/B1.png", "br/B2.png", "br/B3.png",
    "cs/CSBronze.png", "cs/CSBronze1.png", "cs/B1.png", "cs/B1-280x280.png",
    # Silver
    "br/BRSilver.png", "br/BRSilver1.png", "br/Silver.png", "br/silver.png",
    "br/S1.png", "br/S2.png", "br/S3.png",
    "cs/CSSilver.png", "cs/S1.png", "cs/S1-280x280.png",
    # Gold
    "br/BRGold.png", "br/BRGold1.png", "br/Gold.png", "br/gold.png",
    "br/G1.png", "br/G2.png", "br/G3.png", "br/G4.png",
    "cs/CSGold.png", "cs/G1.png", "cs/G1-280x280.png", "cs/G2-280x280.png",
    # Platinum
    "br/BRPlatinum.png", "br/BRPlatinum1.png", "br/P1.png", "br/P1-280x280.png",
    "cs/CSPlatinum.png", "cs/P1.png", "cs/P1-280x280.png",
    # Diamond
    "br/BRDiamond.png", "br/BRDiamond1.png", "br/D1.png", "br/D1-280x280.png",
    "cs/CSDiamond.png", "cs/D1.png", "cs/D1-280x280.png",
    # Heroic
    "br/BRHeroic.png", "br/Heroic.png", "br/heroic.png", "br/H1.png", "br/H1-280x280.png", "br/Mestre.png", "br/mestre.png",
    "cs/CSHeroic.png", "cs/Heroic.png", "cs/H1.png", "cs/H1-280x280.png", "cs/Mestre.png",
    # Master
    "br/BRMaster.png", "br/Master.png", "br/master.png", "br/Elite.png", "br/elite.png",
    "cs/CSMaster.png", "cs/Master.png",
    # Grandmaster / Challenger
    "br/BRGrandmaster.png", "br/Grandmaster.png", "br/Desafiante.png", "br/desafiante.png",
    "cs/CSGrandmaster.png", "cs/Grandmaster.png", "cs/Desafiante.png",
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
