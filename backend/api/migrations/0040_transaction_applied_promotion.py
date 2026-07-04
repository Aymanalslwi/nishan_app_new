from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):

    dependencies = [
        ('api', '0039_promotion_max_price_promotion_min_price_and_more'),
    ]

    operations = [
        migrations.AddField(
            model_name='transaction',
            name='applied_promotion',
            field=models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL, related_name='transactions', to='api.promotion'),
        ),
    ]
