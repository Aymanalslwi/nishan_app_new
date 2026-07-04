import os
import django
import sys
import uuid

# Set up Django environment
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import Game

def main():
    chat_apps_data = [
        {"ar": "لايكي لايف", "en": "Likee Live"},
        {"ar": "تادا شات", "en": "Tada Chat"},
        {"ar": "بيجو لايف", "en": "Bigo Live"},
        {"ar": "بطاقات تانجو لايف", "en": "Tango live Cards"},
        {"ar": "كونزات يويو", "en": "YOYO Coins"},
        {"ar": "جواكر", "en": "Jawaker"},
        {"ar": "ميكو لايف", "en": "MICO LIVE"},
        {"ar": "ايمو لايف", "en": "IMO LIVE"},
        {"ar": "عملات تيكتوك", "en": "TikTok Coins"},
        {"ar": "اهلاً شات", "en": "Ahlan Chat"},
        {"ar": "كفو", "en": "Kafu Chat"},
        {"ar": "توب توب", "en": "Toptop"},
        {"ar": "يلا لودو", "en": "Yalla Ludo"},
        {"ar": "كوينزات بيلا شات", "en": "Beela Chat Coins"},
        {"ar": "كوينزات يوهو", "en": "YoHo Coins"},
        {"ar": "كوينزات تالك تالك", "en": "TalkTalk Coins"},
        {"ar": "يلا لايف قطع ذهبية", "en": "Yalla Live Gold"},
        {"ar": "سول شيل", "en": "Soul Chill"},
        {"ar": "سوا شات", "en": "Sawa"},
        {"ar": "بوبو لايف", "en": "POPPO LIVE"},
        {"ar": "بارتي ستار", "en": "PARTY STAR"},
        {"ar": "هابي شات [HABBY CHAT]", "en": "HABBY CHAT"},
        {"ar": "هوبي", "en": "hoby"},
        {"ar": "بينمو شات", "en": "BINMO CHAT"},
        {"ar": "لاما شات", "en": "LAMA CHAT"},
        {"ar": "ازال لايف", "en": "AZAL LIVE"},
        {"ar": "اوهلا شات", "en": "OOHLA CHAT"},
        {"ar": "ستار ميكر", "en": "StarMaker"},
        {"ar": "بوبو شات - BoBo", "en": "BoBo Chat"},
        {"ar": "يوبي شات", "en": "YOBI CHAT"},
        {"ar": "ميجو - MIGO", "en": "MIGO"},
        {"ar": "KIYO LIVE كيو لايف", "en": "KIYO LIVE"},
        {"ar": "لايت - LightChat", "en": "LightChat"},
        {"ar": "زينا لايف", "en": "XENA LIVE"},
        {"ar": "هيا شات", "en": "Hiya Chat"},
        {"ar": "لامي شات", "en": "Lami -Chat"},
        {"ar": "فانسي لايف", "en": "Fancy Live"},
        {"ar": "هيو شات", "en": "HIYOO CHAT"},
        {"ar": "واهو شات", "en": "WAHO CHAT"},
        {"ar": "كوكو لايف", "en": "COCCO LIVE"},
        {"ar": "ويجو لايف", "en": "WEGO LIVE"},
        {"ar": "اولاميت شات", "en": "Olamet-Chat"},
        {"ar": "فور فن شات", "en": "4FUN CHAT"},
        {"ar": "ليجو لايف", "en": "LIGO LIVE"},
        {"ar": "هوني جار", "en": "Honey Jar"},
        {"ar": "ايومي شات", "en": "AYOME CHAT"},
        {"ar": "اهداء تلجرام بريميوم", "en": "Telegram Premium Gift"},
        {"ar": "ووهو شات", "en": "Woohoo Chat"},
        {"ar": "هابي", "en": "Habi"},
        {"ar": "[Yaahlan] ياهلن", "en": "Yaahlan"},
        {"ar": "هاكي شات", "en": "Haki - Chat"},
        {"ar": "سوجو - SUGO", "en": "SUGO"},
        {"ar": "شحن سلام شات", "en": "Salam Chat"},
        {"ar": "صبا شات", "en": "Saba"},
        {"ar": "سوبر لايف شات", "en": "SuperLive- Live & Chat"},
        {"ar": "شحن تامي شات", "en": "Tami Chat"},
        {"ar": "وياك شات", "en": "Wyak Chat - Diamonds"},
        {"ar": "كواي", "en": "Kwai Diamonds"},
        {"ar": "MeYo - تطبيق مي يو", "en": "MeYo Chat"},
        {"ar": "عمار شات", "en": "AMAR CHAT"},
        {"ar": "ديمو شات", "en": "DIMO CHAT"},
        {"ar": "ليلى", "en": "Layla"},
        {"ar": "نبض لايف", "en": "NABD LIVE"},
        {"ar": "هوا شات", "en": "HAWA CHAT"},
        {"ar": "مجلس", "en": "Majlis"},
        {"ar": "هيجو لايف", "en": "HIGO LIVE"},
        {"ar": "وصله شات", "en": "WASLA CHAT"},
        {"ar": "جنكو شات", "en": "JUNKO CHAT"},
        {"ar": "واكي ستار", "en": "WAKI STAR"},
        {"ar": "سعاده شات", "en": "Saada Chat"},
        {"ar": "هاي بارتي", "en": "Hi Party"},
        {"ar": "هالو ستار - Halo Star", "en": "Halo Star"},
        {"ar": "صدفة شات", "en": "Sodfa Chat Topup"},
        {"ar": "هامي بارتي", "en": "Hami Party"},
        {"ar": "سايا لايكي", "en": "Saya - Likee"},
        {"ar": "بوتا لايف", "en": "POTA LIVE"},
        {"ar": "هوبي ستار", "en": "Hopi Star"},
        {"ar": "واو شات", "en": "WAAW CHAT"},
        {"ar": "اب فن ( متعه )", "en": "UP FUN"},
        {"ar": "يامي ستار", "en": "Yami Star"},
        {"ar": "عربي Hapi", "en": "Hapi Arabic"},
        {"ar": "يووي- YOOY", "en": "YOOY Chat"},
        {"ar": "شحن تطبيق YAYYA", "en": "YAYYA"},
        {"ar": "اور تالك", "en": "OUR TALK"},
        {"ar": "طيب شات [ Tayyb ]", "en": "Tayyb Chat"},
        {"ar": "فور بارتي", "en": "4Party"},
        {"ar": "سو ماتش", "en": "So Match"},
        {"ar": "تاكا شات", "en": "Taka Chat"},
        {"ar": "سول ستار", "en": "SoulStar"},
        {"ar": "كرك شات", "en": "Karak chat"},
        {"ar": "يوكي شات", "en": "YOKI CHAT"},
        {"ar": "روكا لايف", "en": "ROKA LIVE"},
        {"ar": "ديكا لايف", "en": "DIKA LIVE"},
        {"ar": "ناوا لايف", "en": "Nawa Live"},
        {"ar": "ليسكي", "en": "LeeSki"},
        {"ar": "اشا لايف", "en": "ASHA LIVE"},
        {"ar": "فوفو شات", "en": "FOFO CHAT"},
        {"ar": "سما شات", "en": "Sama Chat"},
        {"ar": "توكي - TOKI", "en": "TOKI"},
        {"ar": "شباب شات", "en": "Shabab"},
        {"ar": "زافا لايف", "en": "ZAFFA LIVE"},
        {"ar": "ميكوو شات", "en": "MIKOO CHAT"},
        {"ar": "نحكي لايف", "en": "NAHKI LIVE"},
        {"ar": "روح شات", "en": "Rooh Chat"}
    ]

    count = 0
    for data in chat_apps_data:
        # Generate a safe, consistent ID based on the english name
        safe_id = data["en"].lower().replace(" ", "_").replace("-", "").replace("&", "and").replace("[", "").replace("]", "")
        safe_id = "".join([c for c in safe_id if c.isalnum() or c == '_'])
        
        # Ensure it's unique by checking if it exists and creating it
        game, created = Game.objects.get_or_create(
            id=safe_id,
            defaults={
                'name': data["ar"],
                'name_ar': data["ar"],
                'name_en': data["en"],
                'category': None, # Add directly to home screen
            }
        )
        
        if created:
            print(f"➕ تم إضافة: {data['ar']} / {data['en']} (بالشاشة الرئيسية)")
            count += 1
        else:
            print(f"⚠️ موجود مسبقاً: {data['ar']}")

    print(f"\n🎉 تمت العملية بنجاح! تم إضافة {count} برنامج دردشة.")

if __name__ == '__main__':
    main()
