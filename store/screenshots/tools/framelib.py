import os
# -*- coding: utf-8 -*-
"""Store screenshot composer: real app screens rebuilt from the app's own
palette, fonts, labels and content, on a 1290x2796 canvas."""

def font_dir_ar():
    """Where the Arabic face lives: the app's own fonts, or a copy beside these scripts."""
    return os.environ.get("APP_FONT_DIR") or os.path.join(
        os.path.dirname(os.path.abspath(__file__)), "fonts", "almarai")

ICONS = {
 "paw": "<circle cx='7' cy='9' r='2.1'/><circle cx='12' cy='7' r='2.1'/><circle cx='17' cy='9' r='2.1'/><path d='M12 12c-2.6 0-4.6 1.9-4.6 4.2 0 1.6 1.3 2.6 2.9 2.6 1 0 1.4-.3 1.7-.3s.7.3 1.7.3c1.6 0 2.9-1 2.9-2.6C16.6 13.9 14.6 12 12 12z'/>",
 "rings": "<circle cx='9' cy='13' r='5'/><circle cx='15' cy='13' r='5'/><path d='M12 3.5 14 6h-4z'/>",
 "rows": "<rect x='3.5' y='5' width='17' height='4' rx='1.2'/><rect x='3.5' y='11' width='17' height='4' rx='1.2'/><rect x='3.5' y='17' width='10' height='3.2' rx='1.1'/>",
 "pill": "<rect x='3.2' y='8.6' width='17.6' height='6.8' rx='3.4' transform='rotate(-38 12 12)'/><path d='M8.6 15.4 15.4 8.6'/>",
 "calendar": "<rect x='3.6' y='5' width='16.8' height='15' rx='2.4'/><path d='M8 3v4M16 3v4M3.6 10h16.8'/>",
 "check": "<path d='M4.5 12.6 9.4 17.5 19.5 6.9'/>",
 "x": "<path d='M6 6l12 12M18 6 6 18'/>",
 "clock": "<circle cx='12' cy='12' r='8.6'/><path d='M12 7.4V12l3.2 2'/>",
 "alert": "<path d='M12 3.6 21 19.4H3z'/><path d='M12 9.4v4.2M12 16.4v.6'/>",
 "chart": "<path d='M4 19V5M4 19h16'/><path d='M7.5 15.5 11 11l3 2.6 4.6-6'/>",
 "book": "<path d='M5 4.6h6.4a2.6 2.6 0 0 1 2.6 2.6v12.2H7.6A2.6 2.6 0 0 1 5 16.8z'/><path d='M14 7.2h5v12.2h-5'/>",
 "gear": "<path d='M4 7h9M17 7h3M4 17h3M11 17h9'/><circle cx='15' cy='7' r='2.4'/><circle cx='8' cy='17' r='2.4'/>",
 "plus": "<path d='M12 5v14M5 12h14'/>",
 "chevron": "<path d='M9.5 5.5 16 12l-6.5 6.5'/>",
 "share": "<path d='M12 3.5v11'/><path d='M8 7.5 12 3.5l4 4'/><path d='M5 13v6.5h14V13'/>",
 "download": "<path d='M12 3.5v11'/><path d='M8 10.5 12 14.5l4-4'/><path d='M5 17.5v3h14v-3'/>",
 "people": "<circle cx='9' cy='8.6' r='3.2'/><path d='M3.4 19.4c0-3.1 2.5-5.2 5.6-5.2s5.6 2.1 5.6 5.2'/><path d='M16 5.8a3 3 0 0 1 0 5.8M17.4 14.6c2.1.4 3.6 2.2 3.6 4.8'/>",
 "grid": "<rect x='3.6' y='3.6' width='7' height='7' rx='1.6'/><rect x='13.4' y='3.6' width='7' height='7' rx='1.6'/><rect x='3.6' y='13.4' width='7' height='7' rx='1.6'/><rect x='13.4' y='13.4' width='7' height='7' rx='1.6'/>",
 "heart": "<path d='M12 20s-7.4-4.6-7.4-9.4A4.1 4.1 0 0 1 12 7.8a4.1 4.1 0 0 1 7.4 2.8C19.4 15.4 12 20 12 20z'/>",
 "moon": "<path d='M19 14.6A7.6 7.6 0 0 1 9.4 5a7.6 7.6 0 1 0 9.6 9.6z'/>",
 "flame": "<path d='M12 3.4c3.2 3.2 5.4 5.6 5.4 8.6A5.4 5.4 0 0 1 12 17.4a5.4 5.4 0 0 1-5.4-5.4c0-3 2.2-5.4 5.4-8.6z'/><path d='M12 17.4a2.4 2.4 0 0 0 2.4-2.4c0-1.4-1-2.4-2.4-4-1.4 1.6-2.4 2.6-2.4 4a2.4 2.4 0 0 0 2.4 2.4z'/>",
 "list": "<path d='M8 6.5h12M8 12h12M8 17.5h12'/><circle cx='4.4' cy='6.5' r='1.1'/><circle cx='4.4' cy='12' r='1.1'/><circle cx='4.4' cy='17.5' r='1.1'/>",
 "wallet": "<rect x='3.4' y='6' width='17.2' height='12.6' rx='2.6'/><path d='M3.4 10.4h17.2'/><circle cx='16.4' cy='14.4' r='1.1'/>",
 "food": "<path d='M6.5 3.6v7.2a2.4 2.4 0 0 0 4.8 0V3.6M8.9 10.8v9.6'/><path d='M16.4 3.6c1.7.9 2.6 2.6 2.6 4.8 0 1.6-.9 2.6-2.6 2.6v9.4'/>",
 "shield": "<path d='M12 3.4 19 6v5.6c0 4.2-3 7.4-7 9-4-1.6-7-4.8-7-9V6z'/><path d='M9 12.2 11.4 14.6 15.4 10'/>",
 "walk": "<circle cx='13' cy='4.6' r='1.9'/><path d='M12.4 8.2 9.6 12l2.6 2.2-.8 5.4M12.4 8.2l3.4 1.6 1.8 3M15 14.2l2.4 5.2M9.6 12l-3.4 1.6'/>",
 "bed": "<path d='M3.6 18.4V8.2M3.6 12.6h16.8v5.8M20.4 18.4v-3.2'/><circle cx='7.6' cy='10.6' r='1.8'/><path d='M11 12.6v-1.6a1.6 1.6 0 0 1 1.6-1.6h5.4a2.4 2.4 0 0 1 2.4 2.4v.8'/>",
 "search": "<circle cx='10.6' cy='10.6' r='6.4'/><path d='M15.4 15.4 20.4 20.4'/>",
 "bell": "<path d='M8 17.4V11a4 4 0 0 1 8 0v6.4M6 17.4h12M10.4 20.4a1.9 1.9 0 0 0 3.2 0'/>",
 "doc": "<path d='M7 3.6h7l4 4v12.8H7z'/><path d='M14 3.6v4h4M9.6 12.4h5.2M9.6 16h5.2'/>",
 "home": "<path d='M3.8 11.2 12 4l8.2 7.2'/><path d='M6 9.8v9.4h12V9.8'/><path d='M10 19.2v-5h4v5'/>",
 "user": "<circle cx='12' cy='8' r='3.4'/><path d='M5.6 19.6c0-3.3 2.9-5.6 6.4-5.6s6.4 2.3 6.4 5.6'/>",
}

