import os
import py_compile

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\api\admin_views.py'
with open(path, 'rb') as f:
    data = f.read()

clean_data = data.replace(b'\x00', b'').replace(b'\xff\xfe', b'')

with open(path, 'wb') as f:
    f.write(clean_data)

try:
    py_compile.compile(path, doraise=True)
    print("SUCCESS: admin_views.py compiled cleanly.")
except Exception as e:
    print(f"ERROR compiling admin_views.py: {e}")
