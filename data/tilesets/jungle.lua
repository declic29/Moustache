-- data/tilesets/jungle.lua — Description des planches du biome jungle (gabarits PNG).
-- Les positions sont en cases de 16 px : { colonne, rangée } (à partir de 0).
-- Pour redessiner un graphisme : modifier le PNG en gardant cette disposition (ART_DIRECTION.md §11).
return {
  tile_size = 16,
  images = {
    tiles = "assets/gfx/placeholder_jungle_tiles.png",
    objects = "assets/gfx/placeholder_jungle_objects.png",
    hero = "assets/gfx/placeholder_jungle_hero.png",
  },

  -- Planche « tiles » (16 × 4 cases)
  floor = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 0 }, { 4, 0 }, { 5, 0 }, { 6, 0 }, { 7, 0 } },
  -- Variantes de sol : 1-3 herbe, 4-5 herbe sombre / mousse, 6-7 dalle ancienne, 8 terre
  wall_row = 1,               -- 16 lisières de jungle, colonne = masque des voisins murs (N=1, E=2, S=4, O=8)
  secret_crack = { 0, 2 },
  vines = { { 1, 2 }, { 2, 2 } },
  torch = { { 3, 2 }, { 4, 2 } },  -- pilier de pierre + flamme (2 images)
  shadow_top = { 5, 2 }, shadow_left = { 6, 2 }, shadow_corner = { 7, 2 },
  door_closed = { 8, 2 }, door_open = { 9, 2 },
  exit = { 10, 2 }, entrance = { 11, 2 },
  rubble = { 12, 2 },
  ruin_face = { { 13, 2 }, { 14, 2 } }, -- muret de ruine remplaçant les troncs par endroits
  decor = { { 0, 3 }, { 1, 3 }, { 2, 3 }, { 3, 3 }, { 4, 3 } }, -- herbe, racines, cailloux, fleurs, fleurs luminescentes
  -- Grands arbres 48×48 (rectangles en pixels : x, y, largeur, hauteur), posés dans la jungle pleine
  trees = { { 0, 64, 48, 48 }, { 48, 64, 48, 48 } },

  -- Planche « objects » (16 × 3 cases)
  coin = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 0 } },
  chest_closed = { 4, 0 }, chest_open = { 5, 0 },
  lever_up = { 6, 0 }, lever_down = { 7, 0 },
  key = { 8, 0 }, pedestal = { 9, 0 }, artifact = { 10, 0 },
  spikes_in = { 0, 1 }, spikes_out = { 1, 1 },
  dart_hole = { 2, 1 }, fragile_floor = { 3, 1 },
  flame_vent = { 4, 1 }, flame = { { 5, 1 }, { 6, 1 } },
  spider = { { 0, 2 }, { 1, 2 } }, snake = { { 2, 2 }, { 3, 2 } }, scorpion = { { 4, 2 }, { 5, 2 } },

  -- Décor d'ossements (illustrations du développeur converties en pixel art :
  -- _sources/decor/make_bone_decor.py). Posé au sol dans certaines salles, sans collision.
  bones = {
    image = "assets/gfx/decor_bones.png", cell_w = 26, cell_h = 19, count = 2, -- 1 = tas d'os, 2 = crânes
    room_chance = 40,   -- % de salles qui reçoivent un tas
    secret_chance = 80, -- % de salles secrètes (ambiance)
  },

  -- Herses de pics et dalles de pression (illustrations du développeur redessinées en pixel art :
  -- _sources/traps/make_trap_tiles.py). Images de 16×24 px : la case occupe les 16 px du bas.
  mechanisms = {
    image = "assets/gfx/traps_jungle.png", frame_w = 16, frame_h = 24,
    spikes_up = 1, spikes_half = 2, spikes_down = 3, plate_up = 4, plate_down = 5,
    spikes_anim = 0.12, -- s : image intermédiaire quand les pics montent ou descendent
  },

  -- Planche « hero » : images de 16 × 24 px, 4 images de marche par rangée
  hero = { frame_w = 16, frame_h = 24, frames = 4,
           rows = { S = 0, SE = 1, E = 2, NE = 3, N = 4 } },
}
