from django.db import migrations, models
import datetime


class Migration(migrations.Migration):

    dependencies = [
        ('api', '0040_transaction_applied_promotion'),
    ]

    operations = [
        migrations.AlterField(
            model_name='user',
            name='created_at',
            field=models.DateTimeField(auto_now_add=True, db_index=True),
        ),
        migrations.AlterField(
            model_name='user',
            name='last_active',
            field=models.DateTimeField(blank=True, null=True, db_index=True),
        ),
        migrations.AlterField(
            model_name='transaction',
            name='status',
            field=models.CharField(choices=[('Pending', 'Pending'), ('Completed', 'Completed'), ('Failed', 'Failed')], default='Pending', max_length=20, db_index=True),
        ),
        migrations.AlterField(
            model_name='transaction',
            name='created_at',
            field=models.DateTimeField(auto_now_add=True, db_index=True),
        ),
        migrations.AlterField(
            model_name='adview',
            name='viewed_at',
            field=models.DateField(default=datetime.date.today, db_index=True),
        ),
        migrations.AlterField(
            model_name='adview',
            name='ad_type',
            field=models.CharField(default='Rewarded', max_length=20, db_index=True),
        ),
        migrations.AlterField(
            model_name='pointledger',
            name='amount',
            field=models.IntegerField(db_index=True, verbose_name='مقدار النقاط (إيجابي أو سلبي)'),
        ),
        migrations.AlterField(
            model_name='pointledger',
            name='source',
            field=models.CharField(choices=[('Purchase', 'شراء باقة'), ('Ad', 'مشاهدة إعلان'), ('DailyReward', 'مكافأة يومية'), ('Admin', 'إضافة من الإدارة'), ('AppInstall', 'تثبيت تطبيق'), ('Game', 'لعب لعبة'), ('Transfer', 'تحويل'), ('Other', 'أخرى')], default='Other', max_length=50, db_index=True, verbose_name='المصدر'),
        ),
        migrations.AlterField(
            model_name='pointledger',
            name='created_at',
            field=models.DateTimeField(auto_now_add=True, db_index=True),
        ),
    ]
