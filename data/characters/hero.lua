-- data/characters/hero.lua — Personnage principal (sprites fournis par le développeur le 03/12/2026).
-- Sources : _sources/hero/idle.gif et run.gif (hors du jeu packagé), converties en planches PNG
-- horizontales. Une seule direction dessinée par animation (vue 3/4) : l'autre est obtenue par
-- miroir ; en déplacement purement vertical, le personnage garde sa dernière orientation.
-- Attention : dans les sources, l'animation statique regarde vers la GAUCHE et la course vers la DROITE.
-- anchor_x / anchor_y : point du sprite placé sur la position des pieds du joueur.
return {
  animations = {
    -- facing : direction dans laquelle regarde le personnage sur la planche
    idle = { image = "assets/gfx/hero_idle.png", facing = "left", frame_w = 19, frame_h = 34, frames = 12,
             frame_time = 0.1, anchor_x = 9, anchor_y = 34 },
    run  = { image = "assets/gfx/hero_run.png", facing = "right", frame_w = 21, frame_h = 33, frames = 8,
             frame_time = 0.1, anchor_x = 10, anchor_y = 33,
             -- la course avance avec la distance parcourue : 10 images/s à vitesse maximale
             distance_per_frame = 7.2 },
  },
  light_height = 18,         -- hauteur de la lumière portée au-dessus des pieds (px)
}
