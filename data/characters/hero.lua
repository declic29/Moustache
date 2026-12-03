-- data/characters/hero.lua — Personnage principal.
-- Sprites d'origine fournis par le développeur (licence CC0) : _sources/hero/idle.gif, run.gif, jump.png
-- (vue de profil 3/4, tournée vers la droite ; la gauche est obtenue par miroir).
-- Vues de face et de dos dessinées dans le même style et la même palette :
-- _sources/hero/make_front_back.py (régénère hero_*_down/up.png).
-- anchor_x / anchor_y : point du sprite placé sur la position des pieds du joueur.
-- facing : direction dans laquelle regarde le personnage sur la planche de profil.
return {
  animations = {
    idle = { image = "assets/gfx/hero_idle.png", facing = "right", frame_w = 19, frame_h = 34, frames = 12,
             frame_time = 0.1, anchor_x = 9, anchor_y = 34 },
    run  = { image = "assets/gfx/hero_run.png", facing = "right", frame_w = 21, frame_h = 33, frames = 8,
             frame_time = 0.1, anchor_x = 10, anchor_y = 33,
             distance_per_frame = 7.2 }, -- la course avance avec la distance : 10 images/s à vitesse max
    jump = { image = "assets/gfx/hero_jump.png", facing = "right", frame_w = 17, frame_h = 34, frames = 1,
             frame_time = 1, anchor_x = 8, anchor_y = 34 },
    idle_down = { image = "assets/gfx/hero_idle_down.png", frame_w = 19, frame_h = 34, frames = 4,
                  frame_time = 0.25, anchor_x = 9, anchor_y = 34 },
    run_down  = { image = "assets/gfx/hero_run_down.png", frame_w = 19, frame_h = 34, frames = 4,
                  frame_time = 0.1, anchor_x = 9, anchor_y = 34, distance_per_frame = 14.4 },
    idle_up   = { image = "assets/gfx/hero_idle_up.png", frame_w = 19, frame_h = 34, frames = 4,
                  frame_time = 0.25, anchor_x = 9, anchor_y = 34 },
    run_up    = { image = "assets/gfx/hero_run_up.png", frame_w = 19, frame_h = 34, frames = 4,
                  frame_time = 0.1, anchor_x = 9, anchor_y = 34, distance_per_frame = 14.4 },
  },
  light_height = 18,         -- hauteur de la lumière portée au-dessus des pieds (px)
  jump_height = 10,          -- hauteur du saut de joie (px)
}
