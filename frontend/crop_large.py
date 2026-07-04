from PIL import Image
import os

img_path = 'assets/images/logo_icon.png'
img = Image.open(img_path).convert('RGB')
w, h = img.size

bg_color = (3, 10, 26)
min_x, min_y, max_x, max_y = w, h, 0, 0

# Scan for pixels different from background
pixels = img.load()
for x in range(w):
    for y in range(h):
        r, g, b = pixels[x, y]
        dist = abs(r - bg_color[0]) + abs(g - bg_color[1]) + abs(b - bg_color[2])
        if dist > 40: # threshold to ignore noise
            if x < min_x: min_x = x
            if y < min_y: min_y = y
            if x > max_x: max_x = x
            if y > max_y: max_y = y

print(f"Original bounding box: {min_x}, {min_y}, {max_x}, {max_y}")

# Calculate width and height
cw = max_x - min_x
ch = max_y - min_y

# Add a tiny padding (5%)
pad = int(max(cw, ch) * 0.05)
min_x = max(0, min_x - pad)
min_y = max(0, min_y - pad)
max_x = min(w, max_x + pad)
max_y = min(h, max_y + pad)

cropped = img.crop((min_x, min_y, max_x, max_y))

# Make it a perfect square
cw, ch = cropped.size
sq_size = max(cw, ch)
final_img = Image.new('RGB', (sq_size, sq_size), bg_color)
offset = ((sq_size - cw) // 2, (sq_size - ch) // 2)
final_img.paste(cropped, offset)

# Save
out_dir = 'android/app/src/main/res/drawable'
os.makedirs(out_dir, exist_ok=True)
out_path = os.path.join(out_dir, 'ic_large_notification.png')
final_img.save(out_path)

print(f"Saved cropped image to {out_path} with size {sq_size}x{sq_size}")
