from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):

    initial = True

    dependencies = [
        ('api', '0001_initial'),
    ]

    operations = [
        migrations.CreateModel(
            name='PromoCode',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('code', models.CharField(max_length=50, unique=True, verbose_name='كود الخصم')),
                ('discount_percentage', models.IntegerField(default=0, verbose_name='نسبة الخصم (%)')),
                ('discount_amount', models.FloatField(default=0.0, verbose_name='مبلغ الخصم ($)')),
                ('usage_limit', models.IntegerField(default=100, verbose_name='حد الاستخدام')),
                ('used_count', models.IntegerField(default=0, verbose_name='مرات الاستخدام')),
                ('is_active', models.BooleanField(default=True, verbose_name='نشط')),
                ('created_at', models.DateTimeField(auto_now_add=True)),
            ],
        ),
        migrations.CreateModel(
            name='Notification',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('title', models.CharField(max_length=200, verbose_name='العنوان')),
                ('body', models.TextField(verbose_name='نص الإشعار')),
                ('is_sent', models.BooleanField(default=True, verbose_name='تم الإرسال')),
                ('created_at', models.DateTimeField(auto_now_add=True)),
                ('target_user', models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.CASCADE, related_name='notifications', to='api.user', verbose_name='المستخدم المستهدف')),
            ],
        ),
        migrations.CreateModel(
            name='Feedback',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('type', models.CharField(choices=[('Complaint', 'شكوى'), ('Suggestion', 'اقتراح'), ('Bug', 'مشكلة تقنية')], default='Suggestion', max_length=20, verbose_name='النوع')),
                ('content', models.TextField(verbose_name='المحتوى')),
                ('is_resolved', models.BooleanField(default=False, verbose_name='تم الحل')),
                ('created_at', models.DateTimeField(auto_now_add=True)),
                ('user', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name='feedbacks', to='api.user')),
            ],
        ),
    ]