MOTIFS = {
 "paw": "paw", "rings": "rings", "rows": "grid", "chart": "chart",
 "registergrid": "grid", "envelope": "wallet", "checklist": "list",
 "ledger": "grid", "repeat": "rings",
}


def icon(name, size=22, color="currentColor", stroke=1.7):
    body = ICONS.get(name, ICONS["list"])
    return (f"<svg width='{size}' height='{size}' viewBox='0 0 24 24' fill='none' "
            f"stroke='{color}' stroke-width='{stroke}' stroke-linecap='round' "
            f"stroke-linejoin='round' style='flex:0 0 auto'>{body}</svg>")


def mix(hex1, hex2, t):
    a = [int(hex1[i:i+2], 16) for i in (1, 3, 5)]
    b = [int(hex2[i:i+2], 16) for i in (1, 3, 5)]
    c = [round(a[i] + (b[i] - a[i]) * t) for i in range(3)]
    return "#%02X%02X%02X" % tuple(c)


def darken(h, t):
    return mix(h, "#000000", t)


def lighten(h, t):
    return mix(h, "#FFFFFF", t)


def is_dark(h):
    r, g, b = [int(h[i:i+2], 16) for i in (1, 3, 5)]
    return (0.299 * r + 0.587 * g + 0.114 * b) < 140


class Pal:
    """A palette for one app, in the shape the app itself uses."""

    def __init__(self, primary, paper, accent, ink=None):
        self.primary = primary
        self.paper = paper
        self.accent = accent
        self.ink = ink or "#1B1A17"
        self.ink_soft = mix(self.ink, self.paper, 0.42)
        self.card = mix(self.paper, "#FFFFFF", 0.72)
        self.card_deep = mix(self.paper, self.ink, 0.07)
        self.line = mix(self.ink, self.paper, 0.86)
        self.primary_soft = mix(self.primary, self.paper, 0.84)
        self.accent_soft = mix(self.accent, self.paper, 0.82)
        self.on_primary = "#FFFFFF" if is_dark(self.primary) else "#12211B"
        self.deep = darken(self.primary, 0.30)


def fonts_css(ar):
    d = font_dir_ar()
    return f"""
@font-face{{font-family:'Almarai';src:url('file://{d}/Almarai-Regular.ttf');font-weight:400}}
@font-face{{font-family:'Almarai';src:url('file://{d}/Almarai-Bold.ttf');font-weight:700}}
@font-face{{font-family:'Almarai';src:url('file://{d}/Almarai-ExtraBold.ttf');font-weight:800}}
"""


