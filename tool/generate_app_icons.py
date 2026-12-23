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

# Web/PWA icons (referenced by web/manifest.json and web/index.html).
# Maskable versions keep the logo within the central safe zone so round or
# squircle masks never crop it.
for size in (192, 512):
    for suffix, scale in [('', 0.8), ('-maskable', 0.6)]:
        canvas = Image.new('RGB', (size, size), bg)
        scaled = src.copy()
        scaled.thumbnail((round(size * scale), round(size * scale)))
        canvas.paste(scaled, ((size - scaled.width) // 2,
                              (size - scaled.height) // 2))
        canvas.save(f'web/icons/Icon{suffix}-{size}.png')
        print(f'web/icons/Icon{suffix}-{size}.png: {canvas.size}')

favicon = Image.new('RGB', (64, 64), bg)
scaled = src.copy()
scaled.thumbnail((51, 51))
favicon.paste(scaled, ((64 - scaled.width) // 2, (64 - scaled.height) // 2))
favicon.save('web/favicon.png')
print('web/favicon.png: (64, 64)')
