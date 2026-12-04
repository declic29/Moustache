# _sources/items/make_gold_icon.py — Pile de pièces d'or (illustration du développeur) en pixel art,
# pour le compteur d'or, dans un cadre décoratif du même style que celui du portrait du chat.
# Usage (depuis la racine du projet) : python3 _sources/items/make_gold_icon.py
# Sorties : assets/gfx/gold_icon.png (34 px de large) et assets/gfx/gold_frame.png (cadre).
import sys
sys.path.insert(0, "_sources/decor")
sys.path.insert(0, "_sources/portraits")
import make_bone_decor as px
import make_portraits as pf

px.SRC = "_sources/items/"
px.PALETTE = [
    (255, 236, 150), (250, 208, 80), (232, 170, 40), (200, 130, 24), (160, 96, 18),  # or : du reflet à l'ombre
]
px.DARK = (110, 62, 10)
px.OUTLINE = (70, 38, 10, 255)
ICON_W = 34

if __name__ == "__main__":
    icon = px.pixelize("049-pile-of-gold-coins.png", ICON_W)
    icon.save("assets/gfx/gold_icon.png")
    side = max(icon.width, icon.height)
    pf.frame(inner=side, border=5).save("assets/gfx/gold_frame.png")
    print("icône", icon.size, "cadre", side + 10)
