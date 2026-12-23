from django.db import models
from django.contrib.auth.hashers import make_password, check_password
from datetime import datetime, date
import uuid


class User(models.Model):
    username = models.CharField(max_length=150, unique=True)
    avatar = models.ImageField(upload_to='avatars/', blank=True, null=True)
    email = models.EmailField(unique=True, blank=True, null=True)
    phone_number = models.CharField(max_length=20, blank=True, null=True)
    country = models.CharField(max_length=100, blank=True, null=True)
    is_verified = models.BooleanField(default=False)
    password_hash = models.CharField(max_length=255)
    balance = models.FloatField(default=0.0)
    points = models.IntegerField(default=0)
    tickets = models.IntegerField(default=0)
    daily_tickets_earned = models.IntegerField(default=0)
    last_ticket_reset = models.DateField(default=date.today)
    is_admin = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)
    last_login = models.DateTimeField(null=True, blank=True)
    account_id = models.CharField(max_length=15, unique=True, blank=True, null=True)
    fcm_token = models.CharField(max_length=255, blank=True, null=True, verbose_name="FCM Token")
    last_active = models.DateTimeField(null=True, blank=True, db_index=True)
    registration_source = models.CharField(max_length=20, default='Email')
    is_banned = models.BooleanField(default=False)
    banned_until = models.DateTimeField(null=True, blank=True)
    ban_reason = models.TextField(null=True, blank=True)

    def save(self, *args, **kwargs):
        if not self.account_id:
            import random
            from datetime import datetime
            now = datetime.now()
            prefix = now.strftime("%y%m") # YYMM
            while True:
                random_part = f"{random.randint(10000, 99999)}"
                candidate = f"{prefix}{random_part}"
                # Avoid circular import by using self.__class__
                if not self.__class__.objects.filter(account_id=candidate).exists():
                    self.account_id = candidate
                    break
        super().save(*args, **kwargs)

    def set_password(self, raw_password):
        self.password_hash = make_password(raw_password)

    def check_password(self, raw_password):
        return check_password(raw_password, self.password_hash)

    def __str__(self):
        return self.username


class UserLoginLog(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='login_logs')
    login_date = models.DateField(default=date.today)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('user', 'login_date')

    def __str__(self):
        return f"{self.user.username} - {self.login_date}"


class Game(models.Model):
    id = models.CharField(max_length=50, primary_key=True)
    name = models.CharField(max_length=200)
    name_ar = models.CharField(max_length=200, blank=True, null=True, verbose_name="الاسم (عربي)")
    name_en = models.CharField(max_length=200, blank=True, null=True, verbose_name="الاسم (إنجليزي)")
    icon_path = models.ImageField(upload_to='games/', blank=True, null=True)
    category = models.ForeignKey('Category', on_delete=models.SET_NULL, null=True, blank=True, related_name='games')
    
    usage_count = models.IntegerField(default=0, verbose_name="عدد مرات الاستخدام")
    sort_order = models.IntegerField(default=0, verbose_name="ترتيب العرض")
    is_active = models.BooleanField(default=False, verbose_name="نشط ويظهر في التطبيق")
    input_type = models.CharField(max_length=20, default='id', choices=[('id', 'Player ID'), ('phone', 'Phone Number'), ('email', 'Email Address'), ('none', 'Digital Card / PIN')], verbose_name="نوع المدخلات")
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['sort_order', 'id']
        verbose_name = "Program"
        verbose_name_plural = "Programs"

    def save(self, *args, **kwargs):
        is_new = self.pk is None
        
        if self.sort_order == 0 or self.sort_order == 9999:
            max_agg = Game.objects.aggregate(models.Max('sort_order'))['sort_order__max']
            self.sort_order = (max_agg or 0) + 1
            
        old_sort_order = None
        old_active = None
        if not is_new:
            try:
                old_instance = Game.objects.get(pk=self.pk)
                old_sort_order = old_instance.sort_order
                old_active = old_instance.is_active
            except Game.DoesNotExist:
                pass
                
        if old_sort_order is not None and old_sort_order != self.sort_order:
            qs = Game.objects.all()
            if self.sort_order < old_sort_order:
                qs.filter(sort_order__gte=self.sort_order, sort_order__lt=old_sort_order).update(sort_order=models.F('sort_order') + 1)
            else:
                qs.filter(sort_order__gt=old_sort_order, sort_order__lte=self.sort_order).update(sort_order=models.F('sort_order') - 1)
        elif is_new:
            Game.objects.filter(sort_order__gte=self.sort_order).update(sort_order=models.F('sort_order') + 1)
                
        super().save(*args, **kwargs)
        
        # Sync active state to packages if it has changed
        if old_active is not None and old_active != self.is_active:
            self.packages.all().update(is_active=self.is_active)

        from .cache_utils import bump_catalog_version
        bump_catalog_version()

    def delete(self, *args, **kwargs):
        from .cache_utils import bump_catalog_version
        bump_catalog_version()
        return super().delete(*args, **kwargs)

    def __str__(self):
        return self.name

    @property
    def has_discount(self):
        valid_promos = [p for p in _get_valid_promotions() if p.discount_percent > 0]
        if not valid_promos:
            return False
        pkgs = getattr(self, 'active_packages', None)
        if pkgs is None:
            pkgs = self.packages.filter(is_active=True)
        for p in pkgs:
            if p.resolved_is_on_sale and p.resolved_discount_percent > 0:
                return True
        return False


