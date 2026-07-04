
Set-Location -Path .\backend
# لو لم تنشئ بيئة افتراضية من قبل:
python -m venv venv
.\venv\Scripts\Activate.ps1
pip install -r requirements.txt

# نفّذ المهاجرات وبيانات التجربة ثم شغّل الخادم
python manage.py migrate
python seed_data.py
python manage.py runserver 0.0.0.0:3000# Nishan App - نظام شحن الألعاب (نسخة تجريبية)

## نظرة عامة

Nishan هو تطبيق تجريبي لنظام شحن الألعاب، مصمم للعمل محلياً بدون اتصال بخدمات خارجية. يتكون المشروع من:

- **Backend**: Django REST Framework + SQLite
- **Frontend**: Flutter (Mobile App)

## المميزات

### Backend
- ✅ نظام مصادقة كامل (تسجيل/دخول/وضع زائر)
- ✅ إدارة المستخدمين والرصيد والنقاط
- ✅ كتالوج ألعاب
- ✅ نظام معاملات محاكى (Mock Topup)
- ✅ نظام مكافآت (مشاهدة إعلانات + تحويل نقاط)
- ✅ API موثق بالكامل
- ✅ قاعدة بيانات SQLite مع بيانات تجريبية

### Frontend
- ✅ واجهة مستخدم احترافية
- ✅ دعم الثيم الفاتح والداكن
- ✅ دعم اللغتين العربية والإنجليزية
- ✅ شاشات كاملة (الرئيسية، السجل، الجوائز، الإعدادات)
- ✅ نظام شحن تفاعلي
- ✅ معالجة الأخطاء والحالات الخاصة

## متطلبات التشغيل

### Backend
- Python 3.11+
- pip

### Frontend
- Flutter 3.0+
- Android Studio / Xcode (للتشغيل على المحاكي)

## التثبيت والتشغيل

### 1. تشغيل Backend

```bash
cd backend

# إنشاء بيئة افتراضية
python3.11 -m venv venv

# تفعيل البيئة الافتراضية
# Linux/Mac:
source venv/bin/activate
# Windows:
venv\Scripts\activate

# تثبيت المتطلبات
pip install -r requirements.txt

# تطبيق migrations
python manage.py migrate

# إضافة البيانات التجريبية
python seed_data.py

# تشغيل السيرفر
python manage.py runserver 0.0.0.0:3000
```

السيرفر سيعمل على: `http://0.0.0.0:3000`

### 2. تشغيل Frontend

#### تحديث عنوان API

قبل التشغيل، قم بتحديث `API_BASE_URL` في ملف:
`frontend/lib/utils/constants.dart`

```dart
// للتشغيل على نفس الجهاز:
static const String apiBaseUrl = 'http://localhost:3000/api';

// للتشغيل على محاكي Android:
static const String apiBaseUrl = 'http://10.0.2.2:3000/api';

// للتشغيل على جهاز فعلي (استبدل بـ IP اللابتوب):
static const String apiBaseUrl = 'http://192.168.1.XXX:3000/api';
```

#### تشغيل التطبيق

```bash
cd frontend

# تثبيت المتطلبات
flutter pub get

# تشغيل التطبيق
flutter run
```

## البيانات التجريبية

### حساب تجريبي
- **اسم المستخدم**: demo_user
- **كلمة المرور**: demo123
- **الرصيد**: $10.00
- **النقاط**: 25

### حساب المدير
- **اسم المستخدم**: admin
- **كلمة المرور**: admin123
- **الرصيد**: $100.00

### الألعاب المتاحة
1. Free Fire
2. PUBG Mobile
3. Call of Duty Mobile
4. Mobile Legends
5. Valorant
6. Fortnite
7. Genshin Impact
8. Roblox

## API Endpoints

### Authentication
- `POST /api/auth/register` - تسجيل مستخدم جديد
- `POST /api/auth/login` - تسجيل الدخول
- `POST /api/auth/guest` - الدخول كزائر

### User
- `GET /api/user/profile` - الحصول على بيانات المستخدم
- `POST /api/user/update` - تحديث الرصيد/النقاط

### Games
- `GET /api/games` - قائمة الألعاب

### Transactions
- `GET /api/transactions` - سجل المعاملات
- `POST /api/transactions/create` - إنشاء عملية شحن

### Rewards
- `POST /api/rewards/watch-ad` - مشاهدة إعلان
- `POST /api/rewards/convert` - تحويل نقاط إلى رصيد

### Debug
- `GET /api/debug/state` - حالة النظام (للمدير فقط)

## البنية التقنية

### Backend Structure
```
backend/
├── manage.py
├── nishan_project/
│   ├── settings.py
│   ├── urls.py
│   └── wsgi.py
├── api/
│   ├── models.py
│   ├── serializers.py
│   ├── views.py
│   ├── urls.py
│   ├── admin.py
│   └── services/
│       ├── auth_service.py
│       ├── topup_service.py
│       ├── rewards_service.py
│       └── mock_provider.py
├── db.sqlite3
├── config.json
├── requirements.txt
└── seed_data.py
```

### Frontend Structure
```
frontend/
├── lib/
│   ├── main.dart
│   ├── models/
│   │   ├── user.dart
│   │   ├── game.dart
│   │   └── transaction.dart
│   ├── providers/
│   │   ├── auth_provider.dart
│   │   ├── theme_provider.dart
│   │   └── locale_provider.dart
│   ├── screens/
│   │   ├── welcome_screen.dart
│   │   ├── auth_screen.dart
│   │   ├── home_screen.dart
│   │   ├── transactions_screen.dart
│   │   ├── rewards_screen.dart
│   │   └── settings_screen.dart
│   ├── services/
│   │   ├── api_service.dart
│   │   └── storage_service.dart
│   └── utils/
│       ├── app_theme.dart
│       └── constants.dart
└── pubspec.yaml
```

## الإعدادات

يمكن تعديل الإعدادات من خلال ملف `backend/config.json`:

```json
{
  "PORT": 3000,
  "BIND_HOST": "0.0.0.0",
  "MOCK_MODE": true,
  "MAX_ADS_PER_DAY": 5
}
```

## ملاحظات مهمة

1. **نسخة تجريبية**: جميع العمليات محاكاة ولا تتضمن معاملات حقيقية
2. **بدون اتصال خارجي**: لا يتم الاتصال بأي خدمات خارجية
3. **قاعدة بيانات محلية**: SQLite للتخزين المحلي
4. **للعرض فقط**: غير مناسب للاستخدام الإنتاجي

## الانتقال للنسخة الحقيقية

للانتقال من النسخة التجريبية إلى نسخة إنتاجية:

1. استبدال SQLite بـ PostgreSQL
2. دمج Google Play Billing / App Store IAP
3. ربط موفري الشحن الحقيقيين
4. إضافة OAuth / KYC
5. تطبيق معايير الأمان الإنتاجية

## الدعم

للحصول على المساعدة أو الإبلاغ عن مشاكل، يرجى التواصل مع فريق التطوير.

## الترخيص

هذا المشروع للعرض التجريبي فقط.
