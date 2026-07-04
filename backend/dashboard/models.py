from django.db import models
from api.models import User

class PromoCode(models.Model):
    code = models.CharField(max_length=50, unique=True, verbose_name="كود الخصم")
    discount_percentage = models.IntegerField(default=0, verbose_name="نسبة الخصم (%)")
    discount_amount = models.FloatField(default=0.0, verbose_name="مبلغ الخصم ($)")
    usage_limit = models.IntegerField(default=100, verbose_name="حد الاستخدام")
    used_count = models.IntegerField(default=0, verbose_name="مرات الاستخدام")
    is_active = models.BooleanField(default=True, verbose_name="نشط")
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return self.code

class Feedback(models.Model):
    TYPE_CHOICES = [
        ('Complaint', 'شكوى'),
        ('Suggestion', 'اقتراح'),
        ('Bug', 'مشكلة تقنية'),
    ]
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='feedbacks')
    type = models.CharField(max_length=20, choices=TYPE_CHOICES, default='Suggestion', verbose_name="النوع")
    content = models.TextField(verbose_name="المحتوى")
    is_resolved = models.BooleanField(default=False, verbose_name="تم الحل")
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return f"{self.user.username} - {self.type}"

class Notification(models.Model):
    TYPE_CHOICES = [
        ('system', 'إشعار نظام'),
        ('support', 'دعم فني'),
        ('offer', 'عروض ومكافآت'),
    ]
    title = models.CharField(max_length=200, verbose_name="العنوان")
    body = models.TextField(verbose_name="نص الإشعار")
    target_user = models.ForeignKey(User, on_delete=models.CASCADE, null=True, blank=True, related_name='notifications', verbose_name="المستخدم المستهدف")
    notification_type = models.CharField(max_length=20, choices=TYPE_CHOICES, default='system', verbose_name="نوع الإشعار")
    image = models.ImageField(upload_to='notifications/', blank=True, null=True, verbose_name="صورة الإشعار")
    related_id = models.IntegerField(null=True, blank=True, verbose_name="معرف مرتبط")
    is_read = models.BooleanField(default=False, verbose_name="مقروء")
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return self.title

