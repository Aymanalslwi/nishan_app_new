import subprocess
import traceback

try:
    result = subprocess.run(['python', 'manage.py', 'check'], capture_output=True, text=True, cwd=r'c:\Users\user\Desktop\aps\nishan_app_new\backend')
    with open(r'c:\Users\user\Desktop\aps\nishan_app_new\backend\debug_out.txt', 'w', encoding='utf-8') as f:
        f.write("STDOUT:\n" + result.stdout)
        f.write("\nSTDERR:\n" + result.stderr)
except Exception as e:
    with open(r'c:\Users\user\Desktop\aps\nishan_app_new\backend\debug_out.txt', 'w', encoding='utf-8') as f:
        f.write("ERROR:\n" + traceback.format_exc())
