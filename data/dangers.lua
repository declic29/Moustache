-- data/dangers.lua — Santé, pièges, créatures et accessoires (Mission 07). Valeurs provisoires.
-- Décisions : D01 + D28 (3 cœurs par temple, 9 vies par monde), D02 (charges par visite),
-- D14 (aucun moyen de repousser une créature). Temps en secondes, distances en pixels logiques.
return {
  health = {
    hearts = 3,
    invulnerable = 1.2,     -- après un coup : clignotement, aucun nouveau dégât
    lives_per_world = 9,
  },
  poison = {
    tick = 6,               -- perte d'un cœur toutes les 6 s…
    duration = 13,          -- … pendant 13 s (2 cœurs au plus) si l'antidote n'est pas pris
  },
  -- Portrait du chat en haut à gauche (rendus du développeur, _sources/portraits/) :
  -- la tête change à chaque vie perdue ; brèves réactions quand il est touché ou content.
  portraits = {
    image = "assets/gfx/cat_portraits.png", frame = "assets/gfx/portrait_frame.png", size = 48, border = 5,
    order = { "tongue", "giggle", "neutral", "surprized", "cross", "beg", "facepalm" }, -- ordre de la planche
    by_lives = { [9] = "tongue", [8] = "giggle", [7] = "neutral", [6] = "surprized", [5] = "cross",
                 [4] = "cross", [3] = "facepalm", [2] = "beg", [1] = "beg" },
    reactions = true,       -- false : seulement la tête liée aux vies
    hurt = "surprized", joy = "giggle", reaction_time = 1.0,
    size_mm = 14,           -- taille du cadre à l'écran (approximative, multiple entier)
  },
  death = {
    duration = 2.5,         -- durée du message « une vie perdue » avant de repartir
  },

  -- Pièges : cycle propre à chaque piège (décalé selon son numéro) ; tout piège est annoncé
  traps = {
    spikes = { period = 3.2, warn = 0.6, active = 0.9 },        -- pics qui sortent du sol
    flames = { period = 3.6, warn = 0.7, active = 1.0 },        -- jet de flammes
    darts = { period = 2.8, warn = 0.5, speed = 120, range = 10 }, -- fléchette tirée en ligne droite
    fragile_floor = { crack = 0.7, open = 4.0 },                -- se fissure sous le joueur, s'effondre
  },

  creatures = {
    spider = { speed = 28, damage = 1 },                         -- patrouille d'un mur à l'autre
    snake = { wake_tiles = 3, alert = 0.5, charge_speed = 110,   -- dort, s'éveille, charge en ligne droite
              charge_time = 1.1, rest = 1.6, poison = true },
    scorpion = { speed = 36, turn_min = 0.8, turn_max = 2.2, damage = 1 }, -- erre dans sa salle
    hitbox = 5,             -- demi-côté de la boîte des créatures
  },

  -- Accessoires (D02 : charges rechargées à chaque visite du temple)
  items = {
    hourglass = { charges = 2, duration = 5, time_scale = 0.4 },  -- sablier : ralentit le temple, pas le chat
    torch = { charges = 2, duration = 30, light = 120, reveal_tiles = 5 }, -- torche : lumière + révèle
    antidote = { charges = 2 },                                    -- antidote : soigne le poison
  },
}
