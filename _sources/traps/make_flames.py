# _sources/traps/make_flames.py — Jet de flammes (16/12/2026), dessiné pixel par pixel (en attendant
# une planche du développeur). Planche assets/gfx/flame_jet.png : 6 cases de 16 × 32 px.
#   case 1 : bouche à flammes froide (dalle de pierre ronde, grille de fer) ;
#   case 2 : bouche qui rougeoie (avertissement) ;
#   cases 3 à 6 : la flamme (4 images, en boucle), bouche comprise.
# La bouche occupe les 16 px du bas (la case du sol) ; la flamme monte au-dessus (vue 3/4).
# Usage (depuis la racine du projet) : python3 _sources/traps/make_flames.py
import math
from PIL import Image

CW, CH = 16, 32
OUT = (40, 26, 20)
STONE = [(92, 80, 66), (120, 106, 86), (150, 134, 110)]
IRON = (70, 62, 58)
HOLE = (16, 10, 8)
EMBER = [(120, 30, 10), (200, 70, 20), (255, 150, 40)]
FIRE = [(110, 24, 12), (196, 54, 18), (240, 120, 30), (255, 190, 60), (255, 236, 150), (255, 252, 226)]


def vent(px, ox, glow):
    cx, cy = ox + 7.5, 23.5
    for y in range(16, 32):
        for x in range(ox, ox + CW):
            d = math.hypot(x - cx, (y - cy) * 1.15)
            if d <= 7.4:
                if d > 6.6:
                    px[(x, y)] = OUT
                elif d > 4.6:
                    shade = 2 if (y - cy) < -1 else (0 if (y - cy) > 2 else 1)
                    px[(x, y)] = STONE[shade]
                elif d > 3.9:
                    px[(x, y)] = OUT
                else:
                    px[(x, y)] = HOLE
                    if glow:
                        g = EMBER[2] if d < 1.6 else (EMBER[1] if d < 2.8 else EMBER[0])
                        px[(x, y)] = g
                    # grille de fer en croix
                    if abs(x - cx) < 0.6 or abs(y - cy) < 0.6:
                        px[(x, y)] = IRON


def flame(px, ox, f):
    base_y, cx = 25, ox + 7.5
    height = 21 + (f % 2) * 2 - (1 if f == 3 else 0)
    top = base_y - height
    for y in range(max(0, top), base_y + 1):
        t = (y - top) / height                     # 0 au sommet, 1 à la base
        wob = math.sin(y * 0.55 + f * 1.7) * (1.4 * (1 - t))
        hw = 5.6 * (math.sin(math.pi * min(1, t * 0.95)) ** 0.75) * (0.55 + 0.45 * t)
        if t > 0.85:
            hw = min(hw, 3.6 + (1 - t) * 6)          # resserrée au ras de la grille
        for x in range(ox, ox + CW):
            dx = x - (cx + wob)
            if abs(dx) <= hw + 0.5:
                n = abs(dx) / max(0.8, hw)            # 0 sur l'axe, 1 au bord
                heat = (1 - n) * 0.65 + t * 0.45
                if abs(dx) > hw - 0.5:
                    c = FIRE[0]
                elif heat > 0.95:
                    c = FIRE[5]
                elif heat > 0.8:
                    c = FIRE[4]
                elif heat > 0.62:
                    c = FIRE[3]
                elif heat > 0.42:
                    c = FIRE[2]
                else:
                    c = FIRE[1]
                px[(x, y)] = c
    # étincelles
    for (sx, sy) in ((2 + f * 3) % 12 + 2, 2 + (f * 5) % 6), ((9 + f * 2) % 13 + 1, 5 + (f * 3) % 5):
        if (ox + sx, sy) not in px:
            px[(ox + sx, sy)] = FIRE[3]


if __name__ == "__main__":
    px = {}
    vent(px, 0, False)
    vent(px, CW, True)
    for f in range(4):
        ox = (2 + f) * CW
        vent(px, ox, True)
        flame(px, ox, f)
    im = Image.new("RGBA", (CW * 6, CH), (0, 0, 0, 0))
    for (x, y), c in px.items():
        im.putpixel((x, y), c + (255,))
    im.save("assets/gfx/flame_jet.png")
    print(im.size)
