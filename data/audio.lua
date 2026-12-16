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
    hurt = { file = "assets/audio/sfx/hurt.mp3", volume = 0.8 }, -- le héros perd un cœur (coup ou poison),
                                     -- 14/12/2026 ; 0,8 s, rien à couper
    artifact = { file = "assets/audio/sfx/artifact.mp3", volume = 0.9 }, -- le héros prend l'artefact (« woohoo ! »),
                                     -- 14/12/2026 ; 2 s, rien à couper
    key = { file = "assets/audio/sfx/key.mp3", volume = 0.8 },   -- clé ramassée (ancienne ou des sorties) ; silence final coupé (8,4 s → 4 s)
  },
  -- Musiques (15/12/2026), en boucle. Dans les temples : selon l'ordre de visite (temple_music : 1er
  -- labyrinthe visité, 2e…, 16/12/2026) ; un temple peut aussi imposer la sienne (champ music de data/world.lua).
  temple_music = { "maze", "temple2", "temple3", "temple4", "temple5" },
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
  },
}
