"""Commandes tactiles en plastique fumé (20/12/2026, images du développeur) : croix directionnelle
(dpad.png) et bouton d'action à empreinte de chat dorée (action_button.png) ; manette du joystick à
patte de chat (stick_knob.png, déjà ronde et détourée : simplement recadrée et réduite) ; bouton
d'antidote au flacon vert (antidote_button.png, même traitement que le bouton d'action) ; manette du
joystick en chrome bleuté (stick_chrome.png, 20/12/2026, remplace la patte) ; bouton « PAUSE » en
gélule (pause_button.png, 21/12/2026 : recadré sur les pixels opaques, proportions gardées, 384 px).
L'image a déjà un fond transparent : le cercle est repéré par la largeur de la zone opaque, recadré en
carré ; ce qui sort du cercle (ombre portée en bas) devient transparent, puis réduction à 256 px."""
from PIL import Image, ImageDraw, ImageFilter
import os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
def make(sheet, out_name, opaque=None):
    src = Image.open(os.path.join(HERE, sheet)).convert("RGBA")
    alpha = src.getchannel("A")
    if opaque:  # recadrage sur les pixels assez opaques (traces presque transparentes au bord)
        alpha = alpha.point(lambda v: 255 if v >= opaque else 0)
    x0, y0, x1, y1 = alpha.getbbox()
    size = x1 - x0                         # diamètre : la largeur (en bas, l'ombre allonge la hauteur)
    cx, cy = (x0 + x1) / 2, y0 + size / 2
    box = (int(cx - size / 2), int(cy - size / 2), int(cx + size / 2), int(cy + size / 2))
    crop = src.crop(box)
    S = 4  # cercle tracé en grand puis réduit : bord lisse
    m = Image.new("L", (crop.width * S, crop.height * S), 0)
    ImageDraw.Draw(m).ellipse((2 * S, 2 * S, crop.width * S - 2 * S, crop.height * S - 2 * S), fill=255)
    m = m.resize(crop.size, Image.LANCZOS)
    from PIL import ImageChops
    crop.putalpha(ImageChops.multiply(crop.getchannel("A"), m))
    out = crop.resize((256, 256), Image.LANCZOS)
    out.save(os.path.join(ROOT, "assets", "gfx", out_name))
    print(box, out.size)


def make_round(sheet, out_name):
    src = Image.open(os.path.join(HERE, sheet)).convert("RGBA")
    src = src.crop(src.getchannel("A").getbbox())
    out = src.resize((256, 256), Image.LANCZOS)
    out.save(os.path.join(ROOT, "assets", "gfx", out_name))
    print(out_name, out.size)


def make_pill(sheet, out_name, width=384):
    src = Image.open(os.path.join(HERE, sheet)).convert("RGBA")
    box = src.getchannel("A").point(lambda v: 255 if v >= 128 else 0).getbbox()
    src = src.crop(box)
    out = src.resize((width, round(src.height * width / src.width)), Image.LANCZOS)
    out.save(os.path.join(ROOT, "assets", "gfx", out_name))
    print(out_name, out.size)


make("dpad_sheet.png", "dpad.png")
make("action_button_sheet.png", "action_button.png")
make_round("stick_knob_sheet.png", "stick_knob.png")
make("antidote_button_sheet.png", "antidote_button.png")
make("stick_chrome_sheet.png", "stick_chrome.png", opaque=128)
make_pill("pause_button_sheet.png", "pause_button.png")
