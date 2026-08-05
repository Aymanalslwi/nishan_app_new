import os
import shutil

# Source and destination paths
src_img = r"C:\Users\user\.gemini\antigravity-ide\brain\43a16428-b746-4048-894d-c5078b27eb95\nishan_hero_illustration_1785930085047.png"
dest_dir = r"c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\static\dashboard\images"
dest_img = os.path.join(dest_dir, "hero_illustration.png")

# Create directory if it doesn't exist
os.makedirs(dest_dir, exist_ok=True)

# Copy the file
try:
    shutil.copy2(src_img, dest_img)
    print("✅ Image copied successfully!")
except Exception as e:
    print(f"❌ Error copying image: {e}")
