from PIL import Image, ImageDraw
import os

img_path = 'assets/images/logo_icon.png'
img = Image.open(img_path).convert('RGBA')
w, h = img.size

bg_color = (3, 10, 26)
min_x, min_y, max_x, max_y = w, h, 0, 0
pixels = img.load()
for x in range(w):
    for y in range(h):
        r, g, b, a = pixels[x, y]
        dist = abs(r - bg_color[0]) + abs(g - bg_color[1]) + abs(b - bg_color[2])
        if dist > 40 and a > 0:
            if x < min_x: min_x = x
            if y < min_y: min_y = y
            if x > max_x: max_x = x
            if y > max_y: max_y = y

cw = max_x - min_x
ch = max_y - min_y
pad = int(max(cw, ch) * 0.05)
min_x = max(0, min_x - pad)
min_y = max(0, min_y - pad)
max_x = min(w, max_x + pad)
max_y = min(h, max_y + pad)

cropped = img.crop((min_x, min_y, max_x, max_y))
cw, ch = cropped.size
sq_size = max(cw, ch)

final_sq = Image.new('RGBA', (sq_size, sq_size), bg_color + (255,))
offset = ((sq_size - cw) // 2, (sq_size - ch) // 2)
final_sq.paste(cropped, offset, cropped)

# Make it a circle
mask = Image.new('L', (sq_size, sq_size), 0)
draw = ImageDraw.Draw(mask)
draw.ellipse((0, 0, sq_size, sq_size), fill=255)
final_sq.putalpha(mask)

# Add gold border
border_width = max(2, int(sq_size * 0.02))
final_with_border = Image.new('RGBA', (sq_size, sq_size), (0,0,0,0))
final_with_border.paste(final_sq, (0,0), final_sq)
border_draw = ImageDraw.Draw(final_with_border)
border_draw.ellipse((border_width//2, border_width//2, sq_size - border_width//2, sq_size - border_width//2), outline=(212, 175, 55, 255), width=border_width)

out_dir = 'android/app/src/main/res/drawable'
os.makedirs(out_dir, exist_ok=True)
out_path = os.path.join(out_dir, 'ic_large_notification.png')
final_with_border.save(out_path)
print("Saved circular large icon with gold border!")
