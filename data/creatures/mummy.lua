-- data/creatures/mummy.lua — Animations de la momie, monstre des temples d'Égypte (planche du développeur,
-- 21/12/2026, convertie par _sources/creatures/make_mummy.py). Les images regardent vers la droite.
-- Même comportement que le squelette du Souterrain (src/game/dangers.lua) : elle erre, poursuit le chat
-- qu'elle voit (en courant), frappe, puis reste étourdie (étoiles dessinées par le jeu ; la planche n'a
-- pas d'image d'étourdissement : elle reprend les images de repos, au ralenti).
--   fps = images par seconde, once = joue une fois puis reste sur la dernière image.
return {
  image = "assets/gfx/mummy_egypte.png",
  layout = require("data.creatures.mummy_layout"),
  faces_left = false,
  attack_time = 0.55,
  anims = {
    idle   = { anim = "idle",   fps = 6 },
    walk   = { anim = "walk",   fps = 9 },
    chase  = { anim = "run",    fps = 13 },
    attack = { anim = "attack", fps = 13, once = true },
    dizzy  = { anim = "idle",   fps = 3 },
  },
}
