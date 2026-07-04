import os
import re

replacements = {
    # AppColors definitions
    "0xFF14B8A6": "0xFFD4AF37", # Teal -> Gold
    "0xFF0F766E": "0xFFB8972E", # Dark Teal -> Dark Gold
    "0xFF10B981": "0xFFF5A623", # Emerald -> Vibrant Gold
    "0xFF06B6D4": "0xFFFFD700", # Cyan -> Bright Gold
    
    # Dark Mode Backgrounds -> Deep Royal Blue
    "0xFF020617": "0xFF010E24", # darkerBg
    "0xFF0B1220": "0xFF021B4A", # darkBg
    "0xFF0F1724": "0xFF032661", # darkSurface
    "0xFF1E293B": "0xFF0A3780", # darkElevated/Border
    
    # Light Mode Colors -> Royal Blue for primary
    "0xFF0D9488": "0xFF021B4A", # Light Primary -> Royal Blue
    
    # Hardcoded Animation Colors
    "0xFF00C9FF": "0xFFFFD700", 
    "0xFF92FE9D": "0xFFF5A623", 
    "0xFF00FFCC": "0xFFD4AF37", 
    "0xFFFF007F": "0xFF021B4A", 
    "0xFF7B00FF": "0xFF032661", 
    "0xFF2E7D32": "0xFFD4AF37", 
    "0xFF1976D2": "0xFF021B4A", 
    
    # Other miscellaneous green/teal colors
    "Colors.teal": "Colors.amber",
    "Colors.greenAccent": "Colors.amberAccent",
    "Colors.tealAccent": "Colors.amberAccent",
}

def replace_colors(directory):
    count = 0
    for root, dirs, files in os.walk(directory):
        for file in files:
            if file.endswith(".dart"):
                path = os.path.join(root, file)
                with open(path, 'r', encoding='utf-8') as f:
                    content = f.read()
                
                new_content = content
                for old, new in replacements.items():
                    new_content = new_content.replace(old, new)
                    
                if new_content != content:
                    with open(path, 'w', encoding='utf-8') as f:
                        f.write(new_content)
                    print(f"Updated {path}")
                    count += 1
    print(f"Total files updated: {count}")

if __name__ == '__main__':
    replace_colors(r"C:\Users\user\Desktop\aps\nishan_app_new\frontend\lib")
