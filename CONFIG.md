# Nishan App - دليل الإعدادات والتكوين

## إعدادات Backend

### ملف config.json

الموقع: `backend/config.json`

```json
{
  "PORT": 3000,
  "BIND_HOST": "0.0.0.0",
  "MOCK_MODE": true,
  "MAX_ADS_PER_DAY": 5
}
```

#### المعاملات

| المعامل | الوصف | القيمة الافتراضية | الخيارات |
|---------|-------|-------------------|----------|
| `PORT` | منفذ السيرفر | `3000` | أي منفذ متاح (1024-65535) |
| `BIND_HOST` | عنوان الربط | `"0.0.0.0"` | `"0.0.0.0"` للوصول من الشبكة، `"127.0.0.1"` للمحلي فقط |
| `MOCK_MODE` | وضع المحاكاة | `true` | `true` / `false` |
| `MAX_ADS_PER_DAY` | الحد الأقصى للإعلانات يومياً | `5` | أي رقم صحيح موجب |

### ملف settings.py

الموقع: `backend/nishan_project/settings.py`

#### إعدادات قاعدة البيانات

```python
DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.sqlite3',
        'NAME': BASE_DIR / 'db.sqlite3',
    }
}
```

**للانتقال إلى PostgreSQL**:
```python
DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.postgresql',
        'NAME': 'nishan_db',
        'USER': 'your_user',
        'PASSWORD': 'your_password',
        'HOST': 'localhost',
        'PORT': '5432',
    }
}
```

#### إعدادات CORS

```python
CORS_ALLOW_ALL_ORIGINS = True
CORS_ALLOW_CREDENTIALS = True
```

**للإنتاج** (حدد النطاقات المسموحة):
```python
CORS_ALLOW_ALL_ORIGINS = False
CORS_ALLOWED_ORIGINS = [
    "http://localhost:3000",
    "https://yourdomain.com",
]
```

#### إعدادات الأمان

```python
SECRET_KEY = 'django-insecure-demo-key-for-local-development-only'
DEBUG = True
ALLOWED_HOSTS = ['*']
```

**للإنتاج**:
```python
import os
SECRET_KEY = os.environ.get('DJANGO_SECRET_KEY')
DEBUG = False
ALLOWED_HOSTS = ['yourdomain.com', 'www.yourdomain.com']
```

#### إعدادات Logging

```python
LOGGING = {
    'version': 1,
    'disable_existing_loggers': False,
    'formatters': {
        'verbose': {
            'format': '{levelname} {asctime} {module} {message}',
            'style': '{',
        },
    },
    'handlers': {
        'console': {
            'class': 'logging.StreamHandler',
            'formatter': 'verbose',
        },
        'file': {
            'class': 'logging.FileHandler',
            'filename': BASE_DIR / 'logs' / 'app.log',
            'formatter': 'verbose',
        },
    },
    'root': {
        'handlers': ['console', 'file'],
        'level': 'INFO',  # تغيير إلى 'DEBUG' لمزيد من التفاصيل
    },
}
```

## إعدادات Frontend

### ملف constants.dart

الموقع: `frontend/lib/utils/constants.dart`

```dart
class AppConstants {
  // API Configuration
  static const String apiBaseUrl = 'http://localhost:3000/api';
  
  // App Configuration
  static const String appName = 'Nishan';
  static const String appVersion = '1.0.0';
  static const bool isDemoMode = true;
  
  // Rewards Configuration
  static const int maxAdsPerDay = 5;
  static const int pointsPerAd = 1;
  static const int pointsToConvert = 100;
  static const double conversionRate = 1.0;
  
  // Storage Keys
  static const String keyToken = 'auth_token';
  static const String keyUserId = 'user_id';
  static const String keyUsername = 'username';
  static const String keyThemeMode = 'theme_mode';
  static const String keyLocale = 'locale';
  static const String keyIsGuest = 'is_guest';
}
```

#### تكوين API حسب البيئة

**للتطوير المحلي (Web/Desktop)**:
```dart
static const String apiBaseUrl = 'http://localhost:3000/api';
```

**لمحاكي Android**:
```dart
static const String apiBaseUrl = 'http://10.0.2.2:3000/api';
```

**لمحاكي iOS**:
```dart
static const String apiBaseUrl = 'http://localhost:3000/api';
```

**لجهاز فعلي على نفس الشبكة**:
```dart
static const String apiBaseUrl = 'http://192.168.1.XXX:3000/api';
// استبدل XXX بـ IP اللابتوب
```

**للإنتاج**:
```dart
static const String apiBaseUrl = 'https://api.yourdomain.com/api';
```

#### تكوين المكافآت

```dart
static const int maxAdsPerDay = 5;        // الحد الأقصى للإعلانات يومياً
static const int pointsPerAd = 1;         // نقاط لكل إعلان
static const int pointsToConvert = 100;   // نقاط للتحويل
static const double conversionRate = 1.0; // 100 نقطة = $1
```

### ملف pubspec.yaml

الموقع: `frontend/pubspec.yaml`

