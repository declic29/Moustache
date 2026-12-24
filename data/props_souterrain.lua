-- data/props_souterrain.lua — Décor des donjons du Souterrain (planche « éléments de donjon en ruines »
-- du développeur, 17/12/2026, convertie par _sources/dungeon/make_dungeon_props.py). Décor seulement :
-- aucune collision, aucun effet de jeu. Même principe que data/props.lua (jungle).
-- place : "floor" (au sol, le long des murs de la salle, trié en profondeur avec le chat),
--         "wall" (contre le mur du haut), "ground" (à plat sur le sol, au milieu de la salle, toujours
--         sous le chat : cercle magique, dalles, ossements).
-- light : { dy = hauteur de la lumière au-dessus du pied (px), radius (px), color = { r, g, b } }.
-- weight : fréquence relative du tirage.
return {
  image = "assets/gfx/props_souterrain.png",
  layout = require("data.props_souterrain_layout"),
  per_room = { 2, 4 },      -- objets par salle (4 seulement dans les grandes salles)
  big_room_area = 30,       -- cases : au-delà, une salle peut recevoir jusqu'au maximum
  ground_per_room = { 0, 1 }, -- éléments à plat au milieu de la salle
  defs = {
    pillar          = { place = "floor", weight = 3 },
    pillar_carved   = { place = "floor", weight = 2 },
    pillar_vines    = { place = "floor", weight = 2 },
    pillar_broken   = { place = "floor", weight = 3 },
    pillar_short    = { place = "floor", weight = 2 },
    pillar_ruin     = { place = "floor", weight = 1 },
    statue_hooded   = { place = "floor", weight = 1 },
    totem           = { place = "floor", weight = 1 },
    rocks_big       = { place = "floor", weight = 2 },
    rocks_mid       = { place = "floor", weight = 2 },
    rocks_fallen    = { place = "floor", weight = 2 },
    rocks_scatter   = { place = "floor", weight = 2 },
    rocks_small     = { place = "floor", weight = 2 },
    rocks_moss      = { place = "floor", weight = 1 },
    boulder         = { place = "floor", weight = 2 },
    rock_block      = { place = "floor", weight = 1 },
    block           = { place = "floor", weight = 1 },
    block_cracked   = { place = "floor", weight = 1 },
    slab_carved     = { place = "floor", weight = 1 },
    urn             = { place = "floor", weight = 3 },
    urn_small       = { place = "floor", weight = 3 },
    pot_broken      = { place = "floor", weight = 2 },
    bowl            = { place = "floor", weight = 1 },
    tomb            = { place = "floor", weight = 1 },
    runestone       = { place = "floor", weight = 1, light = { dy = 16, radius = 34, color = { 0.45, 0.85, 1.0 } } },
    crystal         = { place = "floor", weight = 1, light = { dy = 10, radius = 38, color = { 0.7, 0.5, 1.0 } } },
    lantern         = { place = "floor", weight = 3, light = { dy = 8, radius = 40 } },
    arch            = { place = "wall",  weight = 1 },
    cobweb          = { place = "wall",  weight = 3, corner = "left" },
    cobweb_r        = { place = "wall",  weight = 3, corner = "right" },
    magic_circle    = { place = "ground", weight = 1, light = { dy = 4, radius = 30, color = { 0.9, 0.45, 0.35 } } },
    floor_slabs     = { place = "ground", weight = 2 },
    slab_plate      = { place = "ground", weight = 2 },
    slab_square     = { place = "ground", weight = 2 },
    skull           = { place = "ground", weight = 2 },
    skeleton        = { place = "ground", weight = 2 },
    ribcage         = { place = "ground", weight = 2 },
    animal_skull    = { place = "ground", weight = 1 },
  },
}
