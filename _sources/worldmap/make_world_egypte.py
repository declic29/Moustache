"""Carte de l'Égypte (monde 3, 20/12/2026, illustration fournie par le développeur, 564×568).
Agrandie ×2 (Lanczos) pour adoucir l'affichage plein écran, et fond flouté pour les bords de l'écran."""
from PIL import Image, ImageFilter, ImageEnhance
import os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
src = Image.open(os.path.join(HERE, "egypte_map_original.png")).convert("RGB")
big = src.resize((src.width * 2, src.height * 2), Image.LANCZOS)
big.save(os.path.join(ROOT, "assets", "gfx", "world_egypte.jpg"), quality=92)
bg = src.resize((src.width // 2, src.height // 2), Image.LANCZOS).filter(ImageFilter.GaussianBlur(6))
bg = ImageEnhance.Brightness(bg).enhance(0.7).resize(big.size, Image.LANCZOS)
bg.save(os.path.join(ROOT, "assets", "gfx", "world_egypte_bg.jpg"), quality=85)
print(big.size)
