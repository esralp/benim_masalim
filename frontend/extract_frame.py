import os
from PIL import Image

gif_path = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\assets\images\animated_bear.gif"
png_path = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\assets\images\static_bear.png"

try:
    with Image.open(gif_path) as im:
        im.seek(0) # İlk frame
        im.save(png_path)
    print("Successfully created static_bear.png")
except Exception as e:
    print(f"Error: {e}")
