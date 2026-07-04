import sys
from PIL import Image

def pad_image(input_path, output_path, padding_factor=0.6):
    try:
        img = Image.open(input_path).convert("RGBA")
        width, height = img.size
        
        # Calculate new size
        new_width = int(width * (1 + padding_factor))
        new_height = int(height * (1 + padding_factor))
        
        # Create new image with fully transparent background (0, 0, 0, 0)
        new_img = Image.new("RGBA", (new_width, new_height), (0, 0, 0, 0))
        
        # Paste original image in the center
        offset_x = (new_width - width) // 2
        offset_y = (new_height - height) // 2
        
        # Use img as mask to preserve alpha if it has transparency,
        # but if it doesn't, it just pastes it.
        new_img.paste(img, (offset_x, offset_y))
        
        new_img.save(output_path, "PNG")
        print(f"Successfully padded image with transparent background saved to {output_path}")
    except Exception as e:
        print(f"Error: {e}")
        sys.exit(1)

if __name__ == "__main__":
    pad_image("assets/images/logo.png", "assets/images/splash_padded.png", padding_factor=0.6)
