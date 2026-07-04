import os

content = """
@admin_required
def game_add(request):
    if request.method == 'POST':
        from api.models import Game, Category
        game_id = request.POST.get('id')
        name = request.POST.get('name')
        category_id = request.POST.get('category_id')
        icon = request.FILES.get('icon')
        
        if not game_id or not name:
            return JsonResponse({'status': 'error', 'message': 'يرجى إدخال المعرف والاسم'})
            
        if Game.objects.filter(id=game_id).exists():
            return JsonResponse({'status': 'error', 'message': 'هذا المعرف موجود مسبقاً'})
            
        category = Category.objects.filter(id=category_id).first() if category_id else None
        
        game = Game(id=game_id, name=name, category=category)
        if icon:
            game.icon_path = icon
        game.save()
        
        return JsonResponse({'status': 'success', 'message': 'تم إضافة البرنامج بنجاح', 'id': game.id})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def game_edit(request, game_id):
    if request.method == 'POST':
        from api.models import Game, Category
        game = Game.objects.filter(id=game_id).first()
        if not game:
            return JsonResponse({'status': 'error', 'message': 'البرنامج غير موجود'})
            
        name = request.POST.get('name')
        category_id = request.POST.get('category_id')
        icon = request.FILES.get('icon')
        
        if name:
            game.name = name
        if category_id:
            game.category = Category.objects.filter(id=category_id).first()
            
        if icon:
            game.icon_path = icon
            
        game.save()
        return JsonResponse({'status': 'success', 'message': 'تم التعديل بنجاح'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def game_delete(request, game_id):
    if request.method == 'POST':
        from api.models import Game
        game = Game.objects.filter(id=game_id).first()
        if game:
            game.delete()
            return JsonResponse({'status': 'success', 'message': 'تم الحذف بنجاح'})
        return JsonResponse({'status': 'error', 'message': 'البرنامج غير موجود'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def package_add(request):
    if request.method == 'POST':
        from api.models import Package, Game
        game_id = request.POST.get('game_id')
        name = request.POST.get('name')
        price = request.POST.get('price')
        note = request.POST.get('note', '')
        image = request.FILES.get('image')
        
        game = Game.objects.filter(id=game_id).first()
        if not game or not name or not price:
            return JsonResponse({'status': 'error', 'message': 'بيانات غير مكتملة'})
            
        pkg = Package(game=game, name=name, price=int(price), note=note)
        if image:
            pkg.image = image
        pkg.save()
        
        return JsonResponse({'status': 'success', 'message': 'تمت إضافة الباقة بنجاح'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def package_edit(request, pkg_id):
    if request.method == 'POST':
        from api.models import Package, Game
        pkg = Package.objects.filter(id=pkg_id).first()
        if not pkg:
            return JsonResponse({'status': 'error', 'message': 'الباقة غير موجودة'})
            
        game_id = request.POST.get('game_id')
        name = request.POST.get('name')
        price = request.POST.get('price')
        note = request.POST.get('note')
        image = request.FILES.get('image')
        
        if game_id:
            game = Game.objects.filter(id=game_id).first()
            if game:
                pkg.game = game
        if name:
            pkg.name = name
        if price:
            pkg.price = int(price)
        if note is not None:
            pkg.note = note
            
        if image:
            pkg.image = image
            
        pkg.save()
        return JsonResponse({'status': 'success', 'message': 'تم تعديل الباقة بنجاح'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})

@admin_required
def package_delete(request, pkg_id):
    if request.method == 'POST':
        from api.models import Package
        pkg = Package.objects.filter(id=pkg_id).first()
        if pkg:
            pkg.delete()
            return JsonResponse({'status': 'success', 'message': 'تم الحذف بنجاح'})
        return JsonResponse({'status': 'error', 'message': 'الباقة غير موجودة'})
    return JsonResponse({'status': 'error', 'message': 'Invalid request'})
"""

path = 'c:/Users/user/Desktop/aps/nishan_app_new/backend/dashboard/views.py'
with open(path, 'a', encoding='utf-8') as f:
    f.write(content)

print("Appended to views.py successfully")