BASE_CSS = """
*{box-sizing:border-box;margin:0;padding:0}
body{width:1290px;height:2796px;overflow:hidden;background:#000}
.canvas{position:relative;width:1290px;height:2796px;overflow:hidden}
.glow{position:absolute;border-radius:50%;filter:blur(0px)}
.brand{position:absolute;top:104px;inset-inline-start:96px;inset-inline-end:96px;
  display:flex;align-items:center;gap:24px;font-size:34px;font-weight:700;
  letter-spacing:.06em;text-transform:uppercase}
.brand .dot{width:64px;height:64px;border-radius:20px;display:flex;align-items:center;
  justify-content:center;flex:0 0 auto}
.headline{position:absolute;top:250px;inset-inline-start:96px;inset-inline-end:96px;
  font-weight:800;line-height:1.09;letter-spacing:-0.01em}
.sub{position:absolute;inset-inline-start:96px;inset-inline-end:96px;font-weight:400;
  line-height:1.36}
.phone{position:absolute;inset-inline-start:66px;width:1158px;
  border-radius:66px;overflow:hidden;box-shadow:0 50px 130px rgba(0,0,0,.34)}
.scaler{position:absolute;top:0;left:0;width:396px;transform-origin:top left}
.screen{width:396px;min-height:700px;position:relative}
"""


def canvas_html(p, lang, app_name, headline, sub, phone_inner, badge=None, motif='list',
                phone_top="auto", phone_scale=2.9242, headline_size=None):
    """One 1290x2796 screenshot: headline block over a phone showing the app."""
    rtl = lang == "ar"
    fam = "'Almarai', sans-serif" if rtl else "'Noto Sans', 'Almarai', sans-serif"
    hlen = max(len(headline), 12)
    if rtl:
        hlen = max(len(headline) * 0.95, 12)
    size = headline_size or 104
    if headline_size is None and hlen > 34:
        size = 92
    if headline_size is None and hlen > 44:
        size = 84
    if headline_size is None and hlen > 56:
        size = 76
    sub_size = 44 if len(sub or "") < 78 else 40
    sub_top = 250 + int(size * 1.09) * (headline.count("\n") + 1) + 40
    badge_html = ""
    if badge:
        badge_html = (f"<div style='position:absolute;top:104px;inset-inline-end:96px;"
                      f"font-size:30px;font-weight:700;letter-spacing:.04em;"
                      f"background:rgba(255,255,255,.16);padding:14px 26px;border-radius:999px;"
                      f"color:#fff'>{badge}</div>")
    sub_html = (f"<div class='sub' style='top:{sub_top}px;font-size:{sub_size}px;"
                f"max-width:1000px;color:rgba(255,255,255,.88)'>{sub}</div>" if sub else "")
    # The phone sits under the text block, so a long line never runs into it.
    lines = 0
    if sub:
        per_line = max(18, int(1000 / (sub_size * 0.52)))
        lines = max(1, -(-len(sub) // per_line))
    auto_top = sub_top + int(lines * sub_size * 1.38) + 84 if sub else 250 + int(size * 1.09) * (headline.count("\n") + 1) + 110
    if phone_top == "auto":
        phone_top = min(1120, max(660, auto_top))
        phone_h = 2796 - phone_top + 30
    else:
        phone_h = 2796 - phone_top + 30
    return f"""<!doctype html><html lang="{lang}" dir="{'rtl' if rtl else 'ltr'}"><head>
<meta charset="utf-8"><style>{fonts_css(rtl)}
{BASE_CSS}
.canvas{{background:linear-gradient(163deg, {p.primary} 0%, {p.deep} 62%, {darken(p.deep,0.25)} 100%);
  font-family:{fam};color:#fff}}
.glow{{background:radial-gradient(circle, rgba(255,255,255,.18) 0%, rgba(255,255,255,0) 70%)}}
.phone{{background:{p.paper};top:{phone_top}px;height:{phone_h}px}}
</style></head><body><div class="canvas">
<div class="glow" style="width:1200px;height:1200px;top:-520px;inset-inline-end:-380px"></div>
<div class="glow" style="width:900px;height:900px;top:120px;inset-inline-start:-420px;opacity:.55"></div>
<div class="brand" style="color:rgba(255,255,255,.94)">
  <span class="dot" style="background:rgba(255,255,255,.16)">{icon(MOTIFS.get(motif,'list'),34,'#fff')}</span>
  <span>{app_name}</span>
</div>
{badge_html}
<div class="headline" style="font-size:{size}px">{headline}</div>
{sub_html}
<div class="phone"><div class="scaler" style="transform:scale({phone_scale})">
<div class="screen" style="background:{p.paper}">{phone_inner}</div>
</div></div>
</div>
<script>
(function(){{
  var sc=document.querySelector('.screen'), ph=document.querySelector('.phone');
  var cap={phone_h};
  function fit(){{
    var h=Math.ceil(sc.scrollHeight*{phone_scale});
    ph.style.height=Math.min(Math.max(h,1300), cap)+'px';
  }}
  fit();
  if(document.fonts && document.fonts.ready){{ document.fonts.ready.then(fit); }}
  window.addEventListener('load', fit);
}})();
</script>
</body></html>"""
