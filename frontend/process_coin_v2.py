from PIL import Image, ImageDraw
import sys
import os

def make_circle_transparent(image_path, output_path):
    try:
        img = Image.open(image_path).convert("RGBA")
        w, h = img.size
        size = min(w, h)
        left = (w - size) // 2
        top = (h - size) // 2
        right = left + size
        bottom = top + size
        img = img.crop((left, top, right, bottom))
        
        if size > 512:
            img = img.resize((512, 512), Image.Resampling.LANCZOS)
            size = 512
            
        mask = Image.new("L", (size, size), 0)
        draw = ImageDraw.Draw(mask)
        padding = size * 0.02
        draw.ellipse((padding, padding, size - padding, size - padding), fill=255)
        
        img.putalpha(mask)
        
        img.save(output_path)
        print("Success:", output_path)
    except Exception as e:
        print("Error:", str(e))

if __name__ == "__main__":
    src = r"C:\Users\user\.gemini\antigravity-ide\brain\7498b51a-2ec2-4890-8ee3-658f66e44061\media__1781215822085.png"
    dest = r"c:\Users\user\Desktop\aps\nishan_app_new\frontend\assets\images\nishan_coin_v2.png"
    if not os.path.exists(src):
        print("Source file does not exist!")
    else:
        make_circle_transparent(src, dest)
