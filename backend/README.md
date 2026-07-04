# Nishan App - Backend

Django REST API لنظام شحن الألعاب Nishan.

## المتطلبات

- Python 3.11+
- pip

## التثبيت

```bash
# إنشاء بيئة افتراضية
python3.11 -m venv venv

# تفعيل البيئة
source venv/bin/activate  # Linux/Mac
venv\Scripts\activate     # Windows

# تثبيت المتطلبات
pip install -r requirements.txt
```

## الإعداد

```bash
# تطبيق migrations
python manage.py migrate

# إضافة بيانات تجريبية
python seed_data.py
```

## التشغيل

```bash
python manage.py runserver 0.0.0.0:3000
```

## API Endpoints

راجع `API_DOCUMENTATION.md` للتفاصيل الكاملة.

## البيانات التجريبية

- Username: demo_user
- Password: demo123
- Balance: $10.00
- Points: 25

## الميزات

- ✅ نظام مصادقة كامل
- ✅ إدارة المستخدمين
- ✅ كتالوج ألعاب
- ✅ نظام معاملات Mock
- ✅ نظام مكافآت
- ✅ API موثق
