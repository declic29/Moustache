# _sources/hero/make_front_back.py — Vues de face et de dos du héros, dessinées dans le style
# des sprites d'origine (CC0) avec leur palette exacte. Génère les planches PNG dans assets/gfx/.
# Usage (depuis la racine du projet) : python3 _sources/hero/make_front_back.py
from PIL import Image

PAL = {
    'A': (138, 88, 61), 'B': (97, 56, 53), 'C': (69, 41, 51),          # cheveux
    'I': (255, 209, 164), 'D': (227, 156, 118), 'F': (199, 121, 90),   # peau
    'H': (255, 199, 156), 'E': (64, 32, 24),                            # oreille, yeux
    'P': (110, 192, 155), 'O': (65, 128, 121), 'Q': (36, 82, 87),       # chemise
    'U': (189, 130, 89), 'S': (129, 86, 70), 'T': (99, 64, 61),         # sangle, pantalon
    'X': (84, 53, 56), 'Y': (235, 198, 120), 'N': (46, 26, 35),         # ombres, boucle, bottes
    'J': (88, 89, 76), 'K': (128, 130, 116), 'L': (63, 63, 55), 'M': (43, 43, 38),  # épée
}
W, H = 19, 34

HEAD_FRONT = [
    "..A....A...",
    ".AAAA.AAAA.",
    "BAAAAAAAAAB",
    "BAAABAAABAB",
    "CBAABAABAAC",
    "CBAIIBIIIBC",
    "HBIIIIIIIBH",
    "DIBBIIIBBID",
    "DIEEIIIEEID",
    ".IIIIDIIII.",
    ".DIIFFFIID.",
    "..DDIIIDD..",
    "....DDD....",
]
HEAD_BACK = [
    "..A....A...",
    ".AAAA.AAAA.",
    "BAAAAAAAAAB",
    "BAAAAAAAAAB",
    "CAAABAAAAAC",
    "CBAAABAAABC",
    "HBAAAABAABH",
    "DBBAAAABABD",
    "CBBBAAABBBC",
    ".CBBBABBBC.",
    ".CDBBBBBDC.",
    "..DDDDDDD..",
    "....DDD....",
]
BODY_FRONT = [
    "...OPQQQQQPO...",
    "..OPUSPPPPPPO..",
    ".OPPPUSPPPPPPO.",
    "OPPOPPUSPPPOPPO",
    "PPOPPPPUSPPPOPP",
    "PPOPPPPPUSPPOPP",
    "IIOOPPPPPUSOOII",
    "DI.TTTTYTTTT.ID",
    "...XSSSUSSSSX..",
]
BODY_BACK = [
    "...OPPPPPPPO...",
    "..OPLPPPPPPPO..",
    ".OPPPLMPPPPPPO.",
    "OPPOPPLMPPPOPPO",
    "PPOPPPPLMPPPOPP",
    "PPOPPPPPLMPPOPP",
    "IIOOPPPPPLMOOII",
    "DI.TTTTTTTTT.ID",
    "...XSSSSSSSSX..",
]
# Jambes : colonne gauche (4 de large) et droite, 11 rangées ; bottes en bas
LEG = [
    "SUUU", "SUUU", "SUUX", "SUUX", "SUUX", "SUUX", "SUSX", "XUSX",
    "NNNN", "NNNN", "CNNN",
]
HILT = ["..K", ".JK", "JL.", "L.."]  # poignée de l'épée qui dépasse au-dessus de l'épaule


def mirror_row(r):
    return r[::-1]


def leg_column(right_side, lifted):
    rows = [mirror_row(r) if right_side else r for r in LEG]
    if lifted:  # genou levé : le pied remonte de 2 pixels
        rows = rows[:6] + rows[8:] + ["....", "...."]
    return rows


def paste(canvas, grid, ox, oy):
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            if ch != '.':
                X, Y = ox + x, oy + y
                if 0 <= X < W and 0 <= Y < H:
                    canvas.putpixel((X, Y), PAL[ch] + (255,))


def frame(view, upper_dy=0, lift_left=False, lift_right=False, head_dy=0):
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    head = HEAD_FRONT if view == 'down' else HEAD_BACK
    body = BODY_FRONT if view == 'down' else BODY_BACK
    # Jambes (fixes au sol), puis buste et tête (qui « respirent » ou rebondissent)
    paste(img, leg_column(False, lift_left), 4, 23)
    paste(img, leg_column(True, lift_right), 9, 23)   # 1 pixel d'écart entre les jambes
    if view == 'down':
        paste(img, HILT, 14, 9 + upper_dy)          # derrière la tête, épaule gauche du héros
    paste(img, body, 2, 14 + upper_dy)
    paste(img, head, 4, 1 + upper_dy + head_dy)
    if view == 'up':
        paste(img, [mirror_row(r) for r in HILT], 2, 10 + upper_dy)  # par-dessus la tête, de dos
    return img


def sheet(frames, path):
    out = Image.new('RGBA', (W * len(frames), H), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.alpha_composite(f, (i * W, 0))
    out.save(path)


for view in ('down', 'up'):
    idle = [frame(view), frame(view), frame(view, head_dy=1), frame(view, upper_dy=1)]
    run = [frame(view, lift_left=True), frame(view, upper_dy=-1),
           frame(view, lift_right=True), frame(view, upper_dy=-1)]
    sheet(idle, f'assets/gfx/hero_idle_{view}.png')
    sheet(run, f'assets/gfx/hero_run_{view}.png')
print('ok')
