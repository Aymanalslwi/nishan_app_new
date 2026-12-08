import os
import sys
import getpass
import paramiko

HOST = os.environ.get("VPS_HOST", "201.79.10.142")
PORT = int(os.environ.get("VPS_PORT", "22"))
USER = os.environ.get("VPS_USER", "root")
PASS = os.environ.get("VPS_PASSWORD") or getpass.getpass("Enter VPS password: ")

def main():
    print("=" * 55)
    print("       لوحة تحكم نيشان - تغيير بيانات المدير       ")
    print("=" * 55)

    if len(sys.argv) >= 3:
        new_user = sys.argv[1].strip()
        new_pass = sys.argv[2].strip()
    else:
        new_user = input("أدخل اسم المستخدم الجديد: ").strip()
        new_pass = input("أدخل كلمة المرور الجديدة: ").strip()

    if not new_user or not new_pass:
        print("[!] خطأ: لا يمكن ترك اسم المستخدم أو كلمة المرور فارغة.")
        return

    print(f"\n[*] جاري الاتصال بالسيرفر ({HOST})...")
    client = paramiko.SSHClient()
    client.set_missing_host_key_policy(paramiko.AutoAddPolicy())

    try:
        client.connect(HOST, port=PORT, username=USER, password=PASS, timeout=15)
    except Exception as e:
        print(f"[!] فشل الاتصال بالسيرفر: {e}")
        return

    print("[*] جاري تحديث بيانات الحساب في قاعدة البيانات...")
    escaped_user = new_user.replace("'", "\\'")
    escaped_pass = new_pass.replace("'", "\\'")

    py_cmd = (
        f"from api.models import User; "
        f"u = User.objects.filter(username='{escaped_user}').first() or User.objects.filter(is_admin=True).first() or User(); "
        f"u.username = '{escaped_user}'; "
        f"u.set_password('{escaped_pass}'); "
        f"u.is_admin = True; "
        f"u.save(); "
        f"print('ADMIN_UPDATED_OK')"
    )

    remote_cmd = (
        f"cd /var/www/nishan/backend && "
        f"source venv/bin/activate && "
        f"if [ -f .env ]; then set -a && source .env && set +a; fi && "
        f"python manage.py shell -c \"{py_cmd}\" && "
        f"systemctl restart nishan"
    )

    stdin, stdout, stderr = client.exec_command(remote_cmd)
    output = stdout.read().decode("utf-8").strip()
    errors = stderr.read().decode("utf-8").strip()
    client.close()

    if "ADMIN_UPDATED_OK" in output:
        print("=" * 55)
        print("  [نجاح] تم تغيير بيانات المدير في السيرفر بنجاح!")
        print(f"  اسم المستخدم: {new_user}")
        print(f"  كلمة المرور : {new_pass}")
        print("=" * 55)
    else:
        print("[!] حدث خطأ أثناء التحديث:")
        print(output)
        if errors:
            print("الأخطاء:", errors)

if __name__ == "__main__":
    main()
