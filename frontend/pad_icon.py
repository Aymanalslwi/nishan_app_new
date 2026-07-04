from PIL import Image
import os

img_path = 'assets/images/logo_icon.png'
out_path = 'assets/images/logo_icon_padded.png'

if not os.path.exists(img_path):
    print("Image not found")
    exit()

img = Image.open(img_path)
w, h = img.size

# We want the original image to take up about 60% of the new image size
# So new_size = old_size / 0.6
new_w = int(w / 0.6)
new_h = int(h / 0.6)

# The background color
bg_color = (3, 10, 26, 255) # #030A1A

new_img = Image.new('RGBA', (new_w, new_h), bg_color)
offset = ((new_w - w) // 2, (new_h - h) // 2)
new_img.paste(img, offset)
new_img.save(out_path)
print("Saved to", out_path)
