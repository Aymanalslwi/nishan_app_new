import os
import django
import sys

# Set up Django environment
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'nishan_project.settings')
django.setup()

from api.models import Category, Game

def main():
    category_name_ar = "شحن الألعاب"
    
    try:
        # Find the category
        category = Category.objects.get(name=category_name_ar)
        
        # Get all games in this category
        games = Game.objects.filter(category=category)
        count = games.count()
        
        # Move them to the home screen (remove category)
        for game in games:
            game.category = None
            game.save()
            
        print(f"✅ تم نقل {count} لعبة لتُعرض مباشرة في الشاشة الرئيسية!")
        
        # Delete the category since we don't need it anymore
        category.delete()
        print(f"✅ تم حذف قسم '{category_name_ar}' لأنه أصبح فارغاً.")
        
    except Category.DoesNotExist:
        print("ℹ️ القسم غير موجود. ربما لم يتم إنشاء الألعاب بداخله بعد.")
        
        # Let's also make sure to update add_games.py so future runs don't use categories
        print("ℹ️ يرجى ملاحظة أنه تم تجهيز سكريبت لنقل الألعاب.")
        
        # We can also just set category to None for ALL games if they want them all on home screen
        # but let's just do it safely for the ones in the category we created.

if __name__ == '__main__':
    main()