class Category(models.Model):
    name = models.CharField(max_length=200)
    name_ar = models.CharField(max_length=200, blank=True, null=True, verbose_name="الاسم (عربي)")
    name_en = models.CharField(max_length=200, blank=True, null=True, verbose_name="الاسم (إنجليزي)")
    image = models.ImageField(upload_to='categories/', blank=True, null=True)
    is_active = models.BooleanField(default=True)
    sort_order = models.IntegerField(default=0)

    class Meta:
        ordering = ['sort_order', 'id']
        verbose_name = "Category"
        verbose_name_plural = "Categories"

    def save(self, *args, **kwargs):
        is_new = self.pk is None
        
        if self.sort_order == 0 or self.sort_order == 9999:
            max_agg = Category.objects.aggregate(models.Max('sort_order'))['sort_order__max']
            self.sort_order = (max_agg or 0) + 1
            
        old_sort_order = None
        if not is_new:
            try:
                old_instance = Category.objects.get(pk=self.pk)
                old_sort_order = old_instance.sort_order
            except Category.DoesNotExist:
                pass
                
        if old_sort_order is not None and old_sort_order != self.sort_order:
            qs = Category.objects.all()
            if self.sort_order < old_sort_order:
                qs.filter(sort_order__gte=self.sort_order, sort_order__lt=old_sort_order).update(sort_order=models.F('sort_order') + 1)
            else:
                qs.filter(sort_order__gt=old_sort_order, sort_order__lte=self.sort_order).update(sort_order=models.F('sort_order') - 1)
        elif is_new:
            Category.objects.filter(sort_order__gte=self.sort_order).update(sort_order=models.F('sort_order') + 1)
                
        super().save(*args, **kwargs)
        from .cache_utils import bump_catalog_version
        bump_catalog_version()

    def delete(self, *args, **kwargs):
        from .cache_utils import bump_catalog_version
        bump_catalog_version()
        return super().delete(*args, **kwargs)

    def __str__(self):
        return self.name

    @property
    def has_discount(self):
        valid_promos = [p for p in _get_valid_promotions() if p.discount_percent > 0]
        if not valid_promos:
            return False
        for p in valid_promos:
            if p.target_type == 'all':
                return self.games.filter(is_active=True, packages__is_active=True).exists()
            if p.target_type == 'category' and any(c.id == self.id for c in p.categories.all()):
                return True
        game_ids = set()
        pkg_ids = set()
        price_ranges = []
        for p in valid_promos:
            if p.target_type == 'game':
                game_ids.update(g.id for g in p.games.all())
            elif p.target_type == 'package':
                pkg_ids.update(pkg.id for pkg in p.packages.all())
            elif p.target_type == 'price_range' and p.min_price is not None and p.max_price is not None:
                price_ranges.append((p.min_price, p.max_price))
        if game_ids and self.games.filter(is_active=True, id__in=game_ids, packages__is_active=True).exists():
            return True
        if pkg_ids and Package.objects.filter(game__category_id=self.id, game__is_active=True, is_active=True, id__in=pkg_ids).exists():
            return True
        for min_p, max_p in price_ranges:
            if Package.objects.filter(game__category_id=self.id, game__is_active=True, is_active=True, price__gte=min_p, price__lte=max_p).exists():
                return True
        return False


