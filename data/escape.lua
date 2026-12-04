-- data/escape.lua — Prise de l'artefact, évasion, score et médailles (Mission 08). Valeurs provisoires.
-- Décisions appliquées : D03 (le sablier ralentit aussi le compte à rebours), D06 (l'entrée est une
-- sortie, sauf si un éboulement la bouche), D07 (option C), D08 (reliques perdues en cas d'échec),
-- D09 (score composite), D13 (pas de confirmation, message d'aide), D21, D24 (rang aussi par l'entrée).
return {
  warn_time = 1.5,          -- s : poussière et grondement avant chaque éboulement (au moins 1,5 s)
  trap_speedup = 1.3,       -- pendant l'évasion, les pièges tournent 1,3 fois plus vite (toujours annoncés)
  alarm_shake = { 4, 0.8 }, -- secousse à la prise de l'artefact
  collapse_shake = { 3, 0.4 },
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
