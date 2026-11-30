"""Gera todos os icones do Tuicial Desk a partir de um desenho unico.

Uso:  python tuicial/logo/gerar_logo.py
Saidas: res/*.png|ico, flutter/windows/runner/resources/app_icon.ico,
        flutter/assets/icon.png|svg, flutter/assets/logo*.png e tuicial/logo/preview.png

Desenho (grade de 1024):
  fundo  quadrado arredondado azul, degrade #2563EB -> #1E3A8A
  tela   monitor branco vazado com um "T" dentro e pe/base
  cursor seta ciano (#22D3EE) no canto da tela = "acesso remoto"
  icones pequenos (<= 32 px) usam so o "T", que continua legivel
"""
import pathlib

from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "tuicial" / "logo"
SS = 4  # supersampling para bordas suaves
AZUL_CLARO = (37, 99, 235)
AZUL_ESCURO = (30, 58, 138)
CIANO = (34, 211, 238)
BRANCO = (255, 255, 255)
CURSOR = [(640, 470), (640, 760), (708, 692), (752, 790), (800, 768), (756, 672), (852, 672)]


def _fundo(n):
    """Quadrado arredondado com degrade diagonal, lado n."""
    grad = Image.new("RGBA", (n, n))
    px = grad.load()
    for y in range(n):
        for x in range(n):
            t = (x + y) / (2 * (n - 1))
            px[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(AZUL_CLARO, AZUL_ESCURO)) + (255,)
    mask = Image.new("L", (n, n), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, n - 1, n - 1], radius=round(n * 0.22), fill=255)
    out = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    out.paste(grad, (0, 0), mask)
    return out


def icone(tamanho, simples=None):
    if simples is None:
        simples = tamanho <= 32
    n = 1024 * SS
    s = lambda v: round(v * SS)
    img = _fundo(256).resize((n, n), Image.BICUBIC)
    # recorta de novo com a mascara em alta resolucao (borda nitida)
    mask = Image.new("L", (n, n), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, n - 1, n - 1], radius=s(225), fill=255)
    img.putalpha(mask)
    d = ImageDraw.Draw(img)
    if simples:
        d.rounded_rectangle([s(232), s(232), s(792), s(392)], radius=s(36), fill=BRANCO)
        d.rounded_rectangle([s(432), s(232), s(592), s(812)], radius=s(36), fill=BRANCO)
    else:
        d.rounded_rectangle([s(176), s(208), s(848), s(712)], radius=s(80), outline=BRANCO, width=s(64))
        d.rounded_rectangle([s(352), s(320), s(672), s(404)], radius=s(18), fill=BRANCO)
        d.rounded_rectangle([s(470), s(320), s(554), s(612)], radius=s(18), fill=BRANCO)
        d.rectangle([s(476), s(712), s(548), s(800)], fill=BRANCO)
        d.rounded_rectangle([s(336), s(784), s(688), s(848)], radius=s(32), fill=BRANCO)
        pts = [(s(x), s(y)) for x, y in CURSOR]
        d.polygon(pts, fill=CIANO, outline=AZUL_ESCURO, width=s(18))
    return img.resize((tamanho, tamanho), Image.LANCZOS)


def svg():
    cursor = " ".join(f"{x},{y}" for x, y in CURSOR)
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#2563EB"/><stop offset="1" stop-color="#1E3A8A"/></linearGradient></defs>
  <rect width="1024" height="1024" rx="225" fill="url(#g)"/>
  <rect x="208" y="240" width="608" height="440" rx="48" fill="none" stroke="#fff" stroke-width="64"/>
  <rect x="352" y="320" width="320" height="84" rx="18" fill="#fff"/>
  <rect x="470" y="320" width="84" height="292" rx="18" fill="#fff"/>
  <rect x="476" y="712" width="72" height="88" fill="#fff"/>
  <rect x="336" y="784" width="352" height="64" rx="32" fill="#fff"/>
  <polygon points="{cursor}" fill="#22D3EE" stroke="#1E3A8A" stroke-width="18" stroke-linejoin="round"/>
</svg>
"""


def logo_horizontal(cor_texto):
    """Icone + 'Tuicial Desk', 600x120 (o app exibe em ate 300x60)."""
    w, h = 600, 120
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    ic = icone(h * SS - 8 * SS, simples=False)
    img.paste(ic, (4 * SS, 4 * SS), ic)
    d = ImageDraw.Draw(img)
    fonte_b = ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf", 62 * SS)
    fonte_r = ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 62 * SS)
    x = (h + 16) * SS
    y = h * SS // 2
    d.text((x, y), "Tuicial", font=fonte_b, fill=cor_texto, anchor="lm")
    x += d.textlength("Tuicial ", font=fonte_b)
    d.text((x, y), "Desk", font=fonte_r, fill=CIANO if cor_texto == BRANCO else AZUL_CLARO, anchor="lm")
    return img.resize((w, h), Image.LANCZOS)


def salvar_ico(caminho, tamanhos):
    base = icone(256)
    imgs = {t: icone(t) for t in tamanhos}
    base.save(caminho, format="ICO", sizes=[(t, t) for t in tamanhos],
              append_images=[imgs[t] for t in tamanhos])


def main():
    res = ROOT / "res"
    icone(1024).save(res / "icon.png")
    icone(1024).save(res / "mac-icon.png")
    for t, nome in [(32, "32x32.png"), (64, "64x64.png"), (128, "128x128.png"), (256, "128x128@2x.png")]:
        icone(t).save(res / nome)
    salvar_ico(res / "icon.ico", [16, 24, 32, 48, 64, 128, 256])
    salvar_ico(res / "tray-icon.ico", [16, 20, 24, 32])
    salvar_ico(ROOT / "flutter/windows/runner/resources/app_icon.ico", [16, 24, 32, 48, 64, 128, 256])

    assets = ROOT / "flutter" / "assets"
    icone(256).save(assets / "icon.png")
    (assets / "icon.svg").write_text(svg(), encoding="utf-8")
    escuro = (15, 23, 42)
    logo_horizontal(escuro).save(assets / "logo.png")
    logo_horizontal(escuro).save(assets / "logo_light.png")
    logo_horizontal(BRANCO).save(assets / "logo_dark.png")

    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "tuicial-desk.svg").write_text(svg(), encoding="utf-8")
    icone(1024).save(OUT / "tuicial-desk-1024.png")

    # folha de preview: icone grande, tamanhos pequenos e logos em fundo claro/escuro
    pv = Image.new("RGBA", (1280, 760), (241, 245, 249, 255))
    pv.paste(icone(400), (40, 40), icone(400))
    x = 480
    for t in [256, 128, 64, 48, 32, 24, 16]:
        im = icone(t)
        pv.paste(im, (x, 40 + (256 - t)), im)
        x += t + 24
    claro = logo_horizontal(escuro)
    pv.paste(claro, (480, 340), claro)
    faixa = Image.new("RGBA", (1280, 300), (15, 23, 42, 255))
    pv.paste(faixa, (0, 460))
    esc = logo_horizontal(BRANCO)
    pv.paste(esc, (480, 520), esc)
    for i, t in enumerate([16, 24, 32]):
        im = icone(t)
        pv.paste(im, (60 + i * 60, 560), im)
    pv.convert("RGB").save(OUT / "preview.png")
    print("ok")


if __name__ == "__main__":
    main()
