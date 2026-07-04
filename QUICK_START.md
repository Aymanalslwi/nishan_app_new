# Nishan App - دليل البدء السريع ⚡

## 🚀 تشغيل سريع (5 دقائق)

### الخطوة 1: Backend (دقيقتان)

```bash
cd backend
python3.11 -m venv venv
source venv/bin/activate  # Linux/Mac
# أو: venv\Scripts\activate  # Windows
pip install -r requirements.txt
python manage.py migrate
python seed_data.py
python manage.py runserver 0.0.0.0:3000
```

✅ **السيرفر يعمل الآن على**: http://localhost:3000

---

### الخطوة 2: Frontend (3 دقائق)

**أولاً**: حدّث عنوان API في `frontend/lib/utils/constants.dart`:

```dart
// للتشغيل المحلي:
static const String apiBaseUrl = 'http://localhost:3000/api';

// لمحاكي Android:
static const String apiBaseUrl = 'http://10.0.2.2:3000/api';

// لجهاز فعلي (استبدل بـ IP اللابتوب):
static const String apiBaseUrl = 'http://192.168.1.XXX:3000/api';
```

**ثانياً**: شغّل التطبيق:

```bash
cd frontend
flutter pub get
flutter run
```

✅ **التطبيق يعمل الآن!**

---

## 🔐 بيانات الدخول التجريبية

```
اسم المستخدم: demo_user
كلمة المرور: demo123
الرصيد: $10.00
النقاط: 25
```

---

## 🎮 جرّب الميزات

1. **تسجيل الدخول** بالبيانات التجريبية
2. **اختر لعبة** من الشاشة الرئيسية
3. **أدخل معرف لاعب** (مثال: 123456)
4. **اختر مبلغ** ($1)
5. **اضغط تأكيد الشحن**
6. **شاهد إعلان** في شاشة الجوائز
7. **حوّل النقاط** إلى رصيد (عند 100 نقطة)
8. **غيّر الثيم** في الإعدادات (فاتح/داكن)
9. **غيّر اللغة** (عربي/English)

---

## 🛠️ استكشاف الأخطاء السريع

### المشكلة: التطبيق لا يتصل بالـ API
**الحل**:
1. تأكد أن السيرفر يعمل
2. تحقق من `apiBaseUrl` في `constants.dart`
3. جرب فتح `http://localhost:3000/api/health` في المتصفح

### المشكلة: "Insufficient funds"
**الحل**: شاهد إعلانات واجمع 100 نقطة، ثم حوّلها لرصيد

### المشكلة: خطأ في Flutter
**الحل**:
```bash
flutter clean
flutter pub get
flutter run
```

---

## 📚 المزيد من التفاصيل

- **دليل كامل**: راجع `RUNBOOK.md`
- **توثيق API**: راجع `API_DOCUMENTATION.md`
- **الإعدادات**: راجع `CONFIG.md`

---

## ✨ الميزات الرئيسية

✅ نظام مصادقة كامل  
✅ شحن ألعاب (Mock)  
✅ نظام مكافآت (إعلانات + نقاط)  
✅ سجل معاملات  
✅ ثيم فاتح/داكن  
✅ عربي/English  
✅ وضع زائر  

---

**🎉 استمتع بالتجربة!**