class Package(models.Model):
    # Each package belongs to a specific game
    game = models.ForeignKey(Game, on_delete=models.CASCADE, related_name='packages')

    name = models.CharField(max_length=100, verbose_name="اسم الباقة")
    name_ar = models.CharField(max_length=100, blank=True, null=True, verbose_name="الاسم (عربي)")
    name_en = models.CharField(max_length=100, blank=True, null=True, verbose_name="الاسم (إنجليزي)")
    price = models.IntegerField(verbose_name="السعر")
    image = models.ImageField(upload_to='packages/', blank=True, null=True, verbose_name="صورة الباقة")
    # ملاحظة قصيرة تظهر تحت اسم الباقة في التطبيق
    note = models.CharField(max_length=100, blank=True, null=True, verbose_name="ملاحظة (تظهر تحت الاسم)")
    note_ar = models.CharField(max_length=100, blank=True, null=True, verbose_name="ملاحظة (عربي)")
    note_en = models.CharField(max_length=100, blank=True, null=True, verbose_name="ملاحظة (إنجليزي)")
    sort_order = models.IntegerField(default=0, verbose_name="ترتيب العرض")
    is_active = models.BooleanField(default=False, verbose_name="نشط ويظهر في التطبيق")
    provider_service_id = models.CharField(max_length=50, blank=True, null=True, unique=True, verbose_name="معرف الخدمة في ميجا سنتر")
    discount_percent = models.IntegerField(default=0, verbose_name="نسبة الخصم %")
    is_on_sale = models.BooleanField(default=False, verbose_name="عرض خاص / تخفيض")

    class Meta:
        ordering = ['sort_order', 'id']
        verbose_name = "Package"
        verbose_name_plural = "Packages"

    def save(self, *args, **kwargs):
        is_new = self.pk is None
        
        if self.sort_order == 0 or self.sort_order == 9999:
            max_agg = Package.objects.filter(game_id=self.game_id).aggregate(models.Max('sort_order'))['sort_order__max']
            self.sort_order = (max_agg or 0) + 1
            
        old_sort_order = None
        if not is_new:
            try:
                old_instance = Package.objects.get(pk=self.pk)
                old_sort_order = old_instance.sort_order
            except Package.DoesNotExist:
                pass
                
        if old_sort_order is not None and old_sort_order != self.sort_order:
            qs = Package.objects.filter(game_id=self.game_id)
            if self.sort_order < old_sort_order:
                qs.filter(sort_order__gte=self.sort_order, sort_order__lt=old_sort_order).update(sort_order=models.F('sort_order') + 1)
            else:
                qs.filter(sort_order__gt=old_sort_order, sort_order__lte=self.sort_order).update(sort_order=models.F('sort_order') - 1)
        elif is_new:
            Package.objects.filter(game_id=self.game_id, sort_order__gte=self.sort_order).update(sort_order=models.F('sort_order') + 1)
                
        super().save(*args, **kwargs)
        from .cache_utils import bump_catalog_version
        bump_catalog_version()

    def delete(self, *args, **kwargs):
        from .cache_utils import bump_catalog_version
        bump_catalog_version()
        return super().delete(*args, **kwargs)

    def __str__(self):
        try:
            return f"{self.name} - {self.game.name}"
        except Exception:
            return self.name

    @property
    def resolved_promotion(self):
        if hasattr(self, '_resolved_promotion_cache'):
            return self._resolved_promotion_cache
            
        try:
            valid_promos = _get_valid_promotions()
                
            # 1. Package level
            for promo in valid_promos:
                if promo.target_type == 'package':
                    if self.id in [pkg.id for pkg in promo.packages.all()]:
                        self._resolved_promotion_cache = promo
                        return promo
                        
            # 2. Game level
            for promo in valid_promos:
                if promo.target_type == 'game':
                    if self.game_id in [g.id for g in promo.games.all()]:
                        self._resolved_promotion_cache = promo
                        return promo
                        
            # 3. Category level
            if self.game and self.game.category_id:
                for promo in valid_promos:
                    if promo.target_type == 'category':
                        if self.game.category_id in [c.id for c in promo.categories.all()]:
                            self._resolved_promotion_cache = promo
                            return promo
                            
            # 4. Price Range level
            for promo in valid_promos:
                if promo.target_type == 'price_range':
                    min_p = promo.min_price
                    max_p = promo.max_price
                    if min_p is not None and max_p is not None:
                        if min_p <= self.price <= max_p:
                            self._resolved_promotion_cache = promo
                            return promo
                            
            # 5. Global level
            for promo in valid_promos:
                if promo.target_type == 'all':
                    self._resolved_promotion_cache = promo
                    return promo
        except Exception:
            pass
            
        self._resolved_promotion_cache = None
        return None

    @property
    def resolved_is_on_sale(self):
        return self.resolved_promotion is not None

    @property
    def resolved_discount_percent(self):
        promo = self.resolved_promotion
        if promo:
            return promo.discount_percent
        return 0

    @property
    def resolved_discount_price(self):
        pct = self.resolved_discount_percent
        if self.resolved_is_on_sale and pct > 0:
            return int(round(self.price * (1.0 - pct / 100.0)))
        return self.price

    @property
    def discount_price(self):
        # Retain for backward compatibility in backend code
        return self.resolved_discount_price


