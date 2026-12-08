import urllib.request

skills_test = [
    # Skill icons patterns
    "https://www.freefiremania.com.br/images/skills/4801.png",
    "https://www.freefiremania.com.br/images/skills/1803.png",
    "https://www.freefiremania.com.br/images/habilidades/4801.png",
    "https://www.freefiremania.com.br/images/habilidades/1803.png",
    "https://www.freefiremania.com.br/images/itens/4801.png",
    "https://www.freefiremania.com.br/images/itens/skill_4801.png",
    "https://www.freefiremania.com.br/images/itens/Icon_skill_4801.png",
    "https://www.freefiremania.com.br/images/itens/Icon_skill_1803.png",
    "https://www.freefiremania.com.br/images/itens/Icon_face_K.png",
    # Character heads / avatars for skills
    "https://www.freefiremania.com.br/images/personagens/tatsuya.png",
    "https://www.freefiremania.com.br/images/personagens/hayato.png",
    "https://www.freefiremania.com.br/images/personagens/kelly.png",
    "https://www.freefiremania.com.br/images/personagens/sonia.png",
    "https://www.freefiremania.com.br/images/personagens/alok.png",
    "https://www.freefiremania.com.br/images/itens/Icon_face_tatsuya.png",
    "https://www.freefiremania.com.br/images/itens/Icon_face_hayato.png",
    "https://www.freefiremania.com.br/images/itens/Icon_face_alok.png",
    # Garena FF official CDN
    "https://dl.dir.freefiremobile.com/common/web_event/official2.ff.garena.all/img/characters/tatsuya.png",
    "https://ff-itmes-api.vercel.app/?item_id=Icon_face_tatsuya",
]

for u in skills_test:
    try:
        req = urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"})
        with urllib.request.urlopen(req, timeout=3) as r:
            print(f"OK [{r.status}] {u}")
    except Exception:
        pass
