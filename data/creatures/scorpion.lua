-- data/creatures/scorpion.lua — Animations du scorpion (planche du développeur, 16/12/2026, convertie
-- par _sources/creatures/make_scorpion.py). Les images regardent vers la gauche.
--   walk : il erre dans sa salle ; attack : il pince le chat (attack_time s après la touche) ;
--   fps = images par seconde, once = joue une fois puis reste sur la dernière image.
return {
  image = "assets/gfx/scorpion_jungle.png",
  layout = require("data.creatures.scorpion_layout"),
  faces_left = true,
  attack_time = 0.5,
  anims = {
    walk   = { anim = "walk",   fps = 10 },
    attack = { anim = "attack", fps = 12, once = true },
    idle   = { anim = "idle",   fps = 6 },
  },
}