class Transaction(models.Model):
    STATUS_CHOICES = [
        ('Pending', 'Pending'),
        ('Completed', 'Completed'),
        ('Failed', 'Failed'),
    ]

    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='transactions')
    game = models.ForeignKey(Game, on_delete=models.CASCADE, related_name='transactions')
    player_identifier = models.CharField(max_length=200, blank=True)
    amount = models.IntegerField()
    package_name = models.CharField(max_length=200, blank=True, null=True)
    applied_promotion = models.ForeignKey('Promotion', null=True, blank=True, on_delete=models.SET_NULL, related_name='transactions')
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='Pending', db_index=True)
    provider_response = models.TextField(blank=True)
    delivery_code = models.TextField(blank=True, null=True, verbose_name="كود التفعيل / ملاحظة")
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"{self.user.username} - {self.game.name} - {self.status}"


class AdView(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='ad_views')
    viewed_at = models.DateField(default=date.today, db_index=True)
    ad_type = models.CharField(max_length=20, default='Rewarded', db_index=True)

    def __str__(self):
        return f"{self.user.username} - {self.viewed_at}"


class Setting(models.Model):
    key = models.CharField(max_length=100, primary_key=True)
    value = models.TextField()

    def save(self, *args, **kwargs):
        super().save(*args, **kwargs)
        from .cache_utils import bump_config_version
        bump_config_version()

    def delete(self, *args, **kwargs):
        from .cache_utils import bump_config_version
        bump_config_version()
        return super().delete(*args, **kwargs)

    def __str__(self):
        return f"{self.key}: {self.value}"


class DailyRewardProgress(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='daily_rewards')
    date = models.DateField(default=date.today)

    # Tier 1: Starter (Direct Ads) - Max 15 pts (5 ads * 3)
    tier_1_count = models.IntegerField(default=0)

    # Tier 2: Wheel - Max 20 pts
    tier_2_points = models.IntegerField(default=0)

    # Tier 3: Scratch - Max 25 pts
    tier_3_points = models.IntegerField(default=0)

    # Tier 4: Arena A - Max 30 pts
    tier_4_points = models.IntegerField(default=0)

    # Tier 5: Arena B - Max 35 pts
    tier_5_points = models.IntegerField(default=0)

    class Meta:
        unique_together = ('user', 'date')
        verbose_name = "تقدم الجوائز اليومي"
        verbose_name_plural = "تقدم الجوائز اليومي"

    def __str__(self):
        return f"{self.user.username} - {self.date}"


class OTPVerification(models.Model):
    email = models.EmailField(unique=True, null=True, blank=True)
    code = models.CharField(max_length=6)
    created_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"{self.email} - {self.code}"

