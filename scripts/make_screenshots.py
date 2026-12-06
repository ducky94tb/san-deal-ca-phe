"""Builds captioned store screenshots from raw device captures.

    python3 scripts/make_screenshots.py [RAW_DIR] [OUT_DIR]

RAW_DIR (default docs/store/screenshots/raw) holds a_*.png from the Android
emulator (1080x2400) and i_*.png from the iPhone 16 Pro Max simulator
(1320x2868). Writes OUT_DIR/play/NN-name.png at 1080x1920 (Play allows at most
2:1, which raw 20:9 captures exceed) and OUT_DIR/appstore/NN-name.png at
1320x2868 (App Store 6.9" size).
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

RED = (178, 40, 48)
DARK = (120, 22, 30)
WHITE = (255, 255, 255)
YELLOW = (255, 209, 102)
BOLD = '/System/Library/Fonts/Supplemental/Arial Bold.ttf'

# (name, caption, highlight, android raw, iphone raw, crop of the raw as
# fractions (top, bottom) per store, or None for the whole screen)
SHOTS = [
    ('deals', 'Deal đồ uống hời', 'gom một chỗ', 'a_home', 'i_home', None),
    ('filter', 'Chỉ hiện deal', 'bạn dùng được', 'a_settings', 'i_settings', None),
    ('detail', 'Sao chép mã, xem hạn', 'một chạm', 'a_detail', 'i_detail', None),
    ('saved', 'Lưu deal,', 'nhắc trước khi hết hạn', 'a_saved', 'i_saved', None),
    ('savings', 'Tháng này bạn', 'tiết kiệm bao nhiêu?', 'a_savings', None, None),
    ('widget', 'Deal hời ngay', 'trên màn hình chính', 'a_widget', 'i_widget',
     # Raw widget shots are already cropped to the widget (no other apps).
     {'play': (0.0, 1.0), 'appstore': (0.0, 1.0)}),
]


def rounded(im, radius):
    mask = Image.new('L', im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *im.size), radius, fill=255)
    out = Image.new('RGBA', im.size)
    out.paste(im, (0, 0), mask)
    return out


def compose(raw, size, caption, highlight, crop):
    w, h = size
    canvas = Image.new('RGB', size, RED)
    d = ImageDraw.Draw(canvas)
    # Soft diagonal band for depth.
    d.polygon([(0, int(h * 0.62)), (w, int(h * 0.42)), (w, h), (0, h)], fill=DARK)

    top = int(h * 0.045)
    for text, color, scale in ((caption, WHITE, 0.068), (highlight, YELLOW, 0.068)):
        font = ImageFont.truetype(BOLD, int(w * scale))
        tw = d.textlength(text, font=font)
        d.text(((w - tw) / 2, top), text, font=font, fill=color)
        top += int(w * scale * 1.25)

    shot = Image.open(raw).convert('RGB')
    if crop:
        a, b = crop
        shot = shot.crop((0, int(shot.height * a), shot.width, int(shot.height * b)))
    area_top = top + int(h * 0.03)
    max_w, max_h = int(w * 0.84), h - area_top - int(h * 0.03)
    k = min(max_w / shot.width, max_h / shot.height)
    shot = shot.resize((int(shot.width * k), int(shot.height * k)), Image.LANCZOS)
    shot = rounded(shot, int(w * 0.05))
    x = (w - shot.width) // 2
    y = area_top if not crop else area_top + (max_h - shot.height) // 3
    shadow = Image.new('RGBA', size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x + 8, y + 14, x + shot.width + 8, y + shot.height + 14), int(w * 0.05), fill=(0, 0, 0, 70))
    canvas.paste(shadow, (0, 0), shadow)
    canvas.paste(shot, (x, y), shot)
    return canvas


def main():
    raw_dir = sys.argv[1] if len(sys.argv) > 1 else 'docs/store/screenshots/raw'
    out_dir = sys.argv[2] if len(sys.argv) > 2 else 'docs/store/screenshots'
    for store, size, col in (('play', (1080, 1920), 3), ('appstore', (1320, 2868), 4)):
        os.makedirs(os.path.join(out_dir, store), exist_ok=True)
        n = 0
        for name, caption, highlight, a, i, crop in SHOTS:
            raw = a if store == 'play' else i
            if raw is None:
                continue
            n += 1
            path = os.path.join(raw_dir, raw + '.png')
            out = os.path.join(out_dir, store, f'{n:02d}-{name}.png')
            compose(path, size, caption, highlight, crop and crop[store]).save(out, optimize=True)
            print(out)


if __name__ == '__main__':
    main()
