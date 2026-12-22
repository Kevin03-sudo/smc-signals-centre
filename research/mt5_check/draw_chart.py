# Draws research/mt5_check sim's chart export (SIM_CHART_JSON) as a picture: candles, the EA's zones, levels and panel.
# Fonts differ from MetaTrader's (Segoe UI on Windows), so text widths are close, not exact.
import json, sys
from PIL import Image, ImageDraw, ImageFont
d = json.load(open(sys.argv[1])); out = sys.argv[2]
W, H, SC = d['W'], d['H'], 2
PRICE_W = 70                                   # MetaTrader's price scale on the right
img = Image.new('RGB', ((W + PRICE_W) * SC, H * SC), (0, 0, 0)); g = ImageDraw.Draw(img)
FN = '/usr/share/fonts/opentype/inter/Inter-Regular.otf'; FB = '/usr/share/fonts/opentype/inter/Inter-SemiBold.otf'
DPI = d.get('dpi', 96)                         # Windows display scaling: text is drawn at size x dpi / 72 pixels
def font(sz, bold=False): return ImageFont.truetype(FB if bold else FN, int(sz * DPI / 72 * SC))
def col(c): return (c & 255, (c >> 8) & 255, (c >> 16) & 255)
hi, lo = d['hi'], d['lo']
Y = lambda v: (hi - v) / (hi - lo) * H
bw = W * 0.78 / d['n']
def dline(x1, y, x2, color, style, width=1):
    pat = {0: None, 1: (8, 5), 2: (2, 4), 3: (8, 4, 2, 4), 4: (8, 3, 2, 3, 2, 3)}[style]
    if not pat: g.line([(x1 * SC, y * SC), (x2 * SC, y * SC)], fill=color, width=width * SC); return
    x, k = x1, 0
    while x < x2:
        L = pat[k % len(pat)]
        if k % 2 == 0: g.line([(x * SC, y * SC), (min(x + L, x2) * SC, y * SC)], fill=color, width=width * SC)
        x += L; k += 1
objs = d['objs']
back = [o for o in objs if o.get('i3') == 1]       # drawn behind the candles
front = [o for o in objs if o.get('i3') != 1]
def draw(o):
    t = o['type']; c = col(o.get('i0', 0xFFFFFF))
    if t == 16:   # zone rectangle
        x1, x2 = max(0, o['x1']), min(W, o['x2']); y1, y2 = sorted((o['y1'], o['y2']))
        if o.get('i4', 0): g.rectangle([x1 * SC, y1 * SC, x2 * SC, y2 * SC], fill=c)
        else: g.rectangle([x1 * SC, y1 * SC, x2 * SC, y2 * SC], outline=c, width=SC)
    elif t == 1:  # horizontal line
        dline(0, o['y1'], W, c, o.get('i1', 0))
    elif t == 2:  # trend line (flat here: breaks of structure)
        dline(min(o['x1'], o['x2']), o['y1'], max(o['x1'], o['x2']), c, o.get('i1', 0))
    elif t in (101, 102, 103, 110):
        fs = o.get('i13', 9); text = o.get('s18', ''); bold = 'Semibold' in o.get('s19', '')
        if t == 101: x, y = o['x1'], o['y1']
        else:
            x, y = o.get('i9', 0), o.get('i10', 0)
            if o.get('i7', 0) == 3: x = W - x
        if t in (110, 103):
            w, h = o.get('i11', 0), o.get('i12', 0); bg = col(o.get('i14', 0))
            border = col(o.get('i16', o.get('i0', 0))) if t == 103 else col(o.get('i0', 0))
            g.rectangle([x * SC, y * SC, (x + w) * SC, (y + h) * SC], fill=bg, outline=border, width=SC)
            if t == 103:
                f = font(fs); tw = g.textlength(text, font=f)
                g.text(((x + w / 2) * SC - tw / 2, (y + h / 2) * SC), text, font=f, fill=c, anchor='lm')
            return
        f = font(fs, bold); tw = g.textlength(text, font=f) / SC; th = fs * DPI / 72
        a = o.get('i8', 0)
        if a in (4, 5, 6): x -= tw
        if a in (3, 7, 8): x -= tw / 2
        if a in (2, 3, 4): y -= th + 2
        g.text((x * SC, y * SC), text, font=f, fill=c)
for o in back: draw(o)
for b in d['bars']:
    x, op, h, l, c = b; up = c >= op; color = (0, 230, 118) if up else (255, 82, 82)
    g.line([(x * SC, Y(h) * SC), (x * SC, Y(l) * SC)], fill=color, width=SC)
    y1, y2 = sorted((Y(op), Y(c))); g.rectangle([(x - bw * .34) * SC, y1 * SC, (x + bw * .34) * SC, max(y2, y1 + 1) * SC], fill=color)
dline(0, Y(d['bid']), W, (255, 196, 0), 0)
for o in front: draw(o)
# price scale
g.rectangle([W * SC, 0, (W + PRICE_W) * SC, H * SC], fill=(0, 0, 0)); g.line([(W * SC, 0), (W * SC, H * SC)], fill=(236, 236, 236), width=SC)
f = font(8); step = 10 ** int(__import__('math').floor(__import__('math').log10((hi - lo) / 6)))
v = (int(lo / step) + 1) * step
while v < hi:
    g.text(((W + 6) * SC, Y(v) * SC), f'{v:.2f}', font=f, fill=(236, 236, 236), anchor='lm'); v += step * (2 if (hi - lo) / step > 12 else 1)
g.rectangle([(W + 1) * SC, (Y(d['bid']) - 8) * SC, (W + PRICE_W) * SC, (Y(d['bid']) + 8) * SC], fill=(255, 196, 0))
g.text(((W + 6) * SC, Y(d['bid']) * SC), f"{d['bid']:.2f}", font=f, fill=(0, 0, 0), anchor='lm')
g.text((8 * SC, 6 * SC), __import__('os').environ.get('SIM_SYMBOL', 'XAUUSD') + ', H1', font=font(8), fill=(236, 236, 236))
img.save(out)
