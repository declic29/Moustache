-- data/props.lua — Éléments de décor des salles (planche du développeur « Megaprops_furniture_7 »,
-- convertie par _sources/props/make_props.py). Décor seulement : aucune collision, aucun effet de jeu.
-- place : "floor" (au sol, le long des murs de la salle) ou "wall" (contre le mur du haut).
-- light : { dy = hauteur de la flamme au-dessus du pied (px), radius = rayon de lumière (px) }.
-- weight : fréquence relative du tirage.
return {
  image = "assets/gfx/props_jungle.png",
  layout = require("data.props_layout"),
  per_room = { 1, 3 },      -- objets par salle (3 seulement dans les grandes salles)
  big_room_area = 30,       -- cases : au-delà, une salle peut recevoir jusqu'au maximum
  defs = {
    barrel_cloth    = { place = "floor", weight = 3 },
    stone_pillar    = { place = "floor", weight = 2 },
    stone_lantern   = { place = "floor", weight = 3, light = { dy = 12, radius = 40 } },
    fireplace       = { place = "wall",  weight = 2, light = { dy = 9, radius = 50 } },
    lantern_tower   = { place = "floor", weight = 2, light = { dy = 12, radius = 40 } },
    bench           = { place = "floor", weight = 2 },
    post            = { place = "floor", weight = 1 },
    stove           = { place = "floor", weight = 2, light = { dy = 8, radius = 38 } },
    lantern_round   = { place = "floor", weight = 2, light = { dy = 11, radius = 40 } },
    lantern_pair    = { place = "floor", weight = 1, light = { dy = 11, radius = 40 } },
    lantern_small   = { place = "floor", weight = 3, light = { dy = 7, radius = 32 } },
    lantern_drum    = { place = "floor", weight = 2, light = { dy = 7, radius = 32 } },
    lantern_candle  = { place = "floor", weight = 2, light = { dy = 9, radius = 32 } },
    lantern_big     = { place = "floor", weight = 1, light = { dy = 12, radius = 44 } },
    lantern_hood    = { place = "floor", weight = 2, light = { dy = 7, radius = 32 } },
    sack_crate      = { place = "floor", weight = 3 },
    lamp_post       = { place = "floor", weight = 2, light = { dy = 20, radius = 46 } },
    lamp_post_small = { place = "floor", weight = 2, light = { dy = 20, radius = 42 } },
    stone_door      = { place = "wall",  weight = 1 },
    wood_door       = { place = "wall",  weight = 1 },
    boarded_window  = { place = "wall",  weight = 1 },
    lantern_box     = { place = "floor", weight = 2, light = { dy = 13, radius = 40 } },
    plant_pot       = { place = "floor", weight = 3 },
    chalice         = { place = "floor", weight = 2, light = { dy = 14, radius = 30 } },
    plant_small     = { place = "floor", weight = 3 },
  },
}
