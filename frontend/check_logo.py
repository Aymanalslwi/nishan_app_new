from PIL import Image
try:
    img = Image.open('assets/images/logo.png')
    print('Format:', img.format)
    print('Mode:', img.mode)
    print('Size:', img.size)
    if img.mode == 'RGBA':
        print('Corner pixel (10, 10):', img.getpixel((10, 10)))
    else:
        print('No alpha channel')
except Exception as e:
    print('Error:', e)
