from PIL import Image
img = Image.open('android/app/src/main/res/drawable/ic_notification.png')
print(f"Size: {img.size}")
alpha = img.split()[-1]
print(f"Bbox: {alpha.getbbox()}")
