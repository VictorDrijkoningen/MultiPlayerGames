"""Regenerate the Android launcher icons from assets/MPG_logo.png."""
from PIL import Image

src = Image.open('assets/MPG_logo.png')
bg = (8, 18, 38)  # the logo's own dark background color
for dpi, size in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96),
                  ('xxhdpi', 144), ('xxxhdpi', 192)]:
    canvas = Image.new('RGB', (size, size), bg)
    scaled = src.copy()
    scaled.thumbnail((round(size * 0.8), round(size * 0.8)))
    canvas.paste(scaled, ((size - scaled.width) // 2,
                          (size - scaled.height) // 2))
    canvas.save(f'android/app/src/main/res/mipmap-{dpi}/ic_launcher.png')
    print(f'mipmap-{dpi}: {canvas.size}')
