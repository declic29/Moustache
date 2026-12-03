-- tools/gen_stats.lua — Statistiques du générateur sur de nombreuses seeds.
-- Usage : luajit tools/gen_stats.lua [nombre_de_seeds]   (depuis la racine du projet)
package.path = "./?.lua;" .. package.path
local generator = require("src.gen.generator")

local count = tonumber(arg and arg[1]) or 1000
for difficulty = 1, 5 do
  local ok, attempts_total, max_attempts, worst_ms, total_ms = 0, 0, 0, 0, 0
  local exits, locks, secrets, rooms, countdown, entrance_collapses = 0, 0, 0, 0, 0, 0
  local reasons = {}
  for seed = 1, count do
    local t0 = os.clock()
    local t, why = generator.generate(seed * 7919, difficulty)
    local ms = (os.clock() - t0) * 1000
    total_ms = total_ms + ms
    if ms > worst_ms then worst_ms = ms end
    if t then
      ok = ok + 1
      attempts_total = attempts_total + t.attempt + 1
      if t.attempt + 1 > max_attempts then max_attempts = t.attempt + 1 end
      exits = exits + #t.exits; locks = locks + #t.locks; secrets = secrets + #t.secrets
      rooms = rooms + #t.rooms; countdown = countdown + t.collapse_plan.countdown
      for _, ev in ipairs(t.collapse_plan.events) do
        if ev.kind == "entrance" then entrance_collapses = entrance_collapses + 1 end
      end
    end
    for _, r in ipairs(why or {}) do
      local code = r:match("(V%d)") or r:match("essai %d+ : ([^;]+)") or r
      reasons[code] = (reasons[code] or 0) + 1
    end
  end
  print(string.format("Difficulté %d : %d/%d valides | essais moy %.2f max %d | temps moy %.1f ms max %.1f ms",
    difficulty, ok, count, attempts_total / math.max(1, ok), max_attempts, total_ms / count, worst_ms))
  print(string.format("   moyenne : %.1f salles, %.2f sorties, %.2f verrous, %.2f secrets, compte à rebours %.0f s, entrée bouchée %d %%",
    rooms / ok, exits / ok, locks / ok, secrets / ok, countdown / ok, math.floor(100 * entrance_collapses / ok)))
  local keys = {}
  for k in pairs(reasons) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do print(string.format("   rejet « %s » : %d", k, reasons[k])) end
end
