-- data/creatures/snake.lua — Animations du serpent de la jungle (planche du développeur,
-- convertie par _sources/creatures/make_snake.py). Les images regardent vers la droite.
-- Chaque état du serpent (src/game/dangers.lua) joue une animation : fps = images par seconde,
-- once = joue une fois puis reste sur la dernière image.
return {
  image = "assets/gfx/snake_jungle.png",
  layout = require("data.creatures.snake_layout"),
  states = {
    sleep  = { anim = "sleep",   fps = 2 },              -- endormi, enroulé
    alert  = { anim = "bite",    fps = 8, once = true }, -- s'éveille, ouvre la gueule (annonce)
    charge = { anim = "slither", fps = 16 },             -- ondule vers le chat
    rest   = { anim = "coil",    fps = 5, once = true }, -- s'enroule avant de se rendormir
  },
}