class PointLedger(models.Model):
    SOURCE_CHOICES = [
        ('Purchase', 'شراء باقة'),
        ('Ad', 'مشاهدة إعلان'),
        ('DailyReward', 'مكافأة يومية'),
        ('Admin', 'إضافة من الإدارة'),
        ('AppInstall', 'تثبيت تطبيق'),
        ('Game', 'لعب لعبة'),
        ('Transfer', 'تحويل'),
        ('Other', 'أخرى'),
    ]

    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='point_ledgers')
    amount = models.IntegerField(verbose_name="مقدار النقاط (إيجابي أو سلبي)", db_index=True)
    source = models.CharField(max_length=50, choices=SOURCE_CHOICES, default='Other', verbose_name="المصدر", db_index=True)
    description = models.TextField(blank=True, null=True, verbose_name="تفاصيل إضافية")
    created_at = models.DateTimeField(auto_now_add=True, db_index=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"{self.user.username} | {self.amount} | {self.source}"

class SupportTicket(models.Model):
    STATUS_CHOICES = [
        ('Unread', 'غير مقروءة'),
        ('Read', 'مقروءة'),
        ('Replied', 'تم الرد'),
    ]
    TYPE_CHOICES = [
        ('Complaint', 'شكوى'),
        ('Suggestion', 'اقتراح'),
    ]
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='support_tickets')
    ticket_type = models.CharField(max_length=20, choices=TYPE_CHOICES, default='Complaint')
    subject = models.CharField(max_length=255, default='تذكرة دعم فني')
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='Unread')
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"Ticket - {self.user.username}"

class SupportMessage(models.Model):
    ticket = models.ForeignKey(SupportTicket, on_delete=models.CASCADE, related_name='messages')
    message = models.TextField(blank=True, null=True)
    image = models.ImageField(upload_to='support_images/', blank=True, null=True)
    is_admin_reply = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['created_at']

    def __str__(self):
        sender = "Admin" if self.is_admin_reply else self.ticket.user.username
        msg = self.message or "Image"
        return f"{sender}: {msg[:20]}"


def _get_valid_promotions():
    from django.core.cache import cache
    from django.utils import timezone
    promos = cache.get('active_promotions_list')
    if promos is None:
        promos = list(Promotion.objects.filter(is_active=True).order_by('-id').prefetch_related('categories', 'games', 'packages'))
        cache.set('active_promotions_list', promos, 60)
    now = timezone.now()
    return [
        promo for promo in promos
        if (not promo.start_date or promo.start_date <= now)
        and (not promo.end_date or promo.end_date >= now)
    ]


class Promotion(models.Model):
    TARGET_CHOICES = [
        ('all', 'كل التطبيق'),
        ('category', 'فئة محددة'),
        ('game', 'برنامج محدد'),
        ('package', 'باقة محددة'),
        ('price_range', 'باقات في نطاق سعري'),
    ]
    name = models.CharField(max_length=100, verbose_name="اسم العرض")
    discount_percent = models.IntegerField(default=0, verbose_name="نسبة الخصم %")
    target_type = models.CharField(max_length=20, choices=TARGET_CHOICES, default='all', verbose_name="نوع الاستهداف")
    
    categories = models.ManyToManyField('Category', blank=True, related_name='promotions', verbose_name="الفئات المستهدفة")
    games = models.ManyToManyField('Game', blank=True, related_name='promotions', verbose_name="البرامج المستهدفة")
    packages = models.ManyToManyField('Package', blank=True, related_name='promotions', verbose_name="الباقات المستهدفة")
    
    min_price = models.IntegerField(null=True, blank=True, verbose_name="الحد الأدنى للسعر بالنقاط")
    max_price = models.IntegerField(null=True, blank=True, verbose_name="الحد الأقصى للسعر بالنقاط")
    
    start_date = models.DateTimeField(null=True, blank=True, verbose_name="تاريخ بدء العرض")
    end_date = models.DateTimeField(null=True, blank=True, verbose_name="تاريخ انتهاء العرض")
    
    is_active = models.BooleanField(default=True, verbose_name="نشط")
    created_at = models.DateTimeField(auto_now_add=True)

    def save(self, *args, **kwargs):
        from .cache_utils import bump_catalog_version
        super().save(*args, **kwargs)
        bump_catalog_version()

    def delete(self, *args, **kwargs):
        from .cache_utils import bump_catalog_version
        res = super().delete(*args, **kwargs)
        bump_catalog_version()
        return res

    class Meta:
        ordering = ['-created_at']
        verbose_name = "Promotion"
        verbose_name_plural = "Promotions"

    def __str__(self):
        return f"{self.name} ({self.discount_percent}%)"


class OfferwallTransaction(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='offerwall_transactions')
    event_id = models.CharField(max_length=255, unique=True, help_text="Unique event ID from ironSource to prevent duplicates")
    amount = models.IntegerField(help_text="Amount of points/tickets rewarded")
    created_at = models.DateTimeField(auto_now_add=True)
    
    def __str__(self):
        return f"{self.user.username} - {self.amount} pts ({self.event_id})"


