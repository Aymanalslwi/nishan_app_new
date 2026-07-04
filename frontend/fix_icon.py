from PIL import Image
import os

img_path = 'assets/images/logo_transparent.png'
if not os.path.exists(img_path):
    print("Image not found")
    exit(1)

img = Image.open(img_path).convert('RGBA')

# Get bounding box of non-transparent pixels
bbox = img.getbbox()
if bbox:
    img = img.crop(bbox)

r, g, b, a = img.split()

# Create solid white image with original alpha
white = Image.new('L', img.size, 255)
white_img = Image.merge('RGBA', (white, white, white, a))

sizes = {'mdpi': 24, 'hdpi': 36, 'xhdpi': 48, 'xxhdpi': 72, 'xxxhdpi': 96}
base_dir = 'android/app/src/main/res'

for density, size in sizes.items():
    resized = white_img.resize((size, size), Image.Resampling.LANCZOS)
    folder = os.path.join(base_dir, f'drawable-{density}')
    os.makedirs(folder, exist_ok=True)
    out_path = os.path.join(folder, 'ic_notification.png')
    resized.save(out_path)
    print(f"Saved {out_path}")

print("Done")
