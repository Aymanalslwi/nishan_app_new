import shutil
import os

src = r"C:\Users\user\.gemini\antigravity-ide\brain\7498b51a-2ec2-4890-8ee3-658f66e44061\nishan_coin_1781206622328.png"
dest = r"C:\Users\user\Desktop\aps\nishan_app_new\frontend\assets\images\nishan_coin.png"

try:
    if os.path.exists(src):
        shutil.copy(src, dest)
        print("Successfully copied the file.")
    else:
        print("Source file not found at:", src)
except Exception as e:
    print("Error copying:", str(e))
