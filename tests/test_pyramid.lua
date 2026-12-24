-- tests/test_pyramid.lua — Le Cœur de la Pyramide (23/12/2026) : 4 leviers dans un ordre précis (essais et
-- erreurs), coffre, sceptre patte de chat, mur qui s'écroule, grande porte qui ne s'ouvre qu'avec le sceptre.
local h = require("tests.helpers")
local GridMap = require("src.game.grid_map")
local pyramid = require("src.gen.pyramid")
local P = require("src.game.pyramid_level")

local function setup(seed, progress, progression)
  local t = pyramid.build(seed or 5)
  local map = GridMap.from_temple(t, 16)
  progress, progression = progress or {}, progression or {}
  return P.new(t, map, progress, progression), t, map, progress, progression
end

local function run(pl, secs)
  for _ = 1, math.ceil(secs / 0.05) do pl:update(0.05, 100, 100) end
end

local function has(events, kind)
  for _, e in ipairs(events) do if e.type == kind then return e end end
  return nil
end

return {
  { name = "pyramide : un mauvais levier fait tout remonter", fn = function()
    local pl, t = setup(11)
    local o = t.pyramid.order
    pl:pull(o[1])
    run(pl, 0.7)
    pl:pull(o[3]) -- pas le 2e
    run(pl, 0.7)
    local ev = pl:take_events()
    h.is_true(has(ev, "lever_wrong") ~= nil, "erreur signalée")
    run(pl, 0.6)
    for i, l in ipairs(pl.levers) do h.is_true(not l.down, "levier " .. i .. " remonté") end
    h.eq(pl.next, 1, "on recommence au début")
    h.is_true(not pl.solved, "pas résolu")
  end },
  { name = "pyramide : le bon ordre ouvre le coffre, le sceptre va dans la main", fn = function()
    local pl, t, map, progress, progression = setup(12)
    pl:open_chest()
    h.is_true(has(pl:take_events(), "chest_locked") ~= nil, "coffre fermé avant les leviers")
    for _, i in ipairs(t.pyramid.order) do pl:pull(i) run(pl, 0.7) end
    h.is_true(pl.solved and progress.pyramid.solved, "résolu et sauvegardé")
    pl:take_events()
    pl:open_chest()
    run(pl, P.CHEST_OPEN_TIME + P.SCEPTER_RISE + P.SCEPTER_FLY + 0.2)
    local ev = pl:take_events()
    h.is_true(has(ev, "scepter_taken") ~= nil, "sceptre pris")
    h.is_true(progression.scepter == true, "le sceptre reste au chat partout")
    run(pl, P.WALL_DELAY + 0.1)
    local wb = has(pl:take_events(), "wall_break")
    h.is_true(wb ~= nil, "le mur s'écroule")
    for _, w in ipairs(t.pyramid.wall) do h.eq(map:get(w[1], w[2]), GridMap.FLOOR, "mur ouvert") end
  end },
  { name = "pyramide : la grande porte ne s'ouvre qu'avec le sceptre", fn = function()
    local pl, t, map = setup(13)
    pl:open_wall(true)
    pl:try_door()
    h.is_true(has(pl:take_events(), "door_locked") ~= nil, "sans sceptre : fermée")
    for _, d in ipairs(t.pyramid.door) do h.eq(map:get(d[1], d[2]), GridMap.DOOR, "porte fermée") end
    local pl2, t2, map2 = setup(13, {}, { scepter = true })
    pl2:open_wall(true)
    pl2:try_door()
    h.is_true(has(pl2:take_events(), "door_open") ~= nil, "avec le sceptre : ouverte")
    for _, d in ipairs(t2.pyramid.door) do h.eq(map2:get(d[1], d[2]), GridMap.DOOR_OPEN, "porte ouverte") end
  end },
  { name = "pyramide : reprise d'une partie (leviers, mur, porte gardés)", fn = function()
    local progress = { pyramid = { solved = true, chest_open = true, scepter = true, wall_broken = true, door_open = true } }
    local pl, t, map = setup(14, progress, { scepter = true })
    h.is_true(pl.solved and pl.scepter == "held", "état repris")
    h.eq(map:get(t.pyramid.wall[1][1], t.pyramid.wall[1][2]), GridMap.FLOOR, "mur déjà tombé")
    h.eq(map:get(t.pyramid.door[1][1], t.pyramid.door[1][2]), GridMap.DOOR_OPEN, "porte déjà ouverte")
  end },
  { name = "fin du jeu : tableaux des scores", fn = function()
    local prof = require("src.progression.profile").new(require("src.save.backend_memory").new():as_backend(), "t")
    prof:new_game(4)
    prof.data.progression.gold_total = 321
    local tb = require("src.scenes.ending").tables(prof)
    h.eq(#tb.egypt.rows, 5, "5 temples d'Égypte")
    h.eq(#tb.game.rows, 3, "3 mondes jouables")
    h.eq(tb.game.gold, 321, "or ramassé")
  end },
}
