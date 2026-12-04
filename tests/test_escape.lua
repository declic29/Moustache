local h = require("tests.helpers")
local generator = require("src.gen.generator")
local GridMap = require("src.game.grid_map")
local Escape = require("src.game.escape")
local scoring = require("src.game.scoring")
local TempleState = require("src.game.temple_state")
local codec = require("src.save.codec")
local cfg = require("data.escape")

local function eq(a, b, msg)
  if a ~= b then error(string.format("%s : attendu %s, obtenu %s", msg or "égalité", tostring(b), tostring(a)), 2) end
end

local TS = 16
local FAR = { x = -1000, y = -1000, hw = 5, hh = 4 }

local function temple_with_collapses(min)
  for seed = 1, 500 do
    local t = generator.generate(seed, 4)
    if #t.collapse_plan.events >= (min or 2) then return t end
  end
  error("pas de temple avec éboulements")
end

local function run(esc, seconds, p)
  local events = {}
  for _ = 1, math.floor(seconds * 60) do
    esc:update(1 / 60, p or FAR)
    for _, e in ipairs(esc:take_events()) do events[#events + 1] = e end
  end
  return events
end

return {
  { name = "évasion : chaque éboulement est annoncé au moins 1,5 s avant", fn = function()
    local t = temple_with_collapses(2)
    local map = GridMap.from_temple(t, TS)
    local esc = Escape.new(t, map)
    local warn_at, fall_at = {}, {}
    local time = 0
    for _ = 1, math.floor((esc.countdown + 1) * 60) do
      esc:update(1 / 60, FAR)
      time = time + 1 / 60
      for _, e in ipairs(esc:take_events()) do
        local key = e.tiles and (e.tiles[1][1] .. "," .. e.tiles[1][2])
        if e.type == "collapse_warn" then warn_at[key] = time end
        if e.type == "collapse" then fall_at[key] = time end
      end
    end
    local n = 0
    for k, tf in pairs(fall_at) do
      n = n + 1
      h.is_true(warn_at[k] and tf - warn_at[k] >= cfg.warn_time - 0.02, "annonce avant l'éboulement " .. k)
    end
    eq(n, #t.collapse_plan.events, "tous les éboulements ont lieu avant la fin")
    for _, ev in ipairs(t.collapse_plan.events) do
      for _, c in ipairs(ev.tiles) do
        h.is_true(map:is_solid(c[1], c[2]), "case effondrée infranchissable")
      end
    end
  end },
  { name = "évasion : compte à rebours écoulé une seule fois ; reprise au même instant", fn = function()
    local t = temple_with_collapses(2)
    local map = GridMap.from_temple(t, TS)
    local esc = Escape.new(t, map)
    local ev = run(esc, esc.countdown + 0.5)
    local n = 0
    for _, e in ipairs(ev) do if e.type == "timeout" then n = n + 1 end end
    eq(n, 1, "une seule fin de chrono")
    eq(esc:time_left(), 0, "plus de temps")
    -- Reprise à mi-parcours : les éboulements déjà passés sont réappliqués sans événement
    local map2 = GridMap.from_temple(t, TS)
    local last = t.collapse_plan.events[#t.collapse_plan.events]
    local elapsed = last.time_ds / 10 + 0.1
    local esc2 = Escape.new(t, map2, { elapsed = elapsed })
    for _, e in ipairs(t.collapse_plan.events) do
      for _, c in ipairs(e.tiles) do h.is_true(map2:is_solid(c[1], c[2]), "éboulement réappliqué") end
    end
    eq(#esc2:take_events(), 0, "pas d'événement à la reprise")
    h.is_true(math.abs(esc2:time_left() - (esc2.countdown - elapsed)) < 1e-6, "même temps restant")
  end },
  { name = "évasion : le chat sous un éboulement est signalé (écrasé)", fn = function()
    local t = temple_with_collapses(1)
    local map = GridMap.from_temple(t, TS)
    local esc = Escape.new(t, map)
    local c = t.collapse_plan.events[1].tiles[1]
    local p = { x = c[1] * TS + 8, y = c[2] * TS + 8, hw = 5, hh = 4 }
    local crushed = false
    for _ = 1, math.floor((t.collapse_plan.events[1].time_ds / 10 + 0.2) * 60) do
      esc:update(1 / 60, p)
      for _, e in ipairs(esc:take_events()) do if e.type == "collapse" and e.crushed then crushed = true end end
    end
    h.is_true(crushed, "écrasé")
  end },
  { name = "score : bornes, médailles, records", fn = function()
    local perfect = scoring.compute({ time_left = 30, countdown = 30, gold_taken = 10, gold_total = 10,
      secrets_found = 2, secrets_total = 2, relics_taken = 1, relics_total = 1, hearts = 3, max_hearts = 3 })
    eq(perfect.score, 1000, "score parfait")
    eq(perfect.medal, "gold", "or")
    local poor = scoring.compute({ time_left = 1, countdown = 60, gold_taken = 0, gold_total = 10,
      secrets_found = 0, secrets_total = 2, relics_taken = 0, relics_total = 1, hearts = 1, max_hearts = 3 })
    eq(poor.medal, "bronze", "bronze pour une évasion réussie de justesse")
    local none = scoring.compute({ time_left = 10, countdown = 20, gold_taken = 0, gold_total = 0,
      secrets_found = 0, secrets_total = 0, relics_taken = 0, relics_total = 0, hearts = 3, max_hearts = 3 })
    h.is_true(none.score >= 0 and none.score <= 1000, "score borné sans or ni secret")
    local results = {}
    local b1 = scoring.update_records(results, poor, 40, "e1")
    h.is_true(#b1 >= 3, "premiers records")
    local b2 = scoring.update_records(results, perfect, 25, "e1")
    local set = {}
    for _, b in ipairs(b2) do set[b] = true end
    h.is_true(set.score and set.time and set.medal and set.exit_time, "records battus")
    local b3 = scoring.update_records(results, poor, 50, "entrance")
    eq(#b3, 1, "seul le record de la sortie par l'entrée est nouveau")
    eq(results.escapes, 3, "nombre d'évasions")
    local back = codec.decode(codec.encode(results))
    eq(back.exits.e1.best_time, 25, "records sauvegardables")
  end },
  { name = "D08 : relique perdue si l'évasion échoue, gardée si elle réussit", fn = function()
    local t
    for seed = 1, 500 do
      local c = generator.generate(seed, 3)
      if #c.relics > 0 then t = c break end
    end
    local map = GridMap.from_temple(t, TS)
    local progress, prog = {}, { gold_total = 0, relics = {} }
    local st = TempleState.new(t, map, { progress = progress, progression = prog, temple_key = "n1" })
    local chest = t.relics[1].chest
    st:open_chest(chest)
    eq(#prog.relics, 1, "relique prise")
    local v = codec.decode(codec.encode(st:visit_snapshot()))
    eq(#v.relics, 1, "relique de la visite dans l'instantané")
    eq(st:revert_run_relics(), 1, "échec : relique rendue")
    eq(#prog.relics, 0, "retirée de la collection")
    h.is_true(not st.chests_opened[chest], "coffre refermé")
    h.is_true(not st.relics_taken[1], "relique de nouveau dans le temple")
    st:open_chest(chest)
    st:commit_run_relics()
    eq(st:revert_run_relics(), 0, "après réussite, rien à rendre")
    eq(#prog.relics, 1, "relique acquise")
  end },
  { name = "artefact : proposé à proximité, « Rejouer » si déjà rapporté", fn = function()
    local t = generator.generate(3, 2)
    local map = GridMap.from_temple(t, TS)
    local st = TempleState.new(t, map, {})
    local tr = t.treasure
    st:update(tr.tx * TS + 8, (tr.ty + 1) * TS + 8, 5, 4, 7)
    h.is_true(st.target and st.target.kind == "artifact", "artefact ciblé")
    eq(st.target.label, "Prendre", "libellé")
    st:interact(tr.tx * TS + 8, (tr.ty + 1) * TS + 8, 7)
    local got = false
    for _, e in ipairs(st:take_events()) do if e.type == "artifact" then got = true end end
    h.is_true(got, "événement artefact")
    st.carrying = true
    st:update(tr.tx * TS + 8, (tr.ty + 1) * TS + 8, 5, 4, 7)
    h.is_true(not (st.target and st.target.kind == "artifact"), "plus proposé pendant l'évasion")
    local st2 = TempleState.new(t, GridMap.from_temple(t, TS), { progress = { artifact_taken = true } })
    st2:update(tr.tx * TS + 8, (tr.ty + 1) * TS + 8, 5, 4, 7)
    eq(st2.target.label, "Rejouer l'évasion", "D07 : rejouer")
  end },
  { name = "fragment de carte : sort du coffre choisi, se ramasse avec E, permanent", fn = function()
    local t
    for seed = 1, 500 do
      local c = generator.generate(seed, 3)
      if #c.chests >= 2 then t = c break end
    end
    local map = GridMap.from_temple(t, TS)
    local progress, prog = {}, { gold_total = 0, relics = {} }
    local st = TempleState.new(t, map, { progress = progress, progression = prog, temple_key = "n1" })
    local fc = st.fragment_chest
    h.is_true(fc ~= nil, "un coffre porte le fragment")
    h.is_true(t.chests[fc].content ~= "relic", "pas le coffre de la relique")
    -- toujours le même coffre pour ce temple
    local again = TempleState.new(t, GridMap.from_temple(t, TS), {})
    eq(again.fragment_chest, fc, "coffre déterministe")
    st:open_chest(fc)
    local out = false
    for _, e in ipairs(st:take_events()) do if e.type == "fragment_out" then out = true end end
    h.is_true(out, "la carte sort du coffre")
    eq(prog.gold_total, 0, "pas d'or dans ce coffre")
    local c = t.chests[fc]
    st:update(c.tx * TS + 8, (c.ty + 1) * TS + 8, 5, 4, 7)
    h.is_true(st.target and st.target.kind == "fragment", "fragment ciblé")
    eq(st.target.label, "Ramasser", "libellé")
    st:interact(c.tx * TS + 8, (c.ty + 1) * TS + 8, 7)
    local got
    for _, e in ipairs(st:take_events()) do if e.type == "fragment" then got = e end end
    h.is_true(got and got.count == 1, "fragment 1/5")
    h.is_true(progress.fragment_taken, "sauvegardé dans le temple")
    eq(prog.fragments.jungle[1], "n1", "ajouté aux fragments du monde")
    local st2 = TempleState.new(t, GridMap.from_temple(t, TS), { progress = codec.decode(codec.encode(progress)) })
    h.is_true(not st2:fragment_waiting(), "plus de fragment à la visite suivante")
  end },
}
