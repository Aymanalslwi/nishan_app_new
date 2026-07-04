import os
import django
import shutil
import re

# 1. Setup Django environment
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import Game, Package

def backup_database():
    db_path = 'db.sqlite3'
    backup_path = 'db.sqlite3.bak_translate'
    if os.path.exists(db_path):
        shutil.copy2(db_path, backup_path)
        print(f"✅ Created a database backup at: {backup_path}")
    else:
        print("⚠️ db.sqlite3 not found in current directory!")

def translate_game_name(text):
    text_clean = text.strip()
    
    # Exact mappings first
    EXACT_MAPPINGS = {
        "8 Ball Pool": "8 بيل بول",
        "أهلاً (Ahlan)": "أهلاً",
        "Azar": "أزار",
        "بي إن سبورت (beIN SPORTS)": "بي إن سبورت",
        "BIGO Live": "بيجو لايف",
        "Chamet": "شاميت",
        "Call of Duty Mobile": "كول أوف ديوتي موبايل",
        "Free Fire": "فري فاير",
        "Google Play": "جوجل بلاي",
        "Hago": "هاجو",
        "ايمو (imo)": "ايمو",
        "Apple iTunes": "آيتونز",
        "جواكر (Jawaker)": "جواكر",
        "Likee": "لايكي",
        "لودو ستار (Ludo STAR)": "لودو ستار",
        "ميداس باي (Midasbuy)": "ميداس باي",
        "Mobile Legends": "موبايل ليجندز",
        "Netflix": "نتفليكس",
        "Microsoft Office": "مايكروسوفت أوفيس",
        "PlayStation": "بلايستيشن",
        "PUBG Mobile": "ببجي موبايل",
        "Razer Gold": "رايزر جولد",
        "Roblox": "روبلوكس",
        "سانجو (Sango)": "سانجو",
        "شاهد (Shahid VIP)": "شاهد VIP",
        "شي إن (SHEIN)": "شي إن",
        "سبيستون غو (Spacetoon Go)": "سبيستون غو",
        "بطاقات سوا (STC)": "سوا (STC)",
        "TikTok": "تيك توك",
        "UpLive": "أب لايف",
        "Windows 10/11": "ويندوز 10/11",
        "Xbox": "إكس بوكس",
        "Yalla Ludo": "يلا لودو",
        "يوهو (YoHo)": "يوهو",
        "Tada Chat": "تادا شات",
        "boom beach": "بوم بيتش",
        "Roblox Gift Card USD": "بطاقة هدايا روبلوكس بالدولار",
        "Bigo Live": "بيجو لايف",
        "Genshin Impact crystal": "مجوهرات قينشن امباكت",
        "Shein Gift Card": "بطاقة هدايا شي إن",
        "Crunchyroll Premium subscription": "اشتراك كرانشي رول بريميوم",
        "Tango live Cards": "بطاقات تانجو لايف",
        "YOYO Coins": "عملات يويو",
        "FORTNITE V-BUCKS CARD": "بطاقة في-بكس فورتنايت",
        "Jawaker": "جواكر",
        "MICO LIVE": "ميكو لايف",
        "IMO LIVE": "ايمو لايف",
        "Shahid VIP": "شاهد VIP",
        "Play Staion Network - USA": "بلايستيشن أمريكي",
        "Minecraft": "ماين كرافت",
        "TikTok Coins": "عملات تيك توك",
        "Free Fire [ Garena  ] Pin": "بطاقة فري فاير (غارينا)",
        "Ahlan Chat": "شات أهلاً",
        "Hay Day diamonds": "جواهر هاي داي",
        "Kafu Chat": "شات كفو",
        "Hay Day coins": "عملات هاي داي",
        "NOVA IPTV": "نوفا IPTV",
        "Toptop": "توب توب",
        "Revenge of Sultans": "انتقام السلاطين",
        "Beela Chat Coins": "عملات بيلا شات",
        "Netflix Membership [Turkey]": "اشتراك نتفليكس (تركي)",
        "YoHo Coins": "عملات يوهو",
        "Noon Gift Card": "بطاقة هدايا نون",
        "TalkTalk Coins": "عملات توك توك",
        "Yalla Live Gold": "ذهب يلا لايف",
        "Steam Gift Card": "بطاقة هدايا ستيم",
        "Soul Chill": "سول تشيل",
        "NETFLIX GIFT CARD": "بطاقة هدايا نتفليكس",
        "Games Offers": "عروض الألعاب",
        "Sawa": "سوا",
        "POPPO LIVE": "بوبو لايف",
        "PARTY STAR": "بارتي ستار",
        "Age of Legends": "عصر الأساطير",
        "HABBY CHAT": "هابي شات",
        "hoby": "هوبي",
        "BINMO CHAT": "بينمو شات",
        "LAMA CHAT": "لاما شات",
        "AZAL LIVE": "أزال لايف",
        "OOHLA CHAT": "أوهلا شات",
        "StarMaker": "ستار ميكر",
        "BoBo Chat": "بوبو شات",
        "YOBI CHAT": "يوبي شات",
        "MIGO": "ميجو",
        "KIYO LIVE": "كيو لايف",
        "LightChat": "لايت شات",
        "XENA LIVE": "زينا لايف",
        "Hiya Chat": "هيا شات",
        "Amazon": "أمازون",
        "Lami -Chat": "لامي شات",
        "PlayPlayStation®Store (UAE)": "بلايستيشن ستور (إماراتي)",
        "Fancy Live": "فانسي لايف",
        "HIYOO CHAT": "هيو شات",
        "Spacetoon Go": "سبيستون غو",
        "Yango Play Subscription [ KSA / UAE]": "اشتراك يانغو بلاي (السعودية / الإمارات)",
        "WAHO CHAT": "واهو شات",
        "COCCO LIVE": "كوكو لايف",
        "WEGO LIVE": "ويجو لايف",
        "Olamet-Chat": "أولاميت شات",
        "4FUN CHAT": "فور فان شات",
        "LIGO LIVE": "ليجو لايف",
        "Watch it": "وتش إت",
        "Farlight 84": "فارلايت 84",
        "Itunes Gift Card - KSA": "بطاقة آيتونز (سعودي)",
        "Itunes Gift Card - UAE": "بطاقة آيتونز (إماراتي)",
        "Honey Jar": "هوني جار",
        "AYOME CHAT": "أيوما شات",
        "Xbox - USA": "إكس بوكس (أمريكي)",
        "Xbox - KSA": "إكس بوكس (سعودي)",
        "Telegram Premium Gift": "هدية تيليجرام بريميوم",
        "Woohoo Chat": "ووهو شات",
        "Habi": "هابي",
        "Blood Strike Golds & Pass [MENA]": "ذهاب وتمريرة بلود سترايك (الشرق الأوسط)",
        "Yaahlan": "يا أهلاً",
        "Haki - Chat": "هاكي شات",
        "SUGO": "سوجو",
        "Salam Chat": "شات سلام",
        "Saba": "سبأ",
        "SuperLive- Live & Chat": "سوبر لايف",
        "Nimo TV Diamonds": "مجوهرات نيمو تي في",
        "Tami Chat": "تامي شات",
        "Wyak Chat - Diamonds": "مجوهرات وياك شات",
        "Kwai Diamonds": "مجوهرات كواي",
        "MeYo Chat": "ميو شات",
        "Bein Sports Renew": "تجديد بي إن سبورت",
        "AMAR CHAT": "عمار شات",
        "DIMO CHAT": "ديمو شات",
        "Layla": "ليلى",
        "Huawei Appgallery": "هواوي أب غاليري",
        "NABD LIVE": "نبض لايف",
        "Windows License": "رخصة ويندوز",
        "Google Play - KSA": "جوجل بلاي (سعودي)",
        "HAWA CHAT": "حواء شات",
        "Top War: Battle Game": "توب وور",
        "STC Mobile : Sawa": "اس تي سي سوا",
        "Majlis": "مجلس",
        "HIGO LIVE": "هيجو لايف",
        "WASLA CHAT": "وصلة شات",
        "Aywa - KSA": "أيوا (سعودي)",
        "JUNKO CHAT": "جونكو شات",
        "Mobily Cards - Saudi": "بطاقات موبايلي (سعودي)",
        "WAKI STAR": "واكي ستار",
        "Nida Harb 3: Champions' strife": "نداء الحرب 3",
        "Saada Chat": "شات سعادة",
        "Hi Party": "هاي بارتي",
        "Halo Star": "هالو ستار",
        "Evony: The King's Return": "ايفوني: عودة الملك",
        "Sodfa Chat  Topup": "شحن صدفة شات",
        "Hami Party": "حامي بارتي",
        "Saya - Likee": "سايا - لايكي",
        "POTA LIVE": "بوتا لايف",
        "Hopi Star": "هوبي ستار",
        "Noor Play": "نور بلاي",
        "Delta Force Global Top Up": "شحن دلتا فورس العالمي",
        "WAAW CHAT": "واو شات",
        "UP FUN": "أب فان",
        "Yami Star": "يامي ستار",
        "Blood Strike Global": "بلود سترايك العالمي",
        "عربي Hapi": "هابي عربي",
        "YOOY Chat": "يوي شات",
        "YAYYA": "يايا",
        "Kaspersky": "كاسبرسكي",
        "OUR TALK": "أور توك",
        "Tayyb Chat": "طيب شات",
        "4Party": "فور بارتي",
        "So Match": "سو ماتش",
        "Taka Chat": "تاكا شات",
        "Whiteout Survival": "وايت آوت سرفايفل",
        "Honor of Kings": "أونر أوف كينجز",
        "SoulStar": "سول ستار",
        "Karak chat": "كرك شات",
        "YOKI CHAT": "يوكي شات",
        "ROKA LIVE": "روكا لايف",
        "DIKA LIVE": "ديكا لايف",
        "Nawa Live": "نوى لايف",
        "LeeSki": "لي سكي",
        "ASHA LIVE": "عائشة لايف",
        "FOFO CHAT": "فوفو شات",
        "Sama Chat": "سما شات",
        "TOKI": "توكي",
        "Shabab": "شباب",
        "ZAFFA LIVE": "زفة لايف",
        "MIKOO CHAT": "ميكو شات",
        "NAHKI LIVE": "نحكي لايف",
        "Rooh chat": "شات روح",
        "Free Fire Direct": "شحن فري فاير مباشر",
        "Pubg Mobile Direct": "شحن ببجي موبايل مباشر",
        "iTunes US": "آيتونز أمريكي",
        "Razer Global": "رايزر جولد عالمي",
        "Google Play KSA": "جوجل بلاي سعودي",
        "Netflix Membership": "اشتراك نتفليكس",
    }
    
    if text_clean in EXACT_MAPPINGS:
        return EXACT_MAPPINGS[text_clean]
        
    # Split and translate word by word dynamically
    WORD_MAPPINGS = {
        "free": "فري", "fire": "فاير", "direct": "مباشر", "topup": "شحن",
        "top": "توب", "up": "أب", "pubg": "ببجي", "mobile": "موبايل",
        "razer": "رايزر", "gold": "جولد", "itunes": "آيتونز", "gplay": "جوجل بلاي",
        "net": "نت", "netflix": "نتفليكس", "sports": "سبورت", "bein": "بي إن",
        "membership": "عضوية", "renew": "تجديد", "subscription": "اشتراك",
        "vip": "VIP", "us": "أمريكي", "usa": "أمريكي", "global": "عالمي",
        "ksa": "سعودي", "uae": "إماراتي", "turkey": "تركي", "tr": "تركي",
        "tada": "تادا", "chat": "شات", "boom": "بوم", "beach": "بيتش", "roblox": "روبلوكس",
        "gift": "هدايا", "card": "بطاقة", "cards": "بطاقات", "usd": "دولار", "bigo": "بيجو",
        "live": "لايف", "genshin": "قينشن", "impact": "امباكت", "crystal": "كريستال",
        "crystals": "كريستالات", "shein": "شي إن", "crunchyroll": "كرانشي رول",
        "premium": "بريميوم", "tango": "تانجو", "yoyo": "يويو",
        "coins": "عملات", "fortnite": "فورتنايت", "v-bucks": "في-بكس", "mico": "ميكو",
        "imo": "ايمو", "playstation": "بلايستيشن", "play": "بلاي", "station": "ستيشن",
        "network": "نتورك", "ahlan": "أهلاً", "hay": "هاي", "day": "داي",
        "diamonds": "مجوهرات", "kafu": "كفو", "nova": "نوفا", "iptv": "IPTV", "toptop": "توب توب",
        "revenge": "انتقام", "sultans": "السلاطين", "beela": "بيلا",
        "yoho": "يوهو", "noon": "نون", "talktalk": "توك توك", "yalla": "يلا", 
        "steam": "ستيم", "soul": "سول", "chill": "تشيل", "offers": "عروض", "games": "ألعاب",
        "sawa": "سوا", "poppo": "بوبو", "party": "بارتي", "star": "ستار", "legends": "الأساطير",
        "age": "عصر", "habby": "هابي", "hoby": "هوبي", "hobi": "هوبي", "binmo": "بينمو",
        "lama": "لاما", "azal": "أزال", "oohla": "أوهلا", "starmaker": "ستار ميكر",
        "bobo": "بوبو", "yobi": "يوبي", "migo": "ميجو", "mikoo": "ميكو", "kiyo": "كيو",
        "lightchat": "لايت شات", "light": "لايت", "xena": "زينا", "hiya": "هيا", "hiyoo": "هيو",
        "amazon": "أمازون", "lami": "لامي", "fancy": "فانسي", "spacetoon": "سبيستون",
        "yango": "يانغو", "waho": "واهو", "cocco": "كوكو", "wego": "ويجو", "olamet": "أولاميت",
        "4fun": "فور فان", "ligo": "ليجو", "watch": "وتش", "it": "إت", "farlight": "فارلايت",
        "honey": "هوني", "jar": "جار", "ayome": "أيوما", "xbox": "إكس بوكس",
        "telegram": "تيليجرام", "woohoo": "ووهو", "habi": "هابي", "blood": "بلود",
        "strike": "سترايك", "yaahlan": "يا أهلاً", "haki": "هاكي", "sugo": "سوجو",
        "salam": "سلام", "saba": "سبأ", "superlive": "سوبر لايف", "nimo": "نيمو",
        "tv": "تي في", "tami": "تامي", "wyak": "وياك", "kwai": "كواي", "meyo": "ميو",
        "bein": "بي إن", "sports": "سبورت", "amar": "عمار", "dimo": "ديمو",
        "layla": "ليلى", "huawei": "هواوي", "appgallery": "أب غاليري", "nabd": "نبض",
        "windows": "ويندوز", "license": "رخصة", "hawa": "حواء", "top": "توب",
        "war": "وور", "stc": "اس تي سي", "mobile": "موبايل", "sawa": "سوا", "majlis": "مجلس",
        "higo": "هيجو", "wasla": "وصلة", "aywa": "أيوا", "junko": "جونكو", "mobily": "موبايلي",
        "waki": "واكي", "nida": "نداء", "harb": "الحرب", "champions": "أبطال", "saada": "سعادة",
        "halo": "هالو", "evony": "ايفوني", "sodfa": "صدفة", "hami": "حامي", "saya": "سايا",
        "pota": "بوتا", "hopi": "هوبي", "noor": "نور", "delta": "دلتا", "force": "فورس",
        "waaw": "واو", "up": "أب", "fun": "فان", "yami": "يامي", "kaspersky": "كاسبرسكي",
        "our": "أور", "talk": "توك", "tayyb": "طيب", "somatch": "سو ماتش", "taka": "تاكا",
        "whiteout": "وايت آوت", "survival": "سرفايفل", "honor": "أونر", "kings": "ملوك",
        "soulstar": "سول ستار", "karak": "كرك", "yoki": "يوكي", "roka": "روكا", "dika": "ديكا",
        "nawa": "نوى", "leeski": "لي سكي", "asha": "عائشة", "fofo": "فوفو", "sama": "سما",
        "toki": "توكي", "shabab": "شباب", "zaffa": "زفة", "nahki": "نحكي", "rooh": "روح",
    }
    
    words = re.findall(r'[a-zA-Z0-9&®\'-]+', text_clean)
    if not words:
        return text_clean
        
    translated_words = []
    prefix_words = []
    suffix_words = []
    
    for w in words:
        w_lower = w.lower()
        if w_lower in WORD_MAPPINGS:
            ar_w = WORD_MAPPINGS[w_lower]
            if w_lower in ["coins", "diamonds", "gold", "crystals", "crystal", "v-bucks", "tokens", "pass", "golds"]:
                prefix_words.append(ar_w)
            elif w_lower in ["card", "cards", "gift", "subscription", "membership", "license", "renew", "voucher"]:
                prefix_words.append(ar_w)
            elif w_lower in ["ksa", "usa", "uae", "turkey", "global", "turkey", "mena"]:
                suffix_words.append(ar_w)
            else:
                translated_words.append(ar_w)
        else:
            translated_words.append(w)
            
    final_ar_words = []
    if "هدايا" in prefix_words and "بطاقة" in prefix_words:
        final_ar_words.append("بطاقة هدايا")
        prefix_words.remove("هدايا")
        prefix_words.remove("بطاقة")
        
    final_ar_words.extend(prefix_words)
    final_ar_words.extend(translated_words)
    
    if suffix_words:
        final_ar_words.append(f"({ ' / '.join(suffix_words) })")
        
    return ' '.join(final_ar_words)

