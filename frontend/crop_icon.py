from PIL import Image
import os

img_path = 'android/app/src/main/res/drawable/ic_notification.png'

try:
    img = Image.open(img_path).convert('RGBA')
    # Use alpha channel to find the bounding box of the actual drawing
    alpha = img.split()[-1]
    bbox = alpha.getbbox()

    if bbox:
        print(f"Original size: {img.size}")
        print(f"Bounding box: {bbox}")
        
        # Crop the image to just the logo
        cropped = img.crop(bbox)
        
        # Make it a perfect square
        w, h = cropped.size
        sq_size = max(w, h)
        final = Image.new('RGBA', (sq_size, sq_size), (0, 0, 0, 0))
        offset = ((sq_size - w) // 2, (sq_size - h) // 2)
        final.paste(cropped, offset, cropped)
        
        final.save(img_path)
        print(f"Successfully cropped and saved! New size: {final.size}")
    else:
        print("Image seems to be completely transparent.")
except Exception as e:
    print(f"Error: {e}")
