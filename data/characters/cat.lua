-- data/characters/cat.lua — Chat aventurier (personnage principal depuis le 03/12/2026).
-- Sources : rendus 3D fournis par le développeur (_sources/cat/walk_*.apng, 8 images par direction,
-- 12 images/s), convertis en pixel art avec un sac à dos d'aventurier par _sources/cat/make_cat_sprites.py.
-- 4 directions dessinées : droite, gauche, face (vers le bas), dos (vers le haut) — aucun miroir.
-- Pas d'animation de saut : le saut de joie utilise l'image de repos avec un bond.
local W, H = 37, 34
return {
  animations = {
    idle      = { image = "assets/gfx/cat_idle_right.png", facing = "right", frame_w = W, frame_h = H, frames = 1, frame_time = 1, anchor_x = 19, anchor_y = 34 },
    run       = { image = "assets/gfx/cat_walk_right.png", facing = "right", frame_w = W, frame_h = H, frames = 8, frame_time = 1 / 12, anchor_x = 19, anchor_y = 34, distance_per_frame = 6 },
    idle_left = { image = "assets/gfx/cat_idle_left.png", frame_w = W, frame_h = H, frames = 1, frame_time = 1, anchor_x = 16, anchor_y = 34 },
    run_left  = { image = "assets/gfx/cat_walk_left.png", frame_w = W, frame_h = H, frames = 8, frame_time = 1 / 12, anchor_x = 16, anchor_y = 34, distance_per_frame = 6 },
    idle_down = { image = "assets/gfx/cat_idle_down.png", frame_w = W, frame_h = H, frames = 1, frame_time = 1, anchor_x = 18, anchor_y = 34 },
    run_down  = { image = "assets/gfx/cat_walk_down.png", frame_w = W, frame_h = H, frames = 8, frame_time = 1 / 12, anchor_x = 18, anchor_y = 34, distance_per_frame = 6 },
    idle_up   = { image = "assets/gfx/cat_idle_up.png", frame_w = W, frame_h = H, frames = 1, frame_time = 1, anchor_x = 18, anchor_y = 34 },
    run_up    = { image = "assets/gfx/cat_walk_up.png", frame_w = W, frame_h = H, frames = 8, frame_time = 1 / 12, anchor_x = 18, anchor_y = 34, distance_per_frame = 6 },
  },
  light_height = 16,
  jump_height = 10,
}
