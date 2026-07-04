from django.db import migrations


def forwards(apps, schema_editor):
    User = apps.get_model('api', 'User')
    Package = apps.get_model('api', 'Package')
    Transaction = apps.get_model('api', 'Transaction')

    # Scale user points by 10
    for u in User.objects.all():
        try:
            u.points = int((u.points or 0) * 10)
            u.save(update_fields=['points'])
        except Exception:
            # skip problematic entries
            continue

    # Scale package prices (points) by 10
    for p in Package.objects.all():
        try:
            p.price = int((p.price or 0) * 10)
            p.save(update_fields=['price'])
        except Exception:
            continue

    # Scale transaction amounts by 10
    for t in Transaction.objects.all():
        try:
            t.amount = int((t.amount or 0) * 10)
            t.save(update_fields=['amount'])
        except Exception:
            continue


def backwards(apps, schema_editor):
    User = apps.get_model('api', 'User')
    Package = apps.get_model('api', 'Package')
    Transaction = apps.get_model('api', 'Transaction')

    # Revert scaling by integer division
    for u in User.objects.all():
        try:
            u.points = int((u.points or 0) // 10)
            u.save(update_fields=['points'])
        except Exception:
            continue

    for p in Package.objects.all():
        try:
            p.price = int((p.price or 0) // 10)
            p.save(update_fields=['price'])
        except Exception:
            continue

    for t in Transaction.objects.all():
        try:
            t.amount = int((t.amount or 0) // 10)
            t.save(update_fields=['amount'])
        except Exception:
            continue


class Migration(migrations.Migration):

    dependencies = [
        ('api', '0011_alter_package_price_alter_transaction_amount'),
    ]

    operations = [
        migrations.RunPython(forwards, backwards),
    ]
