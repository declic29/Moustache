-- src/core/clock.lua — Temps du jeu.
--   real_time : temps simulé réel (interface, musique)
--   game_time : temps du gameplay, affecté par time_scale (sablier, GAME_RULES.md §7.4)
--   alpha     : fraction du pas suivant, pour une éventuelle interpolation du rendu
local clock = {
  real_time = 0,
  game_time = 0,
  time_scale = 1,
  step = 0,
  alpha = 0,
  frame = 0,
}

function clock.advance(step)
  clock.step = step
  clock.real_time = clock.real_time + step
  clock.game_time = clock.game_time + step * clock.time_scale
  clock.frame = clock.frame + 1
end

-- Durée de gameplay correspondant à un pas réel.
function clock.game_dt(step)
  return step * clock.time_scale
end

return clock
