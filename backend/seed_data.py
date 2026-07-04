#!/usr/bin/env python
# -*- coding: utf-8 -*-

"""
Seed data script for Nishan App - Extended Version with Smart Pricing Algorithm
Run with: python seed_data.py
"""

import os
import django
import urllib.request
from django.core.files.base import ContentFile
import math

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import User, Game, Transaction, Setting, Category, Package

def download_image(url):
    try:
        req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
        response = urllib.request.urlopen(req, timeout=10)
        return ContentFile(response.read())
    except Exception as e:
        print(f"Failed to download {url}: {e}")
        return None

def calculate_price(usd_price):
    """
    1 USD = 1000 points
    Google Commission = 15%
    App Profit Margin = 5%
    Total multiplier = 1.20
    """
    base_points = usd_price * 1000
    google_fee = base_points * 0.15
    profit = base_points * 0.05
    final_points = base_points + google_fee + profit
    # Round to nearest integer
    return int(math.ceil(final_points))

def seed_database():
    print("🌱 Starting MEGA EXTENDED database seeding with Smart Pricing...")

    print("Clearing existing Categories, Games, and Packages...")
    Transaction.objects.all().delete()
    Package.objects.all().delete()
    Game.objects.all().delete()
    Category.objects.all().delete()

    print("Creating Categories...")
    cat_mobile = Category.objects.create(name='ألعاب الجوال', sort_order=1)
    img_mobile = download_image("https://img.icons8.com/color/96/controller.png")
    if img_mobile: cat_mobile.image.save("mobile_games.png", img_mobile)
    
    cat_social = Category.objects.create(name='برامج التواصل والبث', sort_order=2)
    img_social = download_image("https://img.icons8.com/color/96/chat--v1.png")
    if img_social: cat_social.image.save("social_apps.png", img_social)
    
    cat_cards = Category.objects.create(name='بطاقات المتاجر والتسوق', sort_order=3)
    img_cards = download_image("https://img.icons8.com/color/96/gift-card.png")
    if img_cards: cat_cards.image.save("gift_cards.png", img_cards)
    
    cat_subs = Category.objects.create(name='الاشتراكات الرقمية', sort_order=4)
    img_subs = download_image("https://img.icons8.com/color/96/subscription.png")
    if img_subs: cat_subs.image.save("subs.png", img_subs)

    cat_software = Category.objects.create(name='تفعيلات البرامج', sort_order=5)
    img_software = download_image("https://img.icons8.com/color/96/windows-10.png")
    if img_software: cat_software.image.save("software.png", img_software)

    # MEGA CENTER EXTENDED GAMES AND PACKAGES with USD PRICES
    games_data = [
        # ================= MOBILE GAMES =================
        {
            'category': cat_mobile, 'id': 'pubg', 'name': 'PUBG Mobile',
            'icon': 'https://img.icons8.com/color/96/pubg.png',
            'pkgs': [
                {'name': '60 UC', 'usd_price': 0.99, 'note': 'عبر الـ ID'}, 
                {'name': '325 UC', 'usd_price': 4.99, 'note': 'عبر الـ ID'}, 
                {'name': '660 UC', 'usd_price': 9.99, 'note': 'عبر الـ ID'}, 
                {'name': '1800 UC', 'usd_price': 24.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/coin.png'
        },
        {
            'category': cat_mobile, 'id': 'ff', 'name': 'Free Fire',
            'icon': 'https://img.icons8.com/color/96/free-fire.png',
            'pkgs': [
                {'name': '100 جوهرة', 'usd_price': 0.99, 'note': 'شحن مباشر'}, 
                {'name': '310 جوهرة', 'usd_price': 2.99, 'note': 'شحن مباشر'}, 
                {'name': '520 جوهرة', 'usd_price': 4.99, 'note': 'شحن مباشر'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/diamond.png'
        },
        {
            'category': cat_mobile, 'id': 'cod', 'name': 'Call of Duty Mobile',
            'icon': 'https://img.icons8.com/color/96/call-of-duty-mobile.png',
            'pkgs': [
                {'name': '80 CP', 'usd_price': 0.99, 'note': 'عبر الـ ID'}, 
                {'name': '420 CP', 'usd_price': 4.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/coin.png'
        },
        {
            'category': cat_mobile, 'id': 'roblox', 'name': 'Roblox',
            'icon': 'https://img.icons8.com/fluency/96/roblox.png',
            'pkgs': [
                {'name': '800 Robux', 'usd_price': 9.99, 'note': 'كود'}, 
                {'name': '1700 Robux', 'usd_price': 19.99, 'note': 'كود'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/roblox.png'
        },
        {
            'category': cat_mobile, 'id': 'ml', 'name': 'Mobile Legends',
            'icon': 'https://img.icons8.com/color/96/mobile-legends.png',
            'pkgs': [
                {'name': '78 جوهرة', 'usd_price': 1.49, 'note': 'عبر الـ ID'}, 
                {'name': '156 جوهرة', 'usd_price': 2.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/diamond.png'
        },
        {
            'category': cat_mobile, 'id': 'jawaker', 'name': 'جواكر (Jawaker)',
            'icon': 'https://img.icons8.com/color/96/playing-cards.png',
            'pkgs': [
                {'name': '30,000 توكنز', 'usd_price': 0.99, 'note': 'شحن عبر الـ ID'}, 
                {'name': '150,000 توكنز', 'usd_price': 4.99, 'note': 'شحن عبر الـ ID'}, 
                {'name': '350,000 توكنز', 'usd_price': 9.99, 'note': 'شحن عبر الـ ID'}, 
                {'name': '1,000,000 توكنز', 'usd_price': 24.99, 'note': 'شحن عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/coins.png'
        },
        {
            'category': cat_mobile, 'id': 'ludostar', 'name': 'لودو ستار (Ludo STAR)',
            'icon': 'https://img.icons8.com/color/96/ludo.png',
            'pkgs': [
                {'name': '10,000 كوينز', 'usd_price': 0.99, 'note': 'عبر الـ ID'}, 
                {'name': '50,000 كوينز', 'usd_price': 4.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/coins.png'
        },
        {
            'category': cat_mobile, 'id': '8ball', 'name': '8 Ball Pool',
            'icon': 'https://img.icons8.com/color/96/8-ball.png',
            'pkgs': [
                {'name': '10 Cash', 'usd_price': 0.99, 'note': 'عبر الـ ID'}, 
                {'name': '50 Cash', 'usd_price': 4.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/banknotes.png'
        },

        # ================= SOCIAL APPS =================
        {
            'category': cat_social, 'id': 'tiktok', 'name': 'TikTok',
            'icon': 'https://img.icons8.com/fluency/96/tiktok.png',
            'pkgs': [
                {'name': '70 عملة', 'usd_price': 0.99, 'note': 'شحن فوري'}, 
                {'name': '350 عملة', 'usd_price': 4.99, 'note': 'شحن فوري'}, 
                {'name': '1400 عملة', 'usd_price': 19.99, 'note': 'شحن فوري'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/tiktok.png'
        },
        {
            'category': cat_social, 'id': 'yalla', 'name': 'Yalla Ludo',
            'icon': 'https://img.icons8.com/color/96/dice.png',
            'pkgs': [
                {'name': '50 ماسة', 'usd_price': 0.99, 'note': 'عبر الـ ID'}, 
                {'name': '250 ماسة', 'usd_price': 4.99, 'note': 'عبر الـ ID'}, 
                {'name': '500 ماسة', 'usd_price': 9.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/diamond.png'
        },
        {
            'category': cat_social, 'id': 'bigo', 'name': 'BIGO Live',
            'icon': 'https://img.icons8.com/color/96/video-call.png',
            'pkgs': [
                {'name': '42 ماسة', 'usd_price': 0.99, 'note': 'عبر الـ ID'}, 
                {'name': '297 ماسة', 'usd_price': 4.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/diamond.png'
        },
        {
            'category': cat_social, 'id': 'sango', 'name': 'سانجو (Sango)',
            'icon': 'https://img.icons8.com/color/96/s.png',
            'pkgs': [
                {'name': '100 كوينز', 'usd_price': 0.99, 'note': 'شحن فوري'}, 
                {'name': '500 كوينز', 'usd_price': 4.99, 'note': 'شحن فوري'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/coin.png'
        },
        {
            'category': cat_social, 'id': 'uplive', 'name': 'UpLive',
            'icon': 'https://img.icons8.com/color/96/u.png',
            'pkgs': [
                {'name': '42 Ucoin', 'usd_price': 0.99, 'note': 'مباشر'}, 
                {'name': '297 Ucoin', 'usd_price': 4.99, 'note': 'مباشر'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/coin.png'
        },
        {
            'category': cat_social, 'id': 'chamet', 'name': 'Chamet',
            'icon': 'https://img.icons8.com/color/96/c.png',
            'pkgs': [
                {'name': '4500 Diamonds', 'usd_price': 0.99, 'note': 'عبر الـ ID'}, 
                {'name': '9000 Diamonds', 'usd_price': 1.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/diamond.png'
        },
        {
            'category': cat_social, 'id': 'ahlan', 'name': 'أهلاً (Ahlan)',
            'icon': 'https://img.icons8.com/color/96/a.png',
            'pkgs': [
                {'name': '100 عملة', 'usd_price': 0.99, 'note': 'عبر الـ ID'}, 
                {'name': '500 عملة', 'usd_price': 4.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/coin.png'
        },
        {
            'category': cat_social, 'id': 'hago', 'name': 'Hago',
            'icon': 'https://img.icons8.com/color/96/h.png',
            'pkgs': [
                {'name': '60 Diamonds', 'usd_price': 0.99, 'note': 'مباشر'}, 
                {'name': '300 Diamonds', 'usd_price': 4.99, 'note': 'مباشر'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/diamond.png'
        },
        {
            'category': cat_social, 'id': 'likee', 'name': 'Likee',
            'icon': 'https://img.icons8.com/color/96/like--v1.png',
            'pkgs': [
                {'name': '42 Diamonds', 'usd_price': 0.99, 'note': 'عبر الـ ID'}, 
                {'name': '297 Diamonds', 'usd_price': 4.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/diamond.png'
        },
        {
            'category': cat_social, 'id': 'azar', 'name': 'Azar',
            'icon': 'https://img.icons8.com/color/96/communication.png',
            'pkgs': [
                {'name': '900 جواهر', 'usd_price': 4.99, 'note': 'عبر الـ ID'}, 
                {'name': '1900 جواهر', 'usd_price': 9.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/diamond.png'
        },
        {
            'category': cat_social, 'id': 'imo', 'name': 'ايمو (imo)',
            'icon': 'https://img.icons8.com/color/96/imo.png',
            'pkgs': [
                {'name': '42 Diamonds', 'usd_price': 0.99, 'note': 'عبر الـ ID'}, 
                {'name': '297 Diamonds', 'usd_price': 4.99, 'note': 'عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/diamond.png'
        },
        {
            'category': cat_social, 'id': 'yoho', 'name': 'يوهو (YoHo)',
            'icon': 'https://img.icons8.com/color/96/y.png',
            'pkgs': [
                {'name': '100 كوينز', 'usd_price': 0.99, 'note': 'شحن عبر الـ ID'}, 
                {'name': '500 كوينز', 'usd_price': 4.99, 'note': 'شحن عبر الـ ID'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/coin.png'
        },

        # ================= GIFT CARDS & SHOPPING =================
        {
            'category': cat_cards, 'id': 'gplay', 'name': 'Google Play',
            'icon': 'https://img.icons8.com/color/96/google-play.png',
            'pkgs': [
                {'name': '$5 بطاقة', 'usd_price': 5.00, 'note': 'كود'}, 
                {'name': '$10 بطاقة', 'usd_price': 10.00, 'note': 'كود'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/google-play.png'
        },
        {
            'category': cat_cards, 'id': 'itunes', 'name': 'Apple iTunes',
            'icon': 'https://img.icons8.com/color/96/mac-os.png',
            'pkgs': [
                {'name': '$5 بطاقة', 'usd_price': 5.00, 'note': 'كود'}, 
                {'name': '$10 بطاقة', 'usd_price': 10.00, 'note': 'كود'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/mac-os.png'
        },
        {
            'category': cat_cards, 'id': 'psn', 'name': 'PlayStation',
            'icon': 'https://img.icons8.com/color/96/playstation.png',
            'pkgs': [
                {'name': '$10 PSN', 'usd_price': 10.00, 'note': 'كود'}, 
                {'name': '$25 PSN', 'usd_price': 25.00, 'note': 'كود'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/playstation.png'
        },
        {
            'category': cat_cards, 'id': 'xbox', 'name': 'Xbox',
            'icon': 'https://img.icons8.com/color/96/xbox.png',
            'pkgs': [
                {'name': '$10 بطاقة', 'usd_price': 10.00, 'note': 'حساب عالمي'}, 
                {'name': '$25 بطاقة', 'usd_price': 25.00, 'note': 'حساب عالمي'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/xbox.png'
        },
        {
            'category': cat_cards, 'id': 'razer', 'name': 'Razer Gold',
            'icon': 'https://img.icons8.com/color/96/razer.png',
            'pkgs': [
                {'name': '$10 Razer', 'usd_price': 10.00, 'note': 'كود شحن'}, 
                {'name': '$20 Razer', 'usd_price': 20.00, 'note': 'كود شحن'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/razer.png'
        },
        {
            'category': cat_cards, 'id': 'stc', 'name': 'بطاقات سوا (STC)',
            'icon': 'https://img.icons8.com/color/96/sim-card.png',
            'pkgs': [
                {'name': 'بطاقة شحن 20', 'usd_price': 5.33, 'note': 'كود استرداد'}, 
                {'name': 'بطاقة شحن 50', 'usd_price': 13.33, 'note': 'كود استرداد'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/sim-card.png'
        },
        {
            'category': cat_cards, 'id': 'shein', 'name': 'شي إن (SHEIN)',
            'icon': 'https://img.icons8.com/color/96/shopping-bag.png',
            'pkgs': [
                {'name': 'بطاقة $50', 'usd_price': 50.00, 'note': 'كود خصم/شحن'}, 
                {'name': 'بطاقة $100', 'usd_price': 100.00, 'note': 'كود خصم/شحن'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/shopping-bag.png'
        },
        {
            'category': cat_cards, 'id': 'midasbuy', 'name': 'ميداس باي (Midasbuy)',
            'icon': 'https://img.icons8.com/color/96/shopping-bag.png',
            'pkgs': [
                {'name': 'بطاقة 60 UC', 'usd_price': 0.99, 'note': 'كود تفعيل'}, 
                {'name': 'بطاقة 325 UC', 'usd_price': 4.99, 'note': 'كود تفعيل'}, 
                {'name': 'بطاقة 660 UC', 'usd_price': 9.99, 'note': 'كود تفعيل'}
            ],
            'pkg_icon': 'https://img.icons8.com/fluency/96/coin.png'
        },

        # ================= SUBSCRIPTIONS =================
        {
            'category': cat_subs, 'id': 'netflix', 'name': 'Netflix',
            'icon': 'https://img.icons8.com/color/96/netflix.png',
            'pkgs': [
                {'name': 'اشتراك شهر', 'usd_price': 9.99, 'note': 'تفعيل فوري'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/netflix.png'
        },
        {
            'category': cat_subs, 'id': 'shahid', 'name': 'شاهد (Shahid VIP)',
            'icon': 'https://img.icons8.com/color/96/tv.png',
            'pkgs': [
                {'name': 'اشتراك شهر VIP', 'usd_price': 4.99, 'note': 'تفعيل فوري'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/tv.png'
        },
        {
            'category': cat_subs, 'id': 'spacetoon', 'name': 'سبيستون غو (Spacetoon Go)',
            'icon': 'https://img.icons8.com/color/96/rocket.png',
            'pkgs': [
                {'name': 'اشتراك شهر', 'usd_price': 3.99, 'note': 'تفعيل فوري'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/rocket.png'
        },
        {
            'category': cat_subs, 'id': 'bein', 'name': 'بي إن سبورت (beIN SPORTS)',
            'icon': 'https://img.icons8.com/color/96/football.png',
            'pkgs': [
                {'name': 'اشتراك شهر', 'usd_price': 14.99, 'note': 'تفعيل فوري'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/football.png'
        },

        # ================= SOFTWARE ACTIVATIONS =================
        {
            'category': cat_software, 'id': 'windows', 'name': 'Windows 10/11',
            'icon': 'https://img.icons8.com/color/96/windows-10.png',
            'pkgs': [
                {'name': 'تفعيل ويندوز 10 برو', 'usd_price': 15.00, 'note': 'كود أصلي'}, 
                {'name': 'تفعيل ويندوز 11 برو', 'usd_price': 20.00, 'note': 'كود أصلي'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/windows-10.png'
        },
        {
            'category': cat_software, 'id': 'office', 'name': 'Microsoft Office',
            'icon': 'https://img.icons8.com/color/96/microsoft-office-2019.png',
            'pkgs': [
                {'name': 'أوفيس 2021 برو بلس', 'usd_price': 25.00, 'note': 'كود مدى الحياة'}
            ],
            'pkg_icon': 'https://img.icons8.com/color/96/microsoft-office-2019.png'
        },
    ]

    for g_data in games_data:
        print(f"Downloading icon for {g_data['name']}...")
        game = Game.objects.create(
            id=g_data['id'],
            name=g_data['name'],
            category=g_data['category']
        )
        img = download_image(g_data['icon'])
        if img:
            game.icon_path.save(f"{game.id}.png", img)
            
        print(f"Creating packages for {g_data['name']} with Smart Pricing...")
        for p_data in g_data['pkgs']:
            final_price = calculate_price(p_data['usd_price'])
            pkg = Package.objects.create(
                game=game,
                name=p_data['name'],
                price=final_price,
                note=p_data['note']
            )
            img2 = download_image(g_data['pkg_icon'])
            if img2:
                pkg.image.save(f"{game.id}_pkg_{pkg.id}.png", img2)

        print(f"✓ Created {game.name} with {game.packages.count()} packages")

    if not User.objects.filter(username='demo_user').exists():
        demo_user = User(username='demo_user', email='demo@nishan.app')
        demo_user.set_password('demo123')
        demo_user.points = 250
        demo_user.save()
    
    if not User.objects.filter(username='admin').exists():
        admin_user = User(username='admin', email='admin@nishan.app', is_admin=True)
        admin_user.set_password('admin123')
        admin_user.points = 0
        admin_user.save()

    print("\n✅ MEGA Database seeding completed successfully with SMART PRICING!")
    print(f"   Categories: {Category.objects.count()}")
    print(f"   Games/Apps: {Game.objects.count()}")
    print(f"   Packages: {Package.objects.count()}")

if __name__ == '__main__':
    seed_database()
