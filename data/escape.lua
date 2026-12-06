-- data/escape.lua — Prise de l'artefact, évasion, score et médailles (Mission 08). Valeurs provisoires.
-- Décisions appliquées : D03 (le sablier ralentit aussi le compte à rebours), D06 (l'entrée est une
-- sortie, sauf si un éboulement la bouche), D07 (option C), D08 (reliques perdues en cas d'échec),
-- D09 (score composite), D13 (pas de confirmation, message d'aide), D21, D24 (rang aussi par l'entrée).
return {
  warn_time = 1.5,          -- s : poussière et grondement avant chaque éboulement (au moins 1,5 s)
  trap_speedup = 1.3,       -- pendant l'évasion, les pièges tournent 1,3 fois plus vite (toujours annoncés)
  alarm_shake = { 5, 1.0 }, -- secousse à la prise de l'artefact
  collapse_shake = { 6, 0.7 },  -- éboulement : forte secousse, flash et nuage de poussière
  warn_shake = 2.5,             -- grondement pendant l'annonce d'un éboulement

  -- Ambiance d'urgence pendant l'évasion (effets visuels, retour du développeur le 04/12/2026) :
  -- secousses par intermittence avec petits flashs rouges, bord rouge qui pulse, de plus en plus fort
  urgency = {
    rumble_every = { 1.8, 4.0 },  -- s entre deux secousses au début de l'évasion…
    rumble_every_end = { 0.7, 1.6 }, -- … et à la fin du compte à rebours
    rumble_shake = { 2.5, 0.45 }, -- amplitude (px) et durée de chaque secousse
    flash = { 0.28, 0.2 },        -- petit flash rouge : opacité maximale et durée
    vignette = { 0.12, 0.45 },    -- bord rouge : opacité au début et à la fin
    pulse_hz = { 1.2, 3.0 },      -- vitesse des pulsations du bord rouge (début, fin)
    -- 06/12/2026 : temple « chargé » de poussière et de chutes de pierres pendant tout le compte à rebours
    alarm_falls = 4,              -- chutes de pierres autour du chat à la prise de l'artefact
    falls_every = { 0.45, 0.9 },  -- s entre deux chutes de pierres au début…
    falls_every_end = { 0.2, 0.4 }, -- … et à la fin
    dust_rate = { 30, 90 },       -- grains de poussière et gravillons qui tombent du plafond (par seconde)
    dust_haze = { 0.05, 0.14 },   -- voile de poussière brun sur tout l'écran (début, fin)
  },
  hint_tiles = 5,           -- message d'aide quand le chat s'approche de l'artefact
  hourglass_slows_countdown = true, -- D03

  -- Score sur 1000 (D09) : chaque critère compte selon sa part (0 à 1) × son poids
  score = {
    time = 400,     -- part du compte à rebours restante à la sortie
    gold = 200,     -- or ramassé / or du temple
    secrets = 200,  -- secrets trouvés / total
    relics = 100,   -- reliques prises / total
    health = 100,   -- cœurs restants / cœurs max
  },
  medals = { silver = 550, gold = 800 }, -- bronze = évasion réussie
}
