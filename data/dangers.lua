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
  sound_tiles = 6, -- distance (cases) en deçà de laquelle on entend les pics sortir du sol
  traps = {
    spikes = { period = 3.2, warn = 0.6, active = 0.9 },        -- pics qui sortent du sol
    flames = { period = 3.6, warn = 0.7, active = 1.0 },        -- jet de flammes
    fragile_floor = { crack = 0.7, open = 4.0 },                -- se fissure sous le joueur, s'effondre
    -- Piège à loup (06/12/2026, planche du développeur) : visible mâchoires ouvertes ; se referme sur
    -- le chat (1 patte, chat coincé un instant), reste fermé, puis se rouvre tout seul
    bear_trap = { snap = 0.25, hold = 0.7, closed = 2.5, reopen = 0.45, margin = 4 },
  },

  creatures = {
    snake = { wake_tiles = 3, alert = 0.5, charge_speed = 110,   -- dort, s'éveille, charge en ligne droite
              charge_time = 1.1, rest = 1.6, poison = true },
    -- Squelette des donjons du Souterrain (17/12/2026) : erre dans sa salle ; s'il voit le chat à moins
    -- de sight_tiles cases, il le poursuit (sans quitter sa salle). Son coup de poing coûte un cœur, puis
    -- il reste étourdi dizzy secondes (le chat a le temps de s'éloigner).
    -- Araignée des donjons du Souterrain (18/12/2026) : erre dans sa salle ; si elle voit le chat à moins
    -- de sight_tiles cases, elle se ramasse (crouch s), puis bondit vers lui (leap_speed px/s pendant
    -- leap_time s) ; ensuite elle reprend son souffle (rest s). Sa morsure coûte un cœur.
    spider = { speed = 30, sight_tiles = 3.5, crouch = 0.45, leap_speed = 150, leap_time = 0.35, rest = 1.3,
               turn_min = 0.7, turn_max = 1.8, damage = 1 },
    skeleton = { speed = 22, chase_speed = 46, sight_tiles = 4, turn_min = 1.0, turn_max = 2.6,
                 damage = 1, dizzy = 1.8 },
    -- Momie des temples d'Égypte (21/12/2026) : comme le squelette, un peu plus lente (elle traîne ses
    -- bandelettes) ; elle court quand elle voit le chat, frappe (1 cœur), puis reste étourdie.
    mummy = { speed = 18, chase_speed = 42, sight_tiles = 4, turn_min = 1.2, turn_max = 2.8,
              damage = 1, dizzy = 1.8 },
    scorpion = { speed = 36, turn_min = 0.8, turn_max = 2.2, damage = 1, -- erre dans sa salle
                 poison = true },  -- piqûre : 1 cœur + poison (17/12/2026) ; le chapeau évite le poison
    -- Piranha (06/12/2026) : vit dans les rivières (1 par rivière, 2 si la salle a au moins 7 cases de haut).
    -- Quand le chat est dans l'eau : remous à l'endroit où il se trouve (annonce), puis le piranha
    -- jaillit et mord s'il est encore là. Il saute aussi de temps en temps, sans danger, quand le chat
    -- est près de la rivière (pour qu'on le voie venir).
    -- 06/12/2026 (retour du développeur) : il vise là où le chat va être, mord s'il le touche pendant
    -- tout le bond, et attaque vite quand le chat entre dans l'eau.
    piranha = { warn = 0.45, jump = 0.55, bite_at = 0.1, bite_radius = 12, splash = 0.5,
                cooldown = 0.9, enter_delay = 0.15, lead = 1.0, damage = 1, swim_speed = 14,
                ambient_tiles = 5, ambient_every = { 2.5, 5.5 }, tall_room = 7 },
    hitbox = 5,             -- demi-côté de la boîte des créatures
  },

  -- Accessoires (D02 : charges rechargées à chaque visite du temple)
  items = {
    hourglass = { charges = 2, duration = 5, time_scale = 0.4 },  -- sablier : ralentit le temple, pas le chat
    torch = { charges = 2, duration = 30, light = 120, reveal_tiles = 5 }, -- torche : lumière + révèle
    antidote = { charges = 2 },                                    -- antidote : soigne le poison
  },
}
