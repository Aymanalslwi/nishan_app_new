# Nishan App - دليل التشغيل خطوة بخطوة

## المتطلبات الأساسية

### للـ Backend
- Python 3.11 أو أحدث
- pip (مدير حزم Python)
- 50 MB مساحة حرة على القرص

### للـ Frontend
- Flutter SDK 3.0 أو أحدث
- Android Studio (للتطوير على Android)
- Xcode (للتطوير على iOS - Mac فقط)
- جهاز محاكي أو جهاز فعلي

## الخطوة 1: إعداد Backend

### 1.1 فك ضغط المشروع
```bash
unzip nishan_app_new.zip
cd nishan_app_new/backend
```

### 1.2 إنشاء البيئة الافتراضية
```bash
# Linux/Mac
python3.11 -m venv venv
source venv/bin/activate

# Windows
python -m venv venv
venv\Scripts\activate
```

### 1.3 تثبيت المتطلبات
```bash
pip install -r requirements.txt
```

**المتوقع**: سيتم تثبيت Django و DRF و CORS headers

### 1.4 تطبيق Migrations
```bash
python manage.py migrate
```

**المتوقع**: سيتم إنشاء ملف `db.sqlite3` وجداول قاعدة البيانات

### 1.5 إضافة البيانات التجريبية
```bash
python seed_data.py
```

**المتوقع**: رسائل تأكيد إنشاء:
- 2 مستخدمين (demo_user, admin)
- 8 ألعاب
- 3 معاملات تجريبية
- 3 إعدادات

### 1.6 تشغيل السيرفر
```bash
python manage.py runserver 0.0.0.0:3000
```

**المتوقع**: رسالة:
```
Starting development server at http://0.0.0.0:3000/
```

### 1.7 اختبار السيرفر
افتح المتصفح وادخل:
```
http://localhost:3000/api/health
```

**المتوقع**: استجابة JSON:
```json
{"status": "ok", "message": "Nishan API is running"}
```

## الخطوة 2: معرفة IP اللابتوب

### Linux/Mac
```bash
ifconfig | grep "inet "
```

### Windows
```bash
ipconfig
```

**ابحث عن**: عنوان IPv4 (مثال: 192.168.1.100)
**احفظه**: ستحتاجه لتشغيل التطبيق على الهاتف

## الخطوة 3: إعداد Frontend

### 3.1 الانتقال لمجلد Frontend
```bash
cd ../frontend
```

### 3.2 تحديث عنوان API

افتح ملف: `lib/utils/constants.dart`

**للتشغيل على نفس الجهاز (Web/Desktop)**:
```dart
static const String apiBaseUrl = 'http://localhost:3000/api';
```

**للتشغيل على محاكي Android**:
```dart
static const String apiBaseUrl = 'http://10.0.2.2:3000/api';
```

**للتشغيل على جهاز فعلي**:
```dart
static const String apiBaseUrl = 'http://192.168.1.XXX:3000/api';
// استبدل XXX بـ IP اللابتوب من الخطوة 2
```

### 3.3 تثبيت المتطلبات
```bash
flutter pub get
```

**المتوقع**: تحميل جميع الحزم المطلوبة

### 3.4 التحقق من الأجهزة المتاحة
```bash
flutter devices
```

**المتوقع**: قائمة بالأجهزة والمحاكيات المتاحة

### 3.5 تشغيل التطبيق
```bash
# للتشغيل على أول جهاز متاح
flutter run

# للتشغيل على جهاز محدد
flutter run -d <device_id>

# للتشغيل على Chrome
flutter run -d chrome
```

## الخطوة 4: اختبار التطبيق

### 4.1 شاشة الترحيب
- ✅ يجب أن تظهر شاشة ترحيب مع شعار التطبيق
- ✅ زر "ابدأ" يعمل

### 4.2 تسجيل الدخول
استخدم البيانات التجريبية:
- **اسم المستخدم**: demo_user
- **كلمة المرور**: demo123

**المتوقع**: الانتقال للشاشة الرئيسية مع عرض الرصيد والنقاط

### 4.3 الشاشة الرئيسية
- ✅ عرض 8 ألعاب في Grid
- ✅ عرض الرصيد: $10.00
- ✅ عرض النقاط: 25

### 4.4 اختبار عملية الشحن
1. اضغط على أي لعبة
2. أدخل معرف لاعب (مثال: 123456789)
3. اختر مبلغ $1
4. اضغط "تأكيد الشحن"

**المتوقع**: 
- رسالة نجاح
- خصم $1 من الرصيد
- إضافة سجل في شاشة السجل

