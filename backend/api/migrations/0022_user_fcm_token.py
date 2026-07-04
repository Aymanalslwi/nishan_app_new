from django.db import migrations, models

class Migration(migrations.Migration):

    dependencies = [
        ('api', '0021_supportticket_subject_supportticket_ticket_type'),
    ]

    operations = [
        migrations.AddField(
            model_name='user',
            name='fcm_token',
            field=models.CharField(blank=True, max_length=255, null=True, verbose_name='FCM Token'),
        ),
    ]
