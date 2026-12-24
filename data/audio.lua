-- data/audio.lua — Sons du jeu (premiers bruitages fournis par le développeur, 06/12/2026 ;
-- le reste de l'audio : Mission 10). volume : 0 à 1, multiplié par le réglage « sfx_volume ».
return {
  sfx = {
    coin = { file = "assets/audio/sfx/coin.mp3", volume = 0.8 }, -- pièce ramassée
    found = { file = "assets/audio/sfx/found.mp3", volume = 0.85 }, -- clé ou carte qui sort d'un coffre
                                                                   -- (silence final coupé : 3,1 s → 1,5 s)
    snake = { file = "assets/audio/sfx/snake.mp3", volume = 0.8 }, -- un serpent se met en mouvement
                                                                   -- (silence final coupé : 8 s → 1,65 s)
    spikes = { file = "assets/audio/sfx/spikes.mp3", volume = 0.7 }, -- pics qui sortent du sol (près du
                                     -- chat), herse qui se referme, piège à loup qui se referme
    idol_room = { file = "assets/audio/sfx/idol_room.mp3", volume = 0.9 }, -- entrée dans la salle de l'idole
    secret_open = { file = "assets/audio/sfx/secret_open.mp3", volume = 0.85 }, -- dalle qui ouvre un passage
                                     -- secret (salle au trésor) ; silence final coupé (8 s → 3,5 s), 14/12/2026
    menu_select = { file = "assets/audio/sfx/menu_select.mp3", volume = 0.7 }, -- option validée (menu pause,
                                     -- écran titre) ; silence final coupé (5,7 s → 2,7 s), 14/12/2026
    hurt = { file = "assets/audio/sfx/hurt_oof.mp3", volume = 0.8 }, -- le héros perd un cœur (coup ou poison) :
                                     -- « oof » (20/12/2026, remplace l'« aïe » du 14/12/2026, hurt.mp3, gardé) ; 0,5 s
    artifact = { file = "assets/audio/sfx/artifact.mp3", volume = 0.9 }, -- le héros prend l'artefact (« woohoo ! »),
                                     -- 14/12/2026 ; 2 s, rien à couper
    footsteps = { file = "assets/audio/sfx/footsteps.ogg", volume = 0.6 }, -- pas « cartoon » en boucle tant que le
                                     -- héros se déplace (17/12/2026) ; extrait de 1,4 s à 17,55 s (16 s de pas réguliers)
    plop = { file = "assets/audio/sfx/plop.mp3", volume = 0.8 }, -- un piranha bondit hors de l'eau (19/12/2026) ;
                                     -- 0,3 s, rien à couper
    door_blocked = { file = "assets/audio/sfx/door_blocked.mp3", volume = 0.8 }, -- porte à clé touchée sans
                                     -- la clé (19/12/2026) ; silence final coupé (3,2 s → 0,7 s)
    flames = { file = "assets/audio/sfx/flames.mp3", volume = 0.7 }, -- les flammes jaillissent de leur bouche,
                                     -- près du chat (20/12/2026) ; silence final coupé (4 s → 0,9 s)
    scepter_fanfare = { file = "assets/audio/sfx/scepter_fanfare.mp3", volume = 0.85 }, -- fanfare de
                                     -- trompettes : le sceptre patte de chat arrive dans la main du chat (23/12/2026)
    runaway_steps = { file = "assets/audio/sfx/runaway_steps.mp3", volume = 0.8 }, -- pas rapides qui
                                     -- s'éloignent : le coffre rigolo détale (23/12/2026) ; silence final coupé (2,51 s → 2,11 s)
    antidote = { file = "assets/audio/sfx/antidote.mp3", volume = 0.8 }, -- le chat boit un antidote
                                     -- (23/12/2026) ; silences coupés (2,45 s → 1,69 s)
    merchant_talk = { file = "assets/audio/sfx/merchant_talk.mp3", volume = 0.8 }, -- marchand grenouille qui parle en arrivant au Marché (24/12/2026)
    chest_open = { file = "assets/audio/sfx/chest_open.mp3", volume = 0.8 }, -- ouverture d'un coffre, quel
                                     -- que soit son contenu (23/12/2026) ; silence final coupé (3,71 s → 1,87 s)
    shelf_drop = { file = "assets/audio/sfx/shelf_drop.mp3", volume = 0.8 }, -- « ding » scintillant quand le
                                     -- nouvel artefact tombe sur l'étagère (23/12/2026) ; silences coupés (2,53 s → 1,84 s)
    squirrel = { file = "assets/audio/sfx/squirrel.mp3", volume = 0.7 }, -- petit air rigolo de l'écureuil
                                     -- qui danse, près du chat (23/12/2026) ; silences coupés (6,35 s → 5,75 s)
    map_fragment = { file = "assets/audio/sfx/map_fragment.mp3", volume = 0.8 }, -- froissement de papier
                                     -- quand le chat ramasse un fragment de carte (22/12/2026) ; silence final coupé
    heart_lost = { file = "assets/audio/sfx/heart_lost.mp3", volume = 0.8 }, -- « non ! » d'une voix d'enfant
                                     -- quand le cœur perdu s'efface sur l'écran « une vie perdue » (22/12/2026) ;
                                     -- silences coupés (0,12 s au début, 0,28 s à la fin)
    skeleton_bones = { file = "assets/audio/sfx/skeleton_bones.mp3", volume = 0.6 }, -- cliquetis d'os d'un
                                     -- squelette qui marche près du chat (22/12/2026) ; silence final coupé (0,82 s → 0,75 s)
    key = { file = "assets/audio/sfx/key.mp3", volume = 0.8 },   -- clé ramassée (ancienne ou des sorties) ; silence final coupé (8,4 s → 4 s)
  },
  -- Ambiances (19/12/2026), en boucle par-dessus la musique, avec fondus d'entrée et de sortie (secondes).
  ambience = {
    collapse = { file = "assets/audio/sfx/collapse_ambience.ogg", volume = 0.9, fade_in = 1.5, fade_out = 2 },
    map_jungle = { file = "assets/audio/sfx/map_jungle_wind.ogg", volume = 0.6, fade_in = 2, fade_out = 1.5 },
                                     -- vent dans les herbes, carte de la jungle (23/12/2026) ; 103,7 s en boucle
    map_souterrain = { file = "assets/audio/sfx/map_souterrain.ogg", volume = 0.6, fade_in = 2, fade_out = 1.5 },
                                     -- « descente dans le donjon », carte du Souterrain (23/12/2026) ; 39,6 s en boucle
    map_egypte = { file = "assets/audio/sfx/map_egypte_desert.ogg", volume = 0.6, fade_in = 2, fade_out = 1.5 },
                                     -- insectes, corbeaux et oiseaux du désert, carte de l'Égypte (23/12/2026) ;
                                     -- 123,9 s en boucle, remonté de 20 dB (très faible à l'origine), souffle atténué
                                     -- « weird ambience » : tout le long de l'éboulement ; 21,2 s, fin fondue
                                     -- dans le début (boucle sans raccord)
  },
  -- Musiques (15/12/2026), en boucle. Dans les temples : selon l'ordre de visite (temple_music : 1er
  -- labyrinthe visité, 2e…, 16/12/2026) ; un temple peut aussi imposer la sienne (champ music de data/world.lua).
  temple_music = { "maze", "temple2", "temple3", "temple4", "temple5" },
  -- Musiques propres à un monde (19/12/2026), selon l'ordre de visite dans ce monde (1er donjon visité du
  -- Souterrain…) ; un rang sans musique propre reprend temple_music.
  world_music = {
    souterrain = { "souterrain1", "souterrain2", "souterrain3", "souterrain4", "souterrain5" },
    egypte = { "egypte1", "egypte2", "egypte3", "egypte4", "egypte5" }, -- 21/12/2026 : les 5 temples de
                                       -- l'Égypte, dans l'ordre de visite
  },
  music = {
    maze = { file = "assets/audio/music/winding_through_the_maze.ogg", volume = 0.55 }, -- « Winding Through
                                     -- the Maze » : 1er temple ; 0,4 s de silence retiré au début et à la fin
    temple2 = { file = "assets/audio/music/temple2.ogg", volume = 0.55 }, -- 2e labyrinthe visité (16/12/2026) ;
                                     -- 0,4 s de silence retiré à la fin
    temple3 = { file = "assets/audio/music/temple3.ogg", volume = 0.55 }, -- 3e labyrinthe visité (16/12/2026)
    temple4 = { file = "assets/audio/music/temple4.ogg", volume = 0.55 }, -- 4e labyrinthe visité (16/12/2026) ;
                                     -- silences retirés (0,4 s au début, 1,3 s à la fin)
    temple5 = { file = "assets/audio/music/temple5.ogg", volume = 0.55 }, -- 5e labyrinthe visité (16/12/2026) ;
                                     -- silences retirés (0,4 s au début, 0,5 s à la fin)
    pyramid = { file = "assets/audio/music/pyramid.ogg", volume = 0.55 }, -- intérieur de la pyramide
                                     -- (23/12/2026) ; silences retirés (0,14 s au début, 0,2 s à la fin)
    title = { file = "assets/audio/music/title.ogg", volume = 0.55 }, -- écran titre (21/12/2026) ;
                                     -- silences retirés (0,17 s au début, 0,6 s à la fin)
    egypte1 = { file = "assets/audio/music/egypte1.ogg", volume = 0.55 }, -- 1er temple visité de l'Égypte
                                     -- (remplacée le 23/12/2026, original _sources/audio/egypte1_v2_original.mp3) ;
                                     -- silences retirés (0,3 s au début, 0,4 s à la fin)
    egypte2 = { file = "assets/audio/music/egypte2.ogg", volume = 0.55 }, -- 2e temple visité de l'Égypte
                                     -- (21/12/2026) ; 0,16 s de silence retiré au début
    egypte3 = { file = "assets/audio/music/egypte3.ogg", volume = 0.55 }, -- 3e temple visité de l'Égypte
                                     -- (21/12/2026) ; 0,16 s de silence retiré au début
    egypte4 = { file = "assets/audio/music/egypte4.ogg", volume = 0.55 }, -- 4e temple visité de l'Égypte
                                     -- (21/12/2026) ; silences retirés (0,16 s au début, 0,5 s à la fin)
    egypte5 = { file = "assets/audio/music/egypte5.ogg", volume = 0.55 }, -- 5e temple visité de l'Égypte
                                     -- (21/12/2026) ; silences retirés (0,18 s au début, 1 s à la fin)
    souterrain1 = { file = "assets/audio/music/souterrain1.ogg", volume = 0.55 }, -- 1er donjon visité du
                                     -- Souterrain (19/12/2026) ; 0,7 s de silence retiré à la fin
    souterrain2 = { file = "assets/audio/music/souterrain2.ogg", volume = 0.55 }, -- 2e donjon visité du
                                     -- Souterrain (19/12/2026) ; 1,3 s de silence retiré à la fin
    souterrain3 = { file = "assets/audio/music/souterrain3.ogg", volume = 0.55 }, -- 3e donjon visité du
                                     -- Souterrain (19/12/2026) ; 1 s de silence retiré à la fin
    souterrain4 = { file = "assets/audio/music/souterrain4.ogg", volume = 0.55 }, -- 4e donjon visité du
                                     -- Souterrain (19/12/2026) ; 0,4 s de silence retiré à la fin
    souterrain5 = { file = "assets/audio/music/souterrain5.ogg", volume = 0.55 }, -- 5e donjon visité du
                                     -- Souterrain (19/12/2026) ; 0,2 s de silence retiré au début
  },
}
