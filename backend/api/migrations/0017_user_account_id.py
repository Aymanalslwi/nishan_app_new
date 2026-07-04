from django.db import migrations, models

class Migration(migrations.Migration):

    dependencies = [
        ('api', '0016_remove_otpverification_phone_number_and_more'),
    ]

    operations = [
        migrations.AddField(
            model_name='user',
            name='account_id',
            field=models.CharField(blank=True, max_length=15, null=True, unique=True),
        ),
    ]