### 4.5 اختبار نظام الجوائز
1. انتقل لشاشة "الجوائز"
2. اضغط "مشاهدة الآن"
3. انتظر 2 ثانية

**المتوقع**:
- إضافة نقطة واحدة
- تحديث العداد

### 4.6 اختبار تحويل النقاط
1. في شاشة الجوائز
2. اضغط "تحويل إلى رصيد" (إذا كان لديك 100 نقطة)

**المتوقع**:
- خصم 100 نقطة
- إضافة $1 للرصيد

### 4.7 اختبار الإعدادات
1. انتقل لشاشة "الإعدادات"
2. جرب تبديل الثيم (فاتح/داكن)
3. جرب تغيير اللغة (عربي/إنجليزي)

## الخطوة 5: التشغيل على جهاز فعلي

### 5.1 تفعيل Developer Mode على Android
1. الإعدادات > حول الهاتف
2. اضغط على "رقم الإصدار" 7 مرات
3. ارجع للإعدادات > خيارات المطور
4. فعّل "USB Debugging"

### 5.2 توصيل الجهاز
1. وصّل الهاتف بالكمبيوتر عبر USB
2. اقبل تصريح USB Debugging على الهاتف

### 5.3 التحقق من الاتصال
```bash
flutter devices
```

**المتوقع**: ظهور جهازك في القائمة

### 5.4 تأكد من الشبكة
- ✅ اللابتوب والهاتف على نفس شبكة WiFi
- ✅ تم تحديث `apiBaseUrl` بـ IP اللابتوب

### 5.5 تشغيل التطبيق
```bash
flutter run
```

## الخطوة 6: استكشاف الأخطاء

### مشكلة: السيرفر لا يعمل
**الحل**:
```bash
# تحقق من أن البيئة الافتراضية مفعلة
source venv/bin/activate  # Linux/Mac
venv\Scripts\activate     # Windows

# تحقق من المنفذ 3000
lsof -i :3000  # Linux/Mac
netstat -ano | findstr :3000  # Windows
```

### مشكلة: التطبيق لا يتصل بالـ API
**الحل**:
1. تحقق من `apiBaseUrl` في `constants.dart`
2. تحقق من أن السيرفر يعمل
3. جرب الوصول للـ API من المتصفح
4. تحقق من الـ Firewall

### مشكلة: خطأ في Flutter
**الحل**:
```bash
# تنظيف المشروع
flutter clean

# إعادة تثبيت المتطلبات
flutter pub get

# إعادة التشغيل
flutter run
```

### مشكلة: "Insufficient funds"
**الحل**: الرصيد غير كافٍ. استخدم نظام الجوائز لإضافة نقاط وتحويلها لرصيد.

## الخطوة 7: بناء APK (Android)

### 7.1 بناء APK للإصدار
```bash
flutter build apk --release
```

**المتوقع**: ملف APK في:
```
build/app/outputs/flutter-apk/app-release.apk
```

### 7.2 تثبيت APK
```bash
# عبر ADB
adb install build/app/outputs/flutter-apk/app-release.apk

# أو انقل الملف للهاتف وثبته يدوياً
```

## الخطوة 8: إيقاف التطبيق

### إيقاف Backend
في terminal السيرفر:
```
Ctrl + C
```

### إيقاف Frontend
في terminal Flutter:
```
Ctrl + C
```

## الخطوة 9: إعادة التشغيل لاحقاً

### Backend
```bash
cd backend
source venv/bin/activate
python manage.py runserver 0.0.0.0:3000
```

### Frontend
```bash
cd frontend
flutter run
```

## ملاحظات إضافية

### تغيير المنفذ (Port)
في `backend/config.json`:
```json
{
  "PORT": 8000
}
```

ثم شغّل السيرفر:
```bash
python manage.py runserver 0.0.0.0:8000
```

**لا تنسَ**: تحديث `apiBaseUrl` في Frontend

### إعادة تعيين قاعدة البيانات
```bash
cd backend
rm db.sqlite3
python manage.py migrate
python seed_data.py
```

### عرض Logs
Backend logs في:
```
backend/logs/app.log
```

## الدعم

إذا واجهت أي مشاكل، تحقق من:
1. ✅ Python 3.11+ مثبت
2. ✅ Flutter SDK مثبت ومُعد بشكل صحيح
3. ✅ جميع المتطلبات مثبتة
4. ✅ الشبكة تعمل بشكل صحيح
5. ✅ Firewall لا يحجب المنفذ 3000
