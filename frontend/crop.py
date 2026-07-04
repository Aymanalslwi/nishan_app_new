import os
from PIL import Image

def main():
    path = r"C:\Users\user\.gemini\antigravity-ide\brain\7498b51a-2ec2-4890-8ee3-658f66e44061\media__1781205419393.jpg"
    if not os.path.exists(path):
        print("File not found")
        return
    
    img = Image.open(path)
    print("Size:", img.size)
    
    # We will just guess the center crop coordinates for now, or resize it
    # Center big logo:
    w, h = img.size
    
    # Let's crop the center 500x500
    cx, cy = w // 2, h // 2
    size = int(w * 0.4)
    crop = img.crop((cx - size//2, cy - size//2, cx + size//2, cy + size//2))
    crop.save("assets/images/nishan_coin_temp.png")
    print("Saved nishan_coin_temp.png")

if __name__ == "__main__":
    main()
