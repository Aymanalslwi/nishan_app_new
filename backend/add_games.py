import os
import django
import sys

# Set up Django environment
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import Game

def main():
    games_data = [
        {"id": "pubg_mobile", "ar": "شدات ببجي موبايل", "en": "Pubg Mobile Direct Topup"},
        {"id": "free_fire", "ar": "شحن فري فاير", "en": "Free Fire Direct"},
        {"id": "mobile_legends", "ar": "شحن جواهر موبايل ليجند", "en": "Mobile Legend"},
        {"id": "pubg_new_state", "ar": "شحن شدات بوبجي نيو ستيت مباشر", "en": "Pubg New State"},
        {"id": "clash_of_clans", "ar": "شحن كلاش أوف كلانس", "en": "Clash of Clans"},
        {"id": "lords_mobile", "ar": "لوردس موبايل", "en": "Lords Mobile"},
        {"id": "brawl_stars", "ar": "براول ستارز", "en": "Brawl Stars"},
        {"id": "boom_beach", "ar": "بوم بيتش", "en": "boom beach"},
        {"id": "genshin_impact", "ar": "كرستال جنشن امباكت", "en": "Genshin Impact crystal"},
        {"id": "hay_day_diamonds", "ar": "هاي داي ( جواهر )", "en": "Hay Day diamonds"},
        {"id": "hay_day_coins", "ar": "هاي داي ( عملات )", "en": "Hay Day coins"},
        {"id": "revenge_of_sultans", "ar": "انتقام السلاطين", "en": "Revenge of Sultans"},
        {"id": "games_offers", "ar": "عروض الالعاب", "en": "Games Offers"},
        {"id": "age_of_legends", "ar": "عصر الأساطير", "en": "Age of Legends"},
        {"id": "farlight_84", "ar": "فارلايت 84", "en": "Farlight 84"},
        {"id": "blood_strike_mena", "ar": "شحن لعبه بلود ستريك - Blood Strike MAX [شرق أوسط]", "en": "Blood Strike Golds & Pass [MENA]"},
        {"id": "top_war", "ar": "توب وار : باتل جيم", "en": "Top War: Battle Game"},
        {"id": "nida_harb_3", "ar": "نداء الحرب 3: حروب الأبطال", "en": "Nida Harb 3: Champions' strife"},
        {"id": "evony", "ar": "إيفوني: عودة الملك", "en": "Evony: The King's Return"},
        {"id": "delta_force", "ar": "دلتا فورس - Delta Force", "en": "Delta Force Global Top Up"},
        {"id": "blood_strike_global", "ar": "بلود ستريك - عالمي", "en": "Blood Strike Global"},
        {"id": "whiteout_survival", "ar": "Whiteout Survival(النجاة في الصقيع)", "en": "Whiteout Survival"},
        {"id": "honor_of_kings", "ar": "أونر أوف كينغز", "en": "Honor of Kings"},
        {"id": "king_of_avalon", "ar": "ملك أفالون", "en": "king of avalon"},
    ]

    count = 0
    for data in games_data:
        game, created = Game.objects.get_or_create(
            id=data["id"],
            defaults={
                'name': data["ar"],
                'name_ar': data["ar"],
                'name_en': data["en"],
                'category': None,
            }
        )
        if created:
            print(f"➕ تم إضافة: {data['ar']} / {data['en']} (بالشاشة الرئيسية)")
            count += 1
        else:
            # If already exists, make sure it's on the home screen
            if game.category is not None:
                game.category = None
                game.save()
                print(f"🔄 تم نقل: {data['ar']} إلى الشاشة الرئيسية")
            else:
                print(f"⚠️ موجود مسبقاً: {data['ar']}")

    print(f"\n🎉 تمت العملية بنجاح!")

if __name__ == '__main__':
    main()
