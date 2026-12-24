-- data/props_egypte.lua — Décor des temples d'Égypte (deux planches du développeur, 21/12/2026, converties
-- par _sources/egypte/make_egypt_props.py). Décor seulement : aucune collision, aucun effet de jeu. Même
-- principe que data/props_souterrain.lua.
-- Le développeur ne veut pas de salles trop chargées : 1 à 3 objets par salle (3 seulement dans les
-- grandes salles), au plus une dalle gravée au milieu ; les objets les plus voyants (sarcophage,
-- statues, niches) sont plus rares que les vases et les colonnes.
-- place : "floor" (au sol, le long des murs de la salle, trié en profondeur avec le chat),
--         "wall" (contre le mur du haut), "ground" (à plat sur le sol, toujours sous le chat).
-- light : { dy = hauteur de la lumière au-dessus du pied (px), radius (px), color = { r, g, b } }.
-- weight : fréquence relative du tirage.
local flame = { 1.0, 0.72, 0.38 }
return {
  image = "assets/gfx/props_egypte.png",
  layout = require("data.props_egypte_layout"),
  per_room = { 1, 3 },
  big_room_area = 30,
  ground_per_room = { 0, 1 },
  defs = {
    -- contre le mur du haut
    wall_anubis_fresco  = { place = "wall", weight = 2 },
    wall_niche_seated   = { place = "wall", weight = 1 },
    wall_niche_standing = { place = "wall", weight = 1 },
    wall_torch          = { place = "wall", weight = 2, light = { dy = 18, radius = 40, color = flame } },
    wall_scarab         = { place = "wall", weight = 1 },
    banner              = { place = "wall", weight = 2 },
    papyrus             = { place = "wall", weight = 2 },
    cobweb              = { place = "wall", weight = 1, corner = "left" },
    cobweb_r            = { place = "wall", weight = 1, corner = "right" },
    -- au pied des murs
    column          = { place = "floor", weight = 3 },
    column_lotus    = { place = "floor", weight = 2 },
    pillar          = { place = "floor", weight = 2 },
    pillar_broken   = { place = "floor", weight = 2 },
    ruins           = { place = "floor", weight = 1 },
    rubble          = { place = "floor", weight = 2 },
    rubble_small    = { place = "floor", weight = 2 },
    sarcophagus     = { place = "floor", weight = 1 },
    statue_pharaoh  = { place = "floor", weight = 1 },
    statue_sphinx   = { place = "floor", weight = 1 },
    statue_anubis   = { place = "floor", weight = 1 },
    brazier         = { place = "floor", weight = 2, light = { dy = 24, radius = 44, color = flame } },
    brazier_small   = { place = "floor", weight = 1, light = { dy = 16, radius = 36, color = flame } },
    torch           = { place = "floor", weight = 2, light = { dy = 20, radius = 38, color = flame } },
    torch_blue      = { place = "floor", weight = 1, light = { dy = 18, radius = 36, color = { 0.45, 0.75, 1.0 } } },
    vase_gold       = { place = "floor", weight = 3 },
    vase_blue       = { place = "floor", weight = 3 },
    vase_red        = { place = "floor", weight = 2 },
    jar_tall        = { place = "floor", weight = 2 },
    jar_round       = { place = "floor", weight = 2 },
    crate           = { place = "floor", weight = 1 },
    barrel          = { place = "floor", weight = 1 },
    -- dalles gravées, à plat au milieu de la salle
    slab_scarab     = { place = "ground", weight = 1 },
    slab_eye        = { place = "ground", weight = 1 },
    slab_pyramids   = { place = "ground", weight = 1 },
    slab_diamond    = { place = "ground", weight = 1 },
  },
}
