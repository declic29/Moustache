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

  -- Artefact de la salle du trésor (pixel art du développeur, taille d'origine) :
  -- statue d'ange dorée pour le monde de la jungle. Un artefact par monde à terme.
  artifact = { image = "assets/gfx/artifact_socks.png", glow = { 1.0, 0.8, 0.35 }, float = true }, -- chaussettes en or massif (07/12/2026)

  -- Coffre en bois animé (pixel art du développeur, 16 px) : planche de 10 colonnes × 2 rangées.
  -- Images numérotées de 1 à 20, rangée par rangée (1–10 en haut, 11–20 en bas).
  -- Depuis le 06/12/2026 : coffre au trésor (planche du développeur, 16 images en une rangée,
  -- _sources/items/make_chest.py) : 1–4 ouverture, 5–8 ouvert, 9–12 fermeture, 13–16 fermé.
  -- Images de 22×19 px posées au pied de la case (elles dépassent un peu de la case de 16 px).
  -- Ancien coffre en bois (assets/gfx/chest_wooden.png) conservé : cell_w = 16, cell_h = 16,
  -- columns = 10, closed = 11, shimmer = {11..16}, opening = {17..20}, open = 20.
  chest_anim = {
    image = "assets/gfx/chest_treasure.png", cell_w = 22, cell_h = 19, columns = 16,
    closed = 13, shimmer = { 13, 14, 15, 16, 15, 14 },  -- reflets qui passent sur le coffre fermé
    shimmer_every = 3.5, shimmer_fps = 8,
    opening = { 1, 2, 3, 4, 5, 6 }, opening_fps = 14, open = 6,
  },

  -- Cascade animée (pixel art du développeur, _sources/waterfall/) : une par temple, contre le mur
  -- du haut d'une salle, comme une cascade qui sort du mur. Décor sans collision.
  waterfall = { image = "assets/gfx/waterfall.png", frames = 5, frame_time = 0.21, min_room_w = 6,
                base = 6, -- px de rochers du bassin qui débordent sur le sol
                light = { radius = 60, color = { 0.55, 0.85, 1.0 } } },

  -- Gouffre et pont de corde (06/12/2026). Pont : planche du développeur convertie en pixel art
  -- (_sources/bridge/make_bridge.py), 12 images : 1 au repos, 2–8 le pont tangue quand on marche
  -- dessus, 9–12 il se stabilise. Vide : tuiles dessinées par code (_sources/bridge/make_chasm.py),
  -- 1–2 paroi rocheuse (rangée du haut), 3–4 vide avec le rebord côté joueur (rangée du bas).
  chasm = { image = "assets/gfx/chasm_jungle.png",
            dirt = "assets/gfx/chasm_dirt.png" }, -- paroi de terre (planche du développeur, 07/12/2026)
  bridge = { image = "assets/gfx/bridge_jungle.png", frames = 12,
             sway = { 2, 3, 4, 5, 6, 7, 8 }, settle = { 9, 10, 11, 12 }, fps = 10,
             bob = { [3] = 1, [5] = 1, [7] = 1 } }, -- le chat s'enfonce d'1 px sur ces images

  -- Rivière et piranha (planche du développeur, 06/12/2026, _sources/river/make_river.py).
  -- Rivière : 7 images de 64×176 px (eau au milieu, berges fixes), recadrée à la hauteur de la salle ;
  -- water_center = colonne du milieu de l'eau dans l'image, posée au milieu des 2 cases d'eau.
  -- Piranha : rangée 1 (images 1–8) nage et bond, rangée 2 (9–16) gerbe d'eau qui retombe ;
  -- images posées sur la surface de l'eau. Règles du piranha : data/dangers.lua.
  river = { image = "assets/gfx/river_jungle.png", frames = 7, fps = 6, water_center = 34 },
  piranha = { image = "assets/gfx/piranha.png" },

  -- Éboulement de l'évasion (planche du développeur, 06/12/2026, _sources/collapse/make_collapse.py) :
  -- 18 images de 33×41 px. 1 tas de rochers (reste sur la case éboulée), 2–3 il se fissure,
  -- 4–6 les rochers tombent, 7–12 nuage de poussière, 13–18 il se dissipe.
  -- Quand le plafond cède : tas (image « pile ») + images « fall » jouées par-dessus.
  collapse = { image = "assets/gfx/rock_collapse.png", frames = 18, pile = 1, fall = { 6, 18 }, fps = 13,
               sink = 2 }, -- px : le pied du tas descend un peu sous la case

  -- Herbes, buttes, souches et racines (planche « tileset_grass_platform » du développeur, 07/12/2026,
  -- _sources/grass/make_grass.py). Avec parcimonie : une touffe ou butte dans environ 4 salles sur 10,
  -- des herbes retombantes en haut du mur du fond dans environ 1 salle sur 2, au plus 2 souches et
  -- 1 racine épineuse par temple. Jamais sur un piège, une créature, un coffre, une dalle, une pièce…
  grass = { image = "assets/gfx/decor_grass.png", layout = "data.decor_grass_layout",
            ground_permille = 400, mid_area = 24, big_area = 48,
            small = { "tuft_small", "tuft_rock", "tuft_mid" }, mid = { "mound" }, big = { "mound_big" },
            hang_permille = 500, hang_max = 2,
            stumps_max = 2, stump_permille = 250, thorns_max = 1, thorn_permille = 150 },

  -- Branches d'arbre au-dessus des allées (planche du développeur, 07/12/2026,
  -- _sources/branches/make_branches.py) : 2 branches (cases de 121×70 px, posées en bas).
  -- Dessinées au-dessus du chat (il passe dessous), avec une ombre au sol et un léger décalage selon
  -- la caméra (effet de hauteur). Transparentes quand le chat est dessous. Jamais au-dessus d'un
  -- piège, d'une créature, d'un coffre, d'une dalle, d'une pièce, d'une porte ou d'une sortie.
  branches = { image = "assets/gfx/branches_jungle.png", count = 2, cell_w = 121, cell_h = 70,
               max = 5, per_room_permille = 450, min_room = 5,
               parallax = 0.06,   -- décalage selon la caméra (plus haut que le sol)
               lift = 10,         -- px : la branche flotte au-dessus de son ombre
               fade = 0.4,        -- opacité quand le chat est dessous
               shadow = 0.22 },   -- opacité de l'ombre au sol

  -- Décor des salles : data/props.lua (planche « Megaprops_furniture_7 »)
  props = "data.props",

  -- Planche « hero » : images de 16 × 24 px, 4 images de marche par rangée
  hero = { frame_w = 16, frame_h = 24, frames = 4,
           rows = { S = 0, SE = 1, E = 2, NE = 3, N = 4 } },
}
