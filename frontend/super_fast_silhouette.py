from PIL import Image
import os

img = Image.open('assets/images/logo.png').convert('RGB')
gray = img.convert('L')
mask = gray.point(lambda p: 255 if p > 25 else 0, mode='1')
bbox = mask.getbbox()
cropped_mask = mask.crop(bbox)

w, h = cropped_mask.size
sq_size = max(w, h)
final = Image.new('RGBA', (sq_size, sq_size), (255, 255, 255, 0))

white_fill = Image.new('RGBA', (w, h), (255, 255, 255, 255))
white_fill.putalpha(cropped_mask.convert('L'))

offset = ((sq_size - w) // 2, (sq_size - h) // 2)
final.paste(white_fill, offset, white_fill)

pad = int(sq_size * 0.05)
final_padded = Image.new('RGBA', (sq_size + pad*2, sq_size + pad*2), (255, 255, 255, 0))
final_padded.paste(final, (pad, pad), final)

out_dir = 'android/app/src/main/res/drawable'
os.makedirs(out_dir, exist_ok=True)
out_path = os.path.join(out_dir, 'ic_notification.png')
final_padded.save(out_path)
print("Saved perfect fast silhouette!")
