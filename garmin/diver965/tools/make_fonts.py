"""Generates the bitmap fonts and the launcher icon in their exact final size.

Font: Barlow (SIL Open Font License 1.1), see resources/fonts/OFL.txt
Usage: python3 make_fonts.py <folder with barlow-latin-500/600-normal.woff2>
Glyphs are drawn 8x larger from the outlines and averaged down once, so the
edges are smooth and nothing is ever scaled on the watch.
"""
import io, math, os, sys
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

SRC, SS = sys.argv[1], 8
RES = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'resources')

def face(weight, size):
    f = TTFont(f'{SRC}/barlow-latin-{weight}-normal.woff2'); f.flavor = None
    b = io.BytesIO(); f.save(b); b.seek(0)
    return ImageFont.truetype(b, size * SS, layout_engine=ImageFont.Layout.BASIC)

def write(name, size, line, base, glyphs):
    """glyphs: (char, image or None, xoffset, yoffset, xadvance)"""
    w = sum((g[1].width if g[1] else 0) + 2 for g in glyphs) + 2
    h = max(g[1].height for g in glyphs if g[1]) + 4
    sheet, x, rows = Image.new('L', (w, h), 0), 2, []
    for ch, im, xo, yo, adv in glyphs:
        gw, gh = im.size if im else (0, 0)
        if im: sheet.paste(im, (x, 2))
        rows.append(f'char id={ord(ch)} x={x if im else 0} y={2 if im else 0} width={gw} height={gh} xoffset={xo} yoffset={yo} xadvance={adv} page=0 chnl=15')
        x += gw + 2 if im else 0
    sheet.save(f'{RES}/fonts/{name}.png')  # greyscale = coverage
    with open(f'{RES}/fonts/{name}.fnt', 'w') as f:
        f.write(f'info face="Barlow" size={size} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0\n'
                f'common lineHeight={line} base={base} scaleW={w} scaleH={h} pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4\n'
                f'page id=0 file="{name}.png"\nchars count={len(rows)}\n' + '\n'.join(rows) + '\n')

def text_font(name, weight, size, chars, track=0, space=0.2):
    """Line box = cap height exactly, so vertical centring on the watch is pixel exact."""
    f = face(weight, size)
    top = f.getbbox('0', anchor='ls')[1]
    cap = math.ceil(-top / SS)
    glyphs = []
    for ch in chars:
        adv = round(f.getlength(ch) / SS) + track
        if ch == ' ': glyphs.append((ch, None, 0, 0, round(size * space))); continue
        l, t, r, b = f.getbbox(ch, anchor='ls')
        x0, y0 = math.floor(l / SS), math.floor(t / SS)
        x1, y1 = math.ceil(r / SS), math.ceil(b / SS)
        big = Image.new('L', ((x1 - x0) * SS, (y1 - y0) * SS), 0)
        ImageDraw.Draw(big).text((-x0 * SS, -y0 * SS), ch, 255, font=f, anchor='ls')
        glyphs.append((ch, big.resize((x1 - x0, y1 - y0), Image.BOX), x0, cap + y0, adv))
    write(name, size, cap, cap, glyphs)
    print(name, 'cap height', cap, 'px')

def bezel_font(name, weight, size, radius, box=44):
    """Glyph '1'..'5' = bezel numeral 10..50 already rotated, so no bitmap is rotated on the watch."""
    f, glyphs = face(weight, size), []
    for i in range(1, 6):
        a = math.radians(i * 60)
        cx, cy = 227 + radius * math.sin(a), 227 - radius * math.cos(a)
        fx, fy = cx - round(cx), cy - round(cy)          # keep the sub-pixel rest inside the glyph
        big = Image.new('L', (box * SS, box * SS), 0)
        s = str(i * 10); l, t, r, b = f.getbbox(s, anchor='ls')
        c = box * SS / 2
        ImageDraw.Draw(big).text((c - (l + r) / 2, c - (t + b) / 2), s, 255, font=f, anchor='ls')
        big = big.rotate(-i * 60, Image.BICUBIC, translate=(round(fx * SS), round(fy * SS)))
        glyphs.append((str(i), big.resize((box, box), Image.BOX), 0, 0, box))
    write(name, size, box, box, glyphs)

def icon():
    n, k = 65, 8; im = Image.new('RGB', (n * k, n * k), (0, 0, 0)); d = ImageDraw.Draw(im); c = n * k / 2
    p = lambda r, a: (c + r * k * math.sin(math.radians(a)), c - r * k * math.cos(math.radians(a)))
    for h in range(1, 12):
        x, y = p(26, h * 30); r = 2.6 * k; d.ellipse((x - r, y - r, x + r, y + r), fill=(239, 231, 206))
    d.polygon([(c - 6 * k, 3 * k), (c + 6 * k, 3 * k), (c, 14 * k)], fill=(239, 231, 206))
    d.line([p(0, 0), p(14, 304)], fill=(239, 231, 206), width=5 * k)
    d.line([p(0, 0), p(21, 48)], fill=(239, 231, 206), width=4 * k)
    d.ellipse((c - 4 * k, c - 4 * k, c + 4 * k, c + 4 * k), fill=(173, 174, 173))
    im.resize((n, n), Image.BOX).save(f'{RES}/drawables/launcher.png')

text_font('value', 600, 33, '0123456789- ')
text_font('label', 500, 19, 'KROYCAL', track=2)
bezel_font('bezel', 600, 29, 207)
icon()
