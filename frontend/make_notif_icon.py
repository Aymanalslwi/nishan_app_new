from PIL import Image
import os

img_path = 'assets/images/logo_transparent.png'
if not os.path.exists(img_path):
    print("Image not found")
    exit()

# Open image and extract alpha channel
img = Image.open(img_path).convert('RGBA')
r, g, b, a = img.split()

# Create a new image where RGB are all white (255), and Alpha is taken from the original image
white_img = Image.merge('RGBA', (Image.new('L', img.size, 255), Image.new('L', img.size, 255), Image.new('L', img.size, 255), a))

sizes = {'mdpi': 24, 'hdpi': 36, 'xhdpi': 48, 'xxhdpi': 72, 'xxxhdpi': 96}
base_dir = 'android/app/src/main/res'

for density, size in sizes.items():
    # Make it slightly smaller for padding
    pad = int(size * 0.1)
    inner_size = size - 2 * pad
    
    resized = white_img.resize((inner_size, inner_size), Image.Resampling.LANCZOS)
    
    final_img = Image.new('RGBA', (size, size), (255, 255, 255, 0))
    final_img.paste(resized, (pad, pad))
    
    folder = os.path.join(base_dir, f'drawable-{density}')
    os.makedirs(folder, exist_ok=True)
    final_img.save(os.path.join(folder, 'ic_notification.png'))
    print(f"Saved {density}")

print("Done processing transparent logo.")
