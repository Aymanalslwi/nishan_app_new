from PIL import Image
import os

print("Processing white silhouette...")
try:
    img = Image.open('assets/images/logo.png').convert('RGBA')
    w, h = img.size

    bg_color = (3, 10, 26)
    min_x, min_y, max_x, max_y = w, h, 0, 0
    pixels = img.load()

    new_data = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = pixels[x, y]
            dist = abs(r - bg_color[0]) + abs(g - bg_color[1]) + abs(b - bg_color[2])
            if dist > 50 and a > 0: 
                new_data.append((255, 255, 255, 255)) 
                if x < min_x: min_x = x
                if y < min_y: min_y = y
                if x > max_x: max_x = x
                if y > max_y: max_y = y
            else:
                new_data.append((255, 255, 255, 0))

    img.putdata(new_data)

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
    final_sq = Image.new('RGBA', (sq_size, sq_size), (255, 255, 255, 0))
    offset = ((sq_size - cw) // 2, (sq_size - ch) // 2)
    final_sq.paste(cropped, offset, cropped)

    # Overwrite the existing ic_notification.png
    out_dir = 'android/app/src/main/res/drawable'
    os.makedirs(out_dir, exist_ok=True)
    out_path = os.path.join(out_dir, 'ic_notification.png')
    final_sq.save(out_path)
    print(f"Saved perfect white silhouette to {out_path}!")
except Exception as e:
    print(f"Error: {e}")
