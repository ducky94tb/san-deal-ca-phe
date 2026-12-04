# Draws the app icon set (iOS/legacy icon, Android adaptive layers).
# Usage: python3 scripts/make_icon.py app/assets/icon && (cd app && dart run flutter_launcher_icons)
import sys
from PIL import Image, ImageDraw, ImageChops

OUT = sys.argv[1]
S = 4
N = 1024 * S
RED_A, RED_B = (214, 66, 52), (140, 24, 34)
YELLOW = (255, 200, 61)
WHITE = (255, 255, 255, 255)
CLEAR = (0, 0, 0, 0)

def gradient():
    M = int(N * 1.5)
    g = Image.new('RGB', (M, M))
    d = ImageDraw.Draw(g)
    for i in range(M):
        t = i / M
        d.line([(0, i), (M, i)], fill=tuple(int(a + (b - a) * t) for a, b in zip(RED_A, RED_B)))
    g = g.rotate(35, resample=Image.BICUBIC)
    o = (M - N) // 2
    return g.crop((o, o, o + N, o + N))

def tag_images(cut):
    """Tag fill and a slightly larger silhouette (for the gap around it),
    both in full-canvas coordinates, centred at 512."""
    cx = cy = 512
    w, h, gap = 330, 210, 22
    fill = Image.new('RGBA', (N, N), CLEAR)
    d = ImageDraw.Draw(fill)
    d.rounded_rectangle([((cx-w/2)*S, (cy-h/2)*S), ((cx+w/2)*S, (cy+h/2)*S)], radius=36*S,
                        fill=(*YELLOW, 255) if cut else WHITE)
    hx, hr = cx - w/2 + 52, 20
    d.ellipse([((hx-hr)*S, (cy-hr)*S), ((hx+hr)*S, (cy+hr)*S)], fill=CLEAR)
    pc = (*cut, 255) if cut else CLEAR
    px = cx + 38
    for ox, oy in [(-52, -42), (52, 42)]:
        r = 26
        d.ellipse([((px+ox-r)*S, (cy+oy-r)*S), ((px+ox+r)*S, (cy+oy+r)*S)], fill=pc)
    d.line([((px+62)*S, (cy-70)*S), ((px-62)*S, (cy+70)*S)], fill=pc, width=26*S)
    halo = Image.new('L', (N, N), 0)
    ImageDraw.Draw(halo).rounded_rectangle(
        [((cx-w/2-gap)*S, (cy-h/2-gap)*S), ((cx+w/2+gap)*S, (cy+h/2+gap)*S)],
        radius=(36+gap)*S, fill=255)
    rot = lambda im: im.rotate(22, resample=Image.BICUBIC, center=(cx*S, cy*S))
    return rot(fill), rot(halo)

def art(band, cut):
    """Cup with sleeve and a price tag, in 1024 design space."""
    L = Image.new('RGBA', (N, N), CLEAR)
    d = ImageDraw.Draw(L)
    sc = lambda pts: [(x*S, y*S) for x, y in pts]
    d.polygon(sc([(285, 330), (655, 330), (610, 820), (330, 820)]), fill=WHITE)
    d.rounded_rectangle(sc([(250, 262), (690, 338)]), radius=26*S, fill=WHITE)
    d.rounded_rectangle(sc([(320, 214), (620, 270)]), radius=22*S, fill=WHITE)
    d.polygon(sc([(307, 480), (633, 480), (622, 610), (318, 610)]),
              fill=(*band, 255) if band else CLEAR)
    fill, halo = tag_images(cut)
    off = ((705 - 512) * S, (700 - 512) * S)
    tagl = Image.new('RGBA', (N, N), CLEAR); tagl.paste(fill, off, fill)
    halol = Image.new('L', (N, N), 0); halol.paste(halo, off)
    # cut the gap around the tag out of the cup, then lay the tag on top
    L.putalpha(ImageChops.subtract(L.getchannel('A'), halol))
    L.alpha_composite(tagl)
    return L

def place(layer, scale, cx, cy):
    """Scale the art about its visual centre (520, 515) and put it at cx, cy."""
    small = layer.resize((int(N*scale), int(N*scale)), Image.LANCZOS)
    out = Image.new('RGBA', (N, N), CLEAR)
    out.paste(small, (int((cx - 520*scale)*S), int((cy - 515*scale)*S)), small)
    return out

def save(img, name):
    img.resize((1024, 1024), Image.LANCZOS).save(f'{OUT}/{name}')

bg = gradient()
full = bg.convert('RGBA')
full.alpha_composite(place(art(RED_B, RED_B), 0.95, 512, 512))
save(full.convert('RGB'), 'icon.png')
save(place(art(RED_B, RED_B), 0.78, 512, 512), 'icon_foreground.png')
save(place(art(None, None), 0.78, 512, 512), 'icon_monochrome.png')
save(bg, 'icon_background.png')

# Google Play feature graphic (1024x500): python3 scripts/make_icon.py <icon dir> <png>
if len(sys.argv) > 2:
    from PIL import ImageFont
    W, H = 1024 * S, 500 * S
    fg = gradient().resize((W, W)).crop((0, (W - H) // 2, W, (W + H) // 2)).convert('RGBA')
    a = place(art(RED_B, RED_B), 0.6, 240, 512)
    fg.alpha_composite(a.crop((0, 262 * S, N, 762 * S)))
    d = ImageDraw.Draw(fg)
    font = lambda size: ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial Bold.ttf', size * S)
    d.text((440 * S, 150 * S), 'Săn Deal', font=font(86), fill=WHITE)
    d.text((444 * S, 262 * S), 'Deal cà phê, trà sữa hời', font=font(38), fill=WHITE)
    d.text((444 * S, 312 * S), 'chỉ deal bạn dùng được', font=font(38), fill=(*YELLOW, 255))
    fg.convert('RGB').resize((1024, 500), Image.LANCZOS).save(sys.argv[2])
