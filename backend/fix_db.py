import sqlite3
import os

db_path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\db.sqlite3'
if os.path.exists(db_path):
    conn = sqlite3.connect(db_path)
    try:
        conn.execute('DROP TABLE api_otpverification')
        conn.commit()
        print("Dropped table api_otpverification")
    except Exception as e:
        print("Error:", e)
else:
    print("DB not found")
