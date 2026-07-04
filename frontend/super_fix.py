from PIL import Image
import os

img = Image.open('assets/images/logo_icon.png').convert('RGBA')
data = img.getdata()
new_data = []
for item in data:
    r, g, b, a = item
    # Background is roughly 3, 10, 26
    if r < 20 and g < 30 and b < 50: 
        new_data.append((255, 255, 255, 0))
    else:
        new_data.append((255, 255, 255, 255))

img.putdata(new_data)
bbox = img.getbbox()
if bbox:
    img = img.crop(bbox)

out_dir = 'android/app/src/main/res/drawable'
os.makedirs(out_dir, exist_ok=True)
out_path = os.path.join(out_dir, 'ic_notification.png')
img.save(out_path)
print("Saved perfect silhouette to", out_path)
