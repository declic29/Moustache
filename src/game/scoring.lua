-- src/game/scoring.lua — Score composite, médaille et records d'une évasion (Mission 08, D09). Lua pur.
local default_cfg = require("data.escape")

local scoring = {}

local function part(a, b)
  if not b or b <= 0 then return 1 end
  return math.max(0, math.min(1, a / b))
end

-- s : { time_left, countdown, gold_taken, gold_total, secrets_found, secrets_total,
--       relics_taken, relics_total, hearts, max_hearts }
-- Retourne { score, medal = "bronze"|"silver"|"gold", parts = { time = …, … } }
function scoring.compute(s, cfg)
  cfg = cfg or default_cfg
  local parts = {
    time = part(s.time_left, s.countdown),
    gold = part(s.gold_taken, s.gold_total),
    secrets = part(s.secrets_found, s.secrets_total),
    relics = part(s.relics_taken, s.relics_total),
    health = part(s.hearts, s.max_hearts),
  }
  local score = 0
  local points = {}
  for name, weight in pairs(cfg.score) do -- somme : l'ordre est sans effet
    points[name] = math.floor(parts[name] * weight + 0.5)
    score = score + points[name]
  end
  local medal = "bronze"
  if score >= cfg.medals.gold then medal = "gold" elseif score >= cfg.medals.silver then medal = "silver" end
  return { score = score, medal = medal, parts = parts, points = points }
end

local MEDAL_RANK = { bronze = 1, silver = 2, gold = 3 }

-- Met à jour les records du temple (results, table sauvegardée). exit_key : "e1", "e2", "entrance"…
-- Retourne la liste des records battus : { "score", "time", "medal", "exit_time" }.
function scoring.update_records(results, result, escape_time, exit_key)
  local beaten = {}
  results.escapes = (results.escapes or 0) + 1
  if not results.best_score or result.score > results.best_score then
    results.best_score = result.score
    beaten[#beaten + 1] = "score"
  end
  if not results.best_time or escape_time < results.best_time then
    results.best_time = escape_time
    beaten[#beaten + 1] = "time"
  end
  if not results.best_medal or MEDAL_RANK[result.medal] > MEDAL_RANK[results.best_medal] then
    results.best_medal = result.medal
    beaten[#beaten + 1] = "medal"
  end
  results.exits = results.exits or {}
  local ex = results.exits[exit_key] or {}
  if not ex.best_time or escape_time < ex.best_time then
    ex.best_time = escape_time
    beaten[#beaten + 1] = "exit_time"
  end
  results.exits[exit_key] = ex
  return beaten
end

return scoring
