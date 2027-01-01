#!/usr/bin/env python3
"""Erzeugt die App-Symbole der Kassa (1.23.0): je Ausgabe eine eigene Farbe
und ein eigenes Zeichen, damit man Kassa Imbiss und Kassa Gastro am Tablet
sofort unterscheidet.

  ic_launcher         Entwicklung ohne Ausgabe: Bon auf Petrol
  ic_launcher_imbiss  Burger auf Petrol
  ic_launcher_gastro  Besteck auf Terrakotta

Die Zeichen kommen aus der Schrift Lucide (dieselben Zeichen wie in der App).
Aufruf: python3 tool/make_launcher_icons.py
"""
import glob
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'app/android/app/src/main/res')
FONT = sorted(glob.glob(os.path.expanduser(
    '~/.pub-cache/hosted/pub.dev/lucide_icons_flutter-*/assets/build_font/LucideVariable-w500.ttf')))[-1]

ICONS = {
    # Name: (Hintergrund, Zeichen aus lucide_icons.dart)
    'ic_launcher': ('#0F766E', 58796),         # receiptText
    'ic_launcher_imbiss': ('#0F766E', 58981),  # hamburger
    'ic_launcher_gastro': ('#B45309', 58103),  # utensilsCrossed
}
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
SS = 4  # Überabtastung für glatte Kanten


def glyph(size_px, code, frac):
    """Weißes Zeichen, zentriert, [frac] der Kantenlänge hoch."""
    big = size_px * SS
    img = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    font = ImageFont.truetype(FONT, int(big * frac))
    ch = chr(code)
    l, t, r, b = d.textbbox((0, 0), ch, font=font)
    d.text(((big - (r - l)) / 2 - l, (big - (b - t)) / 2 - t), ch, font=font, fill='white')
    return img.resize((size_px, size_px), Image.LANCZOS)


def legacy(size_px, color, code):
    """Altes Symbol (Android 7 und älter): runde Kachel mit Zeichen."""
    big = size_px * SS
    img = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    m = int(big * 0.04)
    ImageDraw.Draw(img).rounded_rectangle((m, m, big - m, big - m), radius=int(big * 0.22), fill=color)
    img = img.resize((size_px, size_px), Image.LANCZOS)
    img.alpha_composite(glyph(size_px, code, 0.56))
    return img


for name, (color, code) in ICONS.items():
    for dens, f in DENSITIES.items():
        folder = os.path.join(RES, f'mipmap-{dens}')
        os.makedirs(folder, exist_ok=True)
        legacy(round(48 * f), color, code).save(os.path.join(folder, f'{name}.png'))
        # Vordergrund der anpassbaren Symbole: 108 dp, Zeichen in der sicheren Mitte.
        glyph(round(108 * f), code, 0.40).save(os.path.join(folder, f'{name}_foreground.png'))
    anydpi = os.path.join(RES, 'mipmap-anydpi-v26')
    os.makedirs(anydpi, exist_ok=True)
    with open(os.path.join(anydpi, f'{name}.xml'), 'w') as fh:
        fh.write(f'''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/{name}_background"/>
    <foreground android:drawable="@mipmap/{name}_foreground"/>
    <monochrome android:drawable="@mipmap/{name}_foreground"/>
</adaptive-icon>
''')

with open(os.path.join(RES, 'values/ic_launcher_colors.xml'), 'w') as fh:
    fh.write('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n')
    for name, (color, _) in ICONS.items():
        fh.write(f'    <color name="{name}_background">{color}</color>\n')
    fh.write('</resources>\n')
print('ok')
