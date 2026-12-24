-- data/temple_gen.lua — Paramètres de génération des temples (GAME_RULES.md §2).
-- Décisions du 03/12/2026 : exploration < 10 min, 1 à 3 sorties, l'entrée compte comme sortie
-- pendant l'évasion mais peut être bouchée par un éboulement (D06).
-- Toutes les probabilités sont en pour mille (entiers) : pas de flottants dans les décisions.
return {
  max_attempts = 24,           -- essais avant repli sur des paramètres simplifiés
  room_margin = 2,             -- espace minimal (cases) entre deux salles
  wide_corridor_permille = 300,-- couloirs de 2 cases de large
  loop_permille = 250,         -- couloirs supplémentaires (boucles) par rapport au nombre de salles
  entrance_collapse_permille = 1000, -- 06/12/2026 : l'entrée est toujours bouchée…
  entrance_blocked_at_start = true,  -- … par un rocher, dès la prise de l'idole
  countdown_min = 30,          -- secondes
  countdown_margin = 1.4,      -- V7 : compte à rebours ≥ 1,4 × temps minimal d'évasion
  player_speed = 72,           -- px/s, calcul du temps minimal d'évasion. Laissé à 72 quand le héros est passé à
                               -- 84 puis 96 (20/12/2026) : temples et chronos identiques, plus de marge à l'évasion

  -- Par difficulté (1 à 5). Tailles revues à la baisse pour viser < 10 min d'exploration.
  difficulties = {
    { size = 40, rooms = { 7, 9 },   room_size = { 4, 8 },  locks = { 1, 1 }, secrets = { 1, 1 }, exits = { 1, 2 },
      traps = 2,  creatures = 1, collapses = 1, countdown_factor = 3.0, coins_per_room = { 2, 4 } },
    { size = 48, rooms = { 9, 11 },  room_size = { 4, 8 },  locks = { 1, 2 }, secrets = { 1, 1 }, exits = { 1, 3 },
      traps = 4,  creatures = 2, collapses = 2, countdown_factor = 2.6, coins_per_room = { 2, 4 } },
    { size = 56, rooms = { 11, 13 }, room_size = { 4, 9 },  locks = { 1, 2 }, secrets = { 1, 2 }, exits = { 1, 3 },
      traps = 6,  creatures = 3, collapses = 2, countdown_factor = 2.2, coins_per_room = { 2, 5 } },
    { size = 64, rooms = { 13, 15 }, room_size = { 4, 9 },  locks = { 2, 2 }, secrets = { 2, 2 }, exits = { 1, 3 },
      traps = 8,  creatures = 4, collapses = 3, countdown_factor = 1.9, coins_per_room = { 2, 5 } },
    { size = 72, rooms = { 15, 17 }, room_size = { 4, 10 }, locks = { 2, 2 }, secrets = { 2, 2 }, exits = { 1, 3 },
      traps = 10, creatures = 5, collapses = 3, countdown_factor = 1.6, coins_per_room = { 3, 5 } },
  },

  -- Verrous (Mission 06) : clé ancienne, levier, ou herse de pics baissée par une dalle de pression
  -- 06/12/2026 (demande du développeur) : les seules portes du jeu sont celle de la salle de l'idole
  -- (clé ancienne) et celles des sorties (clé des sorties). Les autres verrous sont des herses de pics
  -- baissées par une dalle de pression (pas des portes). Anciennement : { "key", "lever", "plate" }.
  lock_kinds = { "plate" },
  -- Dalles surprise (décisions du 03/12/2026) :
  secret_plate_permille = 500,            -- une salle secrète sur deux a une dalle qui ouvre son mur
  -- Salles au trésor (04/12/2026) : petites salles murées remplies de pièces, ouvertes par une dalle
  -- de la salle voisine ; les pièces disparaissent peu après l'ouverture (data/interactions.lua)
  vaults = { 2, 3 },
  -- Serpents garantis par difficulté (06/12/2026) : les autres créatures s'y ajoutent
  snakes = { 2, 2, 2, 3, 3 },
  vault_coins = { 4, 7 },
  closing_traps = { 0, 1, 1, 1, 2 },
  -- Gouffres franchis par un pont de corde (06/12/2026), par difficulté : 1 ou 2 si une salle s'y prête
  -- (au moins 7 × 6 cases, sans ouverture sur les côtés de la bande de vide)
  chasms = { 1, 1, 1, 2, 2 },
  -- Rivières à piranhas (06/12/2026), par difficulté : coulent du haut en bas d'une salle (au moins 6 cases
  -- de large), 2 cases d'eau à traverser à gué. Les piranhas : data/dangers.lua (section piranha).
  rivers = { 1, 1, 1, 1, 2 },
  -- Bouches à flammes (16/12/2026), par difficulté : en plus des autres pièges ; elles ne s'allument qu'à
  -- partir du 3e labyrinthe visité (la veste d'aventurier en protège).
  flames = { 0, 2, 2, 3, 4 },
  -- Portes de sortie (06/12/2026) : chaque sortie a une porte ; une seule « clé des sorties », dans un
  -- coffre, les ouvre toutes. L'entrée reste ouverte (mais un éboulement peut la boucher, D06).
  exit_doors = true,      -- par difficulté : dalles qui lèvent des pics derrière le joueur

  -- 06/12/2026 : pièges à loup (2 sur 3) et pics du sol (1 sur 3) ; flammes et sol fragile retirés
  -- (fléchettes retirées le 03/12/2026). Les anciens temples gardent leurs pièges.
  trap_kinds = { "bear_trap", "bear_trap", "spikes" },
  -- 06/12/2026 : plus d'araignées (trop petites, on les voyait mal) ; anciennement { "spider", "snake", "scorpion" }
  creature_kinds = { "snake", "scorpion" },

  -- Réglages propres à un monde (17/12/2026, Mission 14), appliqués par-dessus les précédents :
  --   cfg : paramètres généraux ; params : paramètres de chaque difficulté.
  -- Souterrain (donjons, demande du développeur) : on garde les pics et les jets de flammes (et les autres
  -- pièges du jeu) ; ni rivière ni piranha, ni serpent, ni scorpion. Monstres du donjon : le squelette
  -- (17/12/2026) et l'araignée (18/12/2026), tirés au hasard, autant que de créatures prévues par la
  -- difficulté (1 à 5).
  worlds = {
    souterrain = {
      cfg = { rivers = { 0, 0, 0, 0, 0 }, snakes = { 0, 0, 0, 0, 0 }, creature_kinds = { "skeleton", "spider" } },
    },
    -- Égypte (Mission 15, 21/12/2026, demandes du développeur) : temples de grès (data/tilesets/egypte.lua),
    -- sans rivière ni piranha (pas de graphismes d'eau). Monstres : le scorpion et la momie, tirés au
    -- hasard (plus de serpent). Pas de pièges à loup, ni de pics du sol, ni de dalles qui lèvent des pics
    -- derrière le chat ; les bouches à flammes restent. Les herses de pics des verrous (baissées par une
    -- dalle de pression) restent : elles font partie de l'énigme du temple.
    egypte = {
      cfg = { rivers = { 0, 0, 0, 0, 0 }, snakes = { 0, 0, 0, 0, 0 }, creature_kinds = { "scorpion", "mummy" },
              trap_kinds = { "bear_trap" }, closing_traps = { 0, 0, 0, 0, 0 } },
      params = { traps = 0 },
    },
  },
}