#### معلومات التطبيق

```yaml
name: nishan_app
description: Nishan - Game Topup Application (Demo Version)
version: 1.0.0+1
```

**لتحديث الإصدار**:
```yaml
version: 1.0.1+2
# الصيغة: MAJOR.MINOR.PATCH+BUILD_NUMBER
```

#### المتطلبات

```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.2
  http: ^1.1.0
  provider: ^6.0.5
  shared_preferences: ^2.2.2
  flutter_svg: ^2.0.9
  intl: ^0.18.1
```

## إعدادات الثيم

### ملف app_theme.dart

الموقع: `frontend/lib/utils/app_theme.dart`

#### ألوان الثيم الداكن

```dart
static const Color darkBackground = Color(0xFF0B1220);
static const Color darkSurface = Color(0xFF0F1724);
static const Color darkPrimary = Color(0xFF6366F1);
static const Color darkSecondary = Color(0xFFEC4899);
```

#### ألوان الثيم الفاتح

```dart
static const Color lightBackground = Color(0xFFFFFFFF);
static const Color lightSurface = Color(0xFFF8FAFC);
static const Color lightPrimary = Color(0xFF4F46E5);
static const Color lightSecondary = Color(0xFFEC4899);
```

**لتخصيص الألوان**: غيّر قيم الألوان في `app_theme.dart`

## إعدادات قاعدة البيانات

### البيانات التجريبية

الموقع: `backend/seed_data.py`

#### تخصيص المستخدم التجريبي

```python
demo_user = User(username='demo_user', email='demo@nishan.app')
demo_user.set_password('demo123')
demo_user.balance = 10.0  # تغيير الرصيد الابتدائي
demo_user.points = 25     # تغيير النقاط الابتدائية
```

#### إضافة ألعاب جديدة

```python
games_data = [
    {'id': 'new_game', 'name': 'New Game', 'icon_path': 'assets/games/newgame.png'},
    # أضف المزيد هنا
]
```

#### إعادة تشغيل seed data

```bash
cd backend
python seed_data.py
```

**ملاحظة**: سيحذف جميع البيانات الحالية

## متغيرات البيئة

### للإنتاج

أنشئ ملف `.env` في `backend/`:

```env
DJANGO_SECRET_KEY=your-secret-key-here
DJANGO_DEBUG=False
DATABASE_URL=postgresql://user:password@localhost:5432/nishan_db
ALLOWED_HOSTS=yourdomain.com,www.yourdomain.com
```

ثم في `settings.py`:

```python
import os
from dotenv import load_dotenv

load_dotenv()

SECRET_KEY = os.getenv('DJANGO_SECRET_KEY')
DEBUG = os.getenv('DJANGO_DEBUG', 'False') == 'True'
ALLOWED_HOSTS = os.getenv('ALLOWED_HOSTS', '').split(',')
```

## إعدادات الأمان

### للإنتاج فقط

#### تفعيل HTTPS

```python
SECURE_SSL_REDIRECT = True
SESSION_COOKIE_SECURE = True
CSRF_COOKIE_SECURE = True
```

#### تفعيل HSTS

```python
SECURE_HSTS_SECONDS = 31536000
SECURE_HSTS_INCLUDE_SUBDOMAINS = True
SECURE_HSTS_PRELOAD = True
```

#### تفعيل Content Security Policy

```python
CSP_DEFAULT_SRC = ("'self'",)
CSP_SCRIPT_SRC = ("'self'",)
CSP_STYLE_SRC = ("'self'",)
```

## إعدادات الأداء

### تفعيل Caching

```python
CACHES = {
    'default': {
        'BACKEND': 'django.core.cache.backends.redis.RedisCache',
        'LOCATION': 'redis://127.0.0.1:6379/1',
    }
}
```

### تحسين Static Files

```python
STATICFILES_STORAGE = 'django.contrib.staticfiles.storage.ManifestStaticFilesStorage'
```

## إعدادات الاختبار

### تشغيل Tests

```bash
# Backend
cd backend
python manage.py test

# Frontend
cd frontend
flutter test
```

## الانتقال من Mock إلى Production

### 1. تعطيل Mock Mode

في `backend/config.json`:
```json
{
  "MOCK_MODE": false
}
```

### 2. ربط موفر حقيقي

في `backend/api/services/topup_service.py`:
```python
from .real_provider import RealProvider

# استبدل MockProvider بـ RealProvider
result = RealProvider.process_topup(game_id, player_id, amount)
```

### 3. إعداد Payment Gateway

أضف إعدادات الدفع في `settings.py`:
```python
PAYMENT_GATEWAY_API_KEY = os.getenv('PAYMENT_API_KEY')
PAYMENT_GATEWAY_SECRET = os.getenv('PAYMENT_SECRET')
```

## الخلاصة

- ✅ جميع الإعدادات قابلة للتخصيص
- ✅ استخدم ملفات `.env` للمعلومات الحساسة
- ✅ لا تضع مفاتيح سرية في Git
- ✅ اختبر التغييرات في بيئة التطوير أولاً
