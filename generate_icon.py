#!/usr/bin/env python3
"""
Generate UniTrack app icon — graduation cap (white) on purple/indigo gradient background.
Run: python3 generate_icon.py
"""

import os
import sys

try:
    from PIL import Image, ImageDraw
except ImportError:
    os.system(f'{sys.executable} -m pip install Pillow --break-system-packages -q')
    from PIL import Image, ImageDraw


def make_gradient_bg(size):
    """Diagonal gradient: top-left #6B5CE7 (violet) → bottom-right #4A3FA8 (deep indigo)."""
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    pixels = img.load()
    r1, g1, b1 = 0x6B, 0x5C, 0xE7
    r2, g2, b2 = 0x4A, 0x3F, 0xA8
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            r = int(r1 + (r2 - r1) * t)
            g = int(g1 + (g2 - g1) * t)
            b = int(b1 + (b2 - b1) * t)
            pixels[x, y] = (r, g, b, 255)
    return img


def draw_cap(draw, cx, cy, size):
    """Draw a white graduation mortarboard centred at (cx, cy)."""
    s = size / 1024.0
    white = (255, 255, 255, 255)

    # Board (flat diamond / rhombus on top)
    board_w  = int(520 * s)
    board_h  = int(180 * s)
    board_cy = int(cy - 80 * s)

    board_pts = [
        (cx,                   board_cy - board_h // 2),
        (cx + board_w // 2,    board_cy),
        (cx,                   board_cy + board_h // 2),
        (cx - board_w // 2,    board_cy),
    ]
    draw.polygon(board_pts, fill=white)

    # Cap body (trapezoid)
    body_top_w = int(340 * s)
    body_bot_w = int(260 * s)
    body_top_y = int(board_cy + board_h // 2 - 8 * s)
    body_bot_y = int(board_cy + board_h // 2 + 155 * s)

    body_pts = [
        (cx - body_top_w // 2, body_top_y),
        (cx + body_top_w // 2, body_top_y),
        (cx + body_bot_w // 2, body_bot_y),
        (cx - body_bot_w // 2, body_bot_y),
    ]
    draw.polygon(body_pts, fill=white)

    # Tassel (right side of board)
    tx    = cx + board_w // 2 - int(12 * s)
    ty0   = board_cy
    ty1   = int(board_cy + 190 * s)
    lw    = max(2, int(10 * s))
    tr    = max(4, int(18 * s))
    draw.line([(tx, ty0), (tx, ty1)], fill=white, width=lw)
    draw.ellipse([tx - tr, ty1 - tr, tx + tr, ty1 + tr], fill=white)
    for dx in [-tr // 2, 0, tr // 2]:
        draw.line(
            [(tx + dx, ty1 + tr), (tx + dx, ty1 + tr + int(45 * s))],
            fill=white, width=max(1, int(6 * s))
        )


def generate_icon(size, arrondi=True):
    """Icône carrée. iOS applique son propre masque : elle doit être pleine."""
    if not arrondi:
        grande = make_gradient_bg(1024)
        draw_cap(ImageDraw.Draw(grande), 512, 512, 1024)
        return grande.convert('RGB').resize((size, size), Image.LANCZOS)

    base = make_gradient_bg(size)
    mask = Image.new('L', (size, size), 0)
    r = int(size * 0.22)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size - 1, size - 1], radius=r, fill=255)

    result = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    result.paste(base, mask=mask)

    draw_cap(ImageDraw.Draw(result), size // 2, size // 2, size)
    return result


def logo_blanc():
    """Toque seule, sur fond transparent."""
    toile = Image.new('RGBA', (1024, 1024), (255, 255, 255, 0))
    draw_cap(ImageDraw.Draw(toile), 512, 512, 1024)
    return toile


BASE = os.path.dirname(os.path.abspath(__file__))

ANDROID = {
    'android/app/src/main/res/mipmap-mdpi/ic_launcher.png':    48,
    'android/app/src/main/res/mipmap-hdpi/ic_launcher.png':    72,
    'android/app/src/main/res/mipmap-xhdpi/ic_launcher.png':   96,
    'android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png':  144,
    'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png': 192,
}

IOS = {
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@1x.png':    20,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@2x.png':    40,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@3x.png':    60,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@1x.png':    29,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@2x.png':    58,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@3x.png':    87,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@1x.png':    40,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@2x.png':    80,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@3x.png':   120,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@2x.png':   120,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png':   180,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@1x.png':    76,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@2x.png':   152,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-83.5x83.5@2x.png': 167,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png': 1024,
}

WEB = {
    'web/favicon.png':                  32,
    'web/icons/Icon-192.png':          192,
    'web/icons/Icon-512.png':          512,
    'web/icons/Icon-maskable-192.png': 192,
    'web/icons/Icon-maskable-512.png': 512,
}

MACOS = {
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_16.png':   16,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_32.png':   32,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_64.png':   64,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_128.png':  128,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_256.png':  256,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_512.png':  512,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_1024.png': 1024,
}

all_icons = {**ANDROID, **IOS, **WEB, **MACOS}

for rel_path, px in all_icons.items():
    full_path = os.path.join(BASE, rel_path)
    os.makedirs(os.path.dirname(full_path), exist_ok=True)
    icon = generate_icon(px, arrondi=rel_path not in IOS and 'maskable' not in rel_path)
    icon.save(full_path, 'PNG')
    print(f'✓  {rel_path}  ({px}x{px})')

# Icône adaptative Android (108 dp, dont 72 visibles) et logos de lancement.
RES = os.path.join(BASE, 'android/app/src/main/res')
LANCEMENT = os.path.join(BASE, 'ios/Runner/Assets.xcassets/LaunchImage.imageset')
logo = logo_blanc()
toque = logo.crop((232, 322, 792, 706))
for nom, k in {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}.items():
    cote = int(108 * k)
    taille = int(cote * 0.78)
    avant = Image.new('RGBA', (cote, cote), (255, 255, 255, 0))
    avant.paste(logo.resize((taille, taille), Image.LANCZOS), ((cote - taille) // 2,) * 2)
    avant.save(f'{RES}/mipmap-{nom}/ic_launcher_foreground.png')
    make_gradient_bg(cote).convert('RGB').save(f'{RES}/mipmap-{nom}/ic_launcher_background.png')
    os.makedirs(f'{RES}/drawable-{nom}', exist_ok=True)
    toque.resize((int(168 * k), int(115 * k)), Image.LANCZOS).save(f'{RES}/drawable-{nom}/launch_logo.png')
for suffixe, k in {'': 1, '@2x': 2, '@3x': 3}.items():
    toque.resize((168 * k, 115 * k), Image.LANCZOS).save(f'{LANCEMENT}/LaunchImage{suffixe}.png')

print('\n✅ Toutes les icônes générées avec succès!')
