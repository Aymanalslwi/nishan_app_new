from PIL import Image, ImageDraw
import os

print("Starting image processing...")
try:
    img = Image.open('assets/images/logo_icon.png').convert('RGBA')
    print(f"Image opened. Size: {img.size}")
    
    # We want a tight crop first. The background is ~ (3, 10, 26)
    w, h = img.size
    bg_color = (3, 10, 26)
    min_x, min_y, max_x, max_y = w, h, 0, 0
    
    # Subsample to speed up processing
    for x in range(0, w, 2):
        for y in range(0, h, 2):
            pixel = img.getpixel((x, y))
            r, g, b = pixel[:3]
            dist = abs(r - bg_color[0]) + abs(g - bg_color[1]) + abs(b - bg_color[2])
            if dist > 40:
                if x < min_x: min_x = x
                if y < min_y: min_y = y
                if x > max_x: max_x = x
                if y > max_y: max_y = y

    pad = int(max(max_x - min_x, max_y - min_y) * 0.05)
    min_x = max(0, min_x - pad)
    min_y = max(0, min_y - pad)
    max_x = min(w, max_x + pad)
    max_y = min(h, max_y + pad)

    cropped = img.crop((min_x, min_y, max_x, max_y))
    cw, ch = cropped.size
    sq_size = max(cw, ch)
    print(f"Cropped size: {sq_size}")

    final_sq = Image.new('RGBA', (sq_size, sq_size), bg_color + (255,))
    offset = ((sq_size - cw) // 2, (sq_size - ch) // 2)
    final_sq.paste(cropped, offset, cropped)

    mask = Image.new('L', (sq_size, sq_size), 0)
    draw = ImageDraw.Draw(mask)
    draw.ellipse((0, 0, sq_size, sq_size), fill=255)
    final_sq.putalpha(mask)

    border_width = max(2, int(sq_size * 0.02))
    final = Image.new('RGBA', (sq_size, sq_size), (0,0,0,0))
    final.paste(final_sq, (0,0), final_sq)
    border_draw = ImageDraw.Draw(final)
    border_draw.ellipse((border_width//2, border_width//2, sq_size - border_width//2, sq_size - border_width//2), outline=(212, 175, 55, 255), width=border_width)

    out_path = 'android/app/src/main/res/drawable/ic_large_notification.png'
    final.save(out_path)
    print(f"Saved successfully to {out_path}!")
except Exception as e:
    print(f"Error: {e}")