def clean_and_translate_package(pkg):
    name_raw = pkg.name
    game_id = pkg.game_id
    
    # 1. Extract all numbers from the name
    numbers = re.findall(r'[\d,]+', name_raw)
    amount = numbers[0] if numbers else ""
    
    # Contextual override based on game_id
    if game_id == 'ff':
        if amount:
            return f"{amount} جوهرة", f"{amount} Diamonds"
        return "شحن مجوهرات فري فاير", "Free Fire Diamonds Topup"
        
    if game_id == 'pubg' or game_id == 'midasbuy':
        if amount:
            return f"{amount} شدة (UC)", f"{amount} UC"
        return "شحن شدات ببجي", "PUBG Mobile UC Topup"
        
    if game_id == 'cod':
        if amount:
            return f"{amount} CP", f"{amount} CP"
        return "شحن كول أوف ديوتي", "Call of Duty CP Topup"
        
    if game_id == 'roblox':
        if amount:
            return f"{amount} روبوكس (Robux)", f"{amount} Robux"
        return "بطاقة روبلوكس", "Roblox Gift Card"
        
    # General translations based on key units in the raw name
    name_lower = name_raw.lower()
    
    if "$" in name_raw or "usd" in name_lower or "بطاقة" in name_lower or "gift card" in name_lower:
        game_name_ar = translate_game_name(pkg.game.name)
        if amount:
            return f"بطاقة {game_name_ar} بقيمة {amount}$", f"${amount} {pkg.game.name} Card"
        return f"بطاقة {game_name_ar}", f"{pkg.game.name} Gift Card"
        
    unit_mappings = [
        ("diamonds", "جوهرة", "Diamonds"),
        ("diamond", "جوهرة", "Diamond"),
        ("johera", "جوهرة", "Diamonds"),
        ("جوهرة", "جوهرة", "Diamonds"),
        ("جواهر", "جوهرة", "Diamonds"),
        ("ماسة", "ماسة", "Diamonds"),
        ("ماس", "ماسة", "Diamonds"),
        ("عملة", "عملة", "Coins"),
        ("عملات", "عملة", "Coins"),
        ("coins", "عملة", "Coins"),
        ("coin", "عملة", "Coin"),
        ("uc", "شدة (UC)", "UC"),
        ("cp", "CP", "CP"),
        ("robux", "روبوكس", "Robux"),
        ("tokens", "توكنز", "Tokens"),
        ("token", "توكنز", "Token"),
        ("ucoin", "يوكوين", "Ucoin"),
        ("cash", "كاش", "Cash"),
        ("gold", "ذهب", "Gold"),
        ("v-bucks", "في-بكس", "V-Bucks"),
        ("crystal", "كريستال", "Crystal"),
        ("crystals", "كريستال", "Crystals"),
        ("points", "نقطة", "Points"),
    ]
    
    for en_key, ar_unit, en_unit in unit_mappings:
        if en_key in name_lower:
            if amount:
                return f"{amount} {ar_unit}", f"{amount} {en_unit}"
            
    if "month" in name_lower or "شهر" in name_lower:
        vip_str = " VIP" if "vip" in name_lower else ""
        if amount:
            return f"اشتراك {amount} شهر{vip_str}", f"{amount} Month{vip_str} Subscription"
        return f"اشتراك شهر{vip_str}", f"1 Month{vip_str} Subscription"
        
    if "win" in name_lower or "تفعيل" in name_lower or "key" in name_lower or "license" in name_lower:
        game_name_ar = translate_game_name(pkg.game.name)
        if "10" in name_raw:
            return f"تفعيل {game_name_ar} 10", f"{pkg.game.name} 10 Activation Key"
        if "11" in name_raw:
            return f"تفعيل {game_name_ar} 11", f"{pkg.game.name} 11 Activation Key"
        if "2021" in name_raw:
            return f"تفعيل {game_name_ar} 2021", f"{pkg.game.name} 2021 Activation Key"
        return f"كود تفعيل {game_name_ar}", f"{pkg.game.name} Activation Key"

    return translate_game_name(name_raw), name_raw

