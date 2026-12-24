# Conversion des images de fin (23/12/2026) : image de fin 1280×720, « Bravo vous avez gagné » et logo
# recadrés sur leur contenu, 1100 px de large (dessinés en filtrage linéaire, comme l'écran titre).
from PIL import Image
end = Image.open("_sources/pyramid/ending_original.png").convert("RGB").resize((1280, 720), Image.LANCZOS)
end.save("assets/gfx/ending.jpg", quality=90)
for src, dst in (("bravo_sheet", "ending_bravo"), ("title_logo_sheet", "ending_logo")):
    im = Image.open(f"_sources/pyramid/{src}.png").convert("RGBA")
    im = im.crop(im.getbbox())
    w = 1100
    im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    im.save(f"assets/gfx/{dst}.png")
    print(dst, im.size)
