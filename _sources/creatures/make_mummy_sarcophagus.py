# _sources/creatures/make_mummy_sarcophagus.py — Momie rigolote qui sort de son sarcophage doré en faisant
# le V de la victoire (planche du développeur, 23/12/2026) : 16 images (4 × 4).
# Chaque case est découpée dans un cadre fixe (même place pour le socle d'une image à l'autre : les traits
# jaunes de surprise et les petits nuages sont des morceaux séparés), fond noir retiré en partant des
# bords (cutout_black des artefacts, bas rebouché pour l'intérieur sombre du sarcophage), puis réduction
# douce (soft_reduce) à ×0,14 : environ 36 px de haut.
# Images : 1 sarcophage fermé (attente) ; 2 à 12 il s'ouvre et la momie sort ; 13 à 16 V de la victoire
# (en boucle).
# Usage (depuis la racine du projet) : python3 _sources/creatures/make_mummy_sarcophagus.py
# Sorties : assets/gfx/mummy_sarcophagus.png (une rangée) et data/creatures/mummy_sarcophagus_layout.lua.
import sys
sys.path.insert(0, "_sources/grass")
sys.path.insert(0, "_sources/items")
sys.path.insert(0, "_sources/artifacts")
from PIL import Image

SRC = "_sources/creatures/mummy_sarcophagus_sheet.png"
SCALE = 0.14
COLS = [0, 384, 768, 1152, 1536]
ROWS = [0, 257, 516, 776, 1024]


if __name__ == "__main__":
    from make_artifacts import cutout_black, soft_reduce
    sheet = Image.open(SRC)
    ims = []
    for r in range(4):
        for c in range(4):
            box = (COLS[c] + 20, ROWS[r] + 2, COLS[c + 1] - 20, ROWS[r + 1] - 2)
            cut = cutout_black(sheet, box, base_rows=0.12)
            ims.append(soft_reduce(cut, SCALE))
    cw = max(im.width for im in ims)
    ch = max(im.height for im in ims)
    out = Image.new("RGBA", (cw * len(ims), ch), (0, 0, 0, 0))
    for i, im in enumerate(ims):
        out.paste(im, (i * cw, ch - im.height), im)
    out.save("assets/gfx/mummy_sarcophagus.png")
    with open("data/creatures/mummy_sarcophagus_layout.lua", "w", encoding="utf-8") as f:
        f.write("-- data/creatures/mummy_sarcophagus_layout.lua — généré par _sources/creatures/make_mummy_sarcophagus.py : ne pas modifier.\n")
        f.write("return { cell_w = %d, cell_h = %d, frames = %d, closed = 1, opening = { 2, 12 }, victory = { 13, 16 } }\n"
                % (cw, ch, len(ims)))
    print(out.size, cw, ch)