def run_activation_and_translation():
    print("🚀 Starting Games and Packages activation & translation script...")
    
    # Enable all Games (Programs)
    games_count = Game.objects.all().count()
    Game.objects.all().update(is_active=True)
    print(f"✅ Activated all games/apps in the database (Total: {games_count})")
    
    # Enable all Packages
    pkgs_count = Package.objects.all().count()
    Package.objects.all().update(is_active=True)
    print(f"✅ Activated all packages in the database (Total: {pkgs_count})")
    
    NOTE_TRANSLATIONS = {
        "عبر الـ id": ("Via Player ID", "عبر معرف اللاعب"),
        "عبر الـ ID": ("Via Player ID", "عبر معرف اللاعب"),
        "شحن مباشر": ("Direct Topup", "شحن مباشر"),
        "كود": ("Redeem Code", "كود رقمي"),
        "حساب عالمي": ("Global Account", "حساب عالمي"),
        "كود شحن": ("Voucher Code", "كود شحن"),
        "كود استرداد": ("Redeem Code", "كود استرداد"),
        "كود خصم/شحن": ("Promo/Voucher Code", "كود خصم/شحن"),
        "كود تفعيل": ("Activation Code", "كود تفعيل"),
        "تفعيل فوري": ("Instant Activation", "تفعيل فوري"),
        "كود أصلي": ("Genuine Activation Key", "كود أصلي"),
        "كود مدى الحياة": ("Lifetime Key", "كود مدى الحياة"),
        "مباشر": ("Direct Topup", "شحن مباشر"),
    }

    # 1. Translate Games
    print("\n--- Translating Games ---")
    for game in Game.objects.all():
        name_raw = game.name
        ar_name = translate_game_name(name_raw)
        
        # En name mapping
        en_name = name_raw
        
        game.name_en = en_name
        game.name_ar = ar_name
        game.save()
        print(f"🎮 Translated game: '{name_raw}' -> EN: '{en_name}' | AR: '{ar_name}'")

    # 2. Translate Packages
    print("\n--- Translating Packages ---")
    translated_packages_count = 0
    for pkg in Package.objects.all():
        ar_name, en_name = clean_and_translate_package(pkg)

        pkg.name_ar = ar_name
        pkg.name_en = en_name

        # Translate note
        note_raw = pkg.note
        if note_raw:
            note_clean = note_raw.strip()
            if note_clean in NOTE_TRANSLATIONS:
                en_note, ar_note = NOTE_TRANSLATIONS[note_clean]
                pkg.note_en = en_note
                pkg.note_ar = ar_note
            else:
                pkg.note_en = translate_game_name(note_clean)
                pkg.note_ar = translate_game_name(note_clean)
        else:
            pkg.note_en = None
            pkg.note_ar = None

        pkg.save()
        translated_packages_count += 1

    print(f"✅ Translated all packages in the database (Total: {translated_packages_count})")
    print("🎉 All operations completed successfully!")

if __name__ == "__main__":
    backup_database()
    run_activation_and_translation()
