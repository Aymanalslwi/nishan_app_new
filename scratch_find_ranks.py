import urllib.request

test_urls = [
    # FreeFireMania
    "https://www.freefiremania.com.br/images/patentes/patente-bronze.png",
    "https://www.freefiremania.com.br/images/patentes/patente-prata.png",
    "https://www.freefiremania.com.br/images/patentes/patente-ouro.png",
    "https://www.freefiremania.com.br/images/patentes/patente-platina.png",
    "https://www.freefiremania.com.br/images/patentes/patente-diamante.png",
    "https://www.freefiremania.com.br/images/patentes/patente-mestre.png",
    "https://www.freefiremania.com.br/images/patentes/patente-desafiante.png",
    "https://www.freefiremania.com.br/images/patentes/bronze-1.png",
    "https://www.freefiremania.com.br/images/patentes/desafiante-1.png",
    "https://www.freefiremania.com.br/images/patentes/mestre-1.png",
    "https://www.freefiremania.com.br/images/patentes/diamante-1.png",
    # Fandom wikia
    "https://static.wikia.nocookie.net/freefire/images/e/e0/Bronze_I.png/revision/latest",
    "https://static.wikia.nocookie.net/freefire/images/7/7b/Heroic.png/revision/latest",
    "https://static.wikia.nocookie.net/freefire/images/c/c5/Grandmaster.png/revision/latest",
    "https://static.wikia.nocookie.net/freefire/images/b/b3/Master.png/revision/latest",
    "https://static.wikia.nocookie.net/freefire/images/4/4b/Diamond_I.png/revision/latest",
    # ff-itmes-api item IDs or assets
    "https://ff-itmes-api.vercel.app/?item_id=rank_heroic",
    # GitHub Free Fire assets repos
    "https://raw.githubusercontent.com/ajith-kumar-ak/free-fire-api/main/assets/ranks/heroic.png",
    "https://raw.githubusercontent.com/ajith-kumar-ak/free-fire-api/main/assets/ranks/grandmaster.png",
    "https://raw.githubusercontent.com/freefire/assets/main/ranks/heroic.png",
]

for u in test_urls:
    try:
        req = urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"})
        with urllib.request.urlopen(req, timeout=3) as r:
            print(f"FOUND: [{r.status}] {u} (type: {r.headers.get('content-type')}, len: {len(r.read())})")
    except Exception as e:
        pass
print("Done testing.")
