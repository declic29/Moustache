-- data/creatures/skeleton.lua — Animations du squelette, monstre des donjons du Souterrain (planche du
-- développeur, 17/12/2026, convertie par _sources/creatures/make_skeleton.py). Les images de profil
-- regardent vers la droite.
--   idle : arrêté ; walk : il erre ou poursuit le chat ; attack : coup de poing (attack_time s après la
--   touche) ; dizzy : étourdi après son coup (étoiles dessinées par le jeu au-dessus du crâne).
--   fps = images par seconde, once = joue une fois puis reste sur la dernière image.
return {
  image = "assets/gfx/skeleton_souterrain.png",
  layout = require("data.creatures.skeleton_layout"),
  faces_left = false,
  attack_time = 0.5,
  anims = {
    idle   = { anim = "idle",   fps = 3 },
    walk   = { anim = "walk",   fps = 9 },
    chase  = { anim = "walk",   fps = 14 },
    attack = { anim = "attack", fps = 12, once = true },
    dizzy  = { anim = "dizzy",  fps = 5 },
  },
}