class PromoCode(models.Model):
    code = models.CharField(max_length=50, unique=True, verbose_name="كود الخصم/الهدية")
    reward_points = models.IntegerField(default=0, verbose_name="النقاط المهداة للمستخدم")
    advertiser_reward = models.IntegerField(default=0, verbose_name="نقاط المعلن عن كل استخدام")
    max_uses = models.IntegerField(default=100, verbose_name="الحد الأقصى للاستخدام")
    current_uses = models.IntegerField(default=0, verbose_name="عدد مرات الاستخدام الحالي")
    expires_at = models.DateTimeField(null=True, blank=True, verbose_name="تاريخ الانتهاء")
    advertiser_name = models.CharField(max_length=150, blank=True, null=True, verbose_name="اسم المعلن/المؤثر")
    advertiser_user = models.ForeignKey(User, null=True, blank=True, on_delete=models.SET_NULL, related_name='promo_codes', verbose_name="حساب المعلن في التطبيق")
    is_active = models.BooleanField(default=True, verbose_name="نشط")
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return self.code

    @property
    def is_valid(self):
        from django.utils import timezone
        if not self.is_active:
            return False
        if self.max_uses > 0 and self.current_uses >= self.max_uses:
            return False
        if self.expires_at and self.expires_at < timezone.now():
            return False
        return True


class PromoCodeUsage(models.Model):
    promo_code = models.ForeignKey(PromoCode, on_delete=models.CASCADE, related_name='usages')
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='promo_usages')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('promo_code', 'user')

    def __str__(self):
        return f"{self.user.username} used {self.promo_code.code}"


class GameRewardSession(models.Model):
    STATUS_CHOICES = [
        ('started', 'قيد اللعب'),
        ('won', 'تم الفوز'),
        ('claimed', 'تم استلام المكافأة'),
        ('expired', 'منتهية'),
        ('rejected', 'مرفوضة'),
    ]

    session_token = models.UUIDField(default=uuid.uuid4, unique=True, editable=False, db_index=True)
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='game_sessions')
    game_key = models.CharField(max_length=50, db_index=True)
    started_at = models.DateTimeField(auto_now_add=True, db_index=True)
    completed_at = models.DateTimeField(null=True, blank=True, db_index=True)
    score = models.IntegerField(default=0)
    won = models.BooleanField(default=False)
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='started', db_index=True)
    reward_points = models.IntegerField(default=0)
    is_combo_box = models.BooleanField(default=False)
    leaderboard_awarded = models.BooleanField(default=False)
    leaderboard_points = models.IntegerField(default=0)
    ip_address = models.GenericIPAddressField(null=True, blank=True)

    class Meta:
        ordering = ['-started_at']

    def __str__(self):
        return f"{self.user.username} - {self.game_key} ({self.status})"


class WeeklyLeaderboardCycle(models.Model):
    week_key = models.CharField(max_length=20, unique=True, db_index=True)
    ends_at = models.DateTimeField(db_index=True)
    settled = models.BooleanField(default=False, db_index=True)
    settled_at = models.DateTimeField(null=True, blank=True)
    prize_1st = models.IntegerField(default=2000)
    prize_2nd = models.IntegerField(default=1000)
    prize_3rd = models.IntegerField(default=500)
    winners_summary = models.JSONField(default=list, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-week_key']

    def __str__(self):
        return f"Week {self.week_key} (settled={self.settled})"


class WeeklyLeaderboardEntry(models.Model):
    week_key = models.CharField(max_length=20, db_index=True)
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='leaderboard_entries')
    score = models.IntegerField(default=0, db_index=True)
    wins_count = models.IntegerField(default=0)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        unique_together = ('week_key', 'user')
        ordering = ['-score', '-wins_count', 'updated_at']

    def __str__(self):
        return f"[{self.week_key}] {self.user.username}: {self.score}"


class WeeklyStageClaim(models.Model):
    week_key = models.CharField(max_length=20, db_index=True)
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='weekly_stage_claims')
    stage_number = models.IntegerField()
    target_stars = models.IntegerField(default=0)
    reward_points = models.IntegerField(default=0)
    claimed_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('week_key', 'user', 'stage_number')
        ordering = ['week_key', 'stage_number']

    def __str__(self):
        return f"[{self.week_key}] {self.user.username} stage {self.stage_number} (+{self.reward_points})"