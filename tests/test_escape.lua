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
  { name = "némès : 30 s de plus avant l'effondrement final, éboulements aux mêmes instants (21/12/2026)", fn = function()
    local t = temple_with_collapses(2)
    local a = Escape.new(t, GridMap.from_temple(t, TS))
    local b = Escape.new(t, GridMap.from_temple(t, TS), { bonus = 30 })
    eq(b.countdown, a.countdown + 30, "compte à rebours")
    for i, ev in ipairs(a.events) do eq(b.events[i].time, ev.time, "éboulement " .. i) end
    local ev = run(b, a.countdown + 1)
    for _, e in ipairs(ev) do h.is_true(e.type ~= "timeout", "pas encore effondré à l'ancienne échéance") end
  end },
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
    local ent = t.entrance.tx .. "," .. t.entrance.ty
    for k, tf in pairs(fall_at) do
      n = n + 1
      if k == ent then
        -- 06/12/2026 : le rocher de l'entrée tombe dès la prise de l'idole (sans annonce)
        h.is_true(tf <= 0.05, "entrée bouchée dès l'alarme")
      else
        h.is_true(warn_at[k] and tf - warn_at[k] >= cfg.warn_time - 0.02, "annonce avant l'éboulement " .. k)
      end
    end
    h.is_true(fall_at[ent] ~= nil, "l'entrée est toujours bouchée")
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
  { name = "vêtements : bottes dans le 1er labyrinthe, short dans le suivant, sort après le fragment, porté pour la suite", fn = function()
    for _, n_chests in ipairs({ 1, 3 }) do
      local t
      for seed = 1, 800 do
        local c = generator.generate(seed, 3)
        local free = 0
        for _, ch in ipairs(c.chests) do if ch.content ~= "relic" then free = free + 1 end end
        if (n_chests == 1 and free == 1) or (n_chests == 3 and free >= 2) then t = c break end
      end
      local progress, prog = {}, { gold_total = 0, relics = {} }
      local st = TempleState.new(t, GridMap.from_temple(t, TS), { progress = progress, progression = prog, temple_key = "n1" })
      local gc = st.garment_chest
      h.is_true(gc ~= nil and st.garment.id == "boots", "les bottes sont dans un coffre de n1")
      h.is_true(t.chests[gc].content ~= "relic", "pas le coffre de la relique")
      h.is_true(gc ~= st.fragment_chest, "un autre coffre que la carte")
      st:open_chest(gc)
      local outs = 0
      for _, e in ipairs(st:take_events()) do if e.type == "garment_out" then outs = outs + 1 end end
      if gc == st.fragment_chest then
        eq(outs, 0, "attend le fragment")
        h.is_true(not st:garment_waiting(), "pas encore")
        st:take_fragment()
        for _, e in ipairs(st:take_events()) do if e.type == "garment_out" then outs = outs + 1 end end
      end
      eq(outs, 1, "les bottes sortent du coffre")
      eq(prog.gold_total, 0, "pas d'or dans ce coffre")
      local c = t.chests[gc]
      st:update(c.tx * TS + 8, (c.ty + 1) * TS + 8, 5, 4, 7)
      h.is_true(st.target and st.target.kind == "garment", "bottes ciblées")
      st:interact(c.tx * TS + 8, (c.ty + 1) * TS + 8, 7)
      local got
      for _, e in ipairs(st:take_events()) do if e.type == "garment" then got = e end end
      h.is_true(got ~= nil, "bottes ramassées")
      eq(prog.garments[1], "boots", "porté pour la suite")
      local st2 = TempleState.new(t, GridMap.from_temple(t, TS), { progress = codec.decode(codec.encode(progress)), temple_key = "n1" })
      h.is_true(not st2:garment_waiting(), "plus de bottes à la visite suivante")
      -- labyrinthe suivant (quel qu'il soit) : le short ; puis plus rien quand tout est trouvé
      local nxt = TempleState.new(t, GridMap.from_temple(t, TS), { progression = prog, temple_key = "n3" })
      eq(nxt.garment.id, "short", "le short dans le labyrinthe suivant")
      for i, g in ipairs(require("data.garments")) do prog.garments[i] = g.id end
      local last = TempleState.new(t, GridMap.from_temple(t, TS), { progression = prog, temple_key = "n4" })
      h.is_true(last.garment_chest == nil, "rien quand tout est trouvé")
      local vis = TempleState.new(t, GridMap.from_temple(t, TS), {})
      h.is_true(vis.garment == nil, "rien dans le visualiseur")
    end
  end },
  { name = "vêtements par monde : ceux de la jungle restent dans la jungle ; le Souterrain a ses jambières", fn = function()
    local G = require("src.progression.garments")
    local all = { "boots", "short", "vest", "hat" }
    eq(#G.worn(all, "jungle"), 4, "portés dans la jungle")
    eq(#G.worn(all, "souterrain"), 0, "pas portés dans le Souterrain")
    eq(G.next_for({}, "jungle").id, "boots", "jungle : les bottes d'abord")
    eq(G.next_for(all, "souterrain").id, "greaves", "Souterrain : les jambières d'abord, même avec tout l'équipement de la jungle")
    eq(#G.worn({ "boots", "greaves" }, "souterrain"), 1, "Souterrain : seulement les jambières portées")
    eq(G.next_for({ "boots", "short", "vest", "hat", "greaves" }, "egypte").id, "robe", "Égypte : la robe d'abord (21/12/2026)")
    eq(G.worn({ "vest", "breastplate", "robe" }, "egypte")[1], "robe", "Égypte : seulement la robe portée")
    eq(G.next_for({ "robe" }, "egypte").id, "nemes", "Égypte : le némès ensuite")
    eq(G.next_for({ "robe", "nemes" }, "egypte"), nil, "Égypte : plus rien pour l'instant")
    eq(G.worn({ "boots", "greaves" }, "jungle")[1], "boots", "jungle : pas de jambières")
    local t = generator.generate(5, 2)
    local st = TempleState.new(t, GridMap.from_temple(t, TS), { progression = { gold_total = 0, relics = {}, garments = all },
                                                                 temple_key = "s1", world = "souterrain" })
    h.is_true(st.garment and st.garment.id == "greaves" and st.garment_chest ~= nil, "les jambières dans un coffre du 1er donjon")
    local st2 = TempleState.new(t, GridMap.from_temple(t, TS), { progression = { gold_total = 0, relics = {}, garments = { "greaves" } },
                                                                  temple_key = "s2", world = "souterrain" })
    h.is_true(st2.garment and st2.garment.id == "arms", "2e donjon : les bras d'armure")
    local st3 = TempleState.new(t, GridMap.from_temple(t, TS), { progression = { gold_total = 0, relics = {}, garments = { "greaves", "arms" } },
                                                                  temple_key = "s3", world = "souterrain" })
    h.is_true(st3.garment and st3.garment.id == "breastplate", "3e donjon : le plastron")
    local st4 = TempleState.new(t, GridMap.from_temple(t, TS), { progression = { gold_total = 0, relics = {},
      garments = { "greaves", "arms", "breastplate" } }, temple_key = "s4", world = "souterrain" })
    h.is_true(st4.garment and st4.garment.id == "helmet", "4e donjon : le casque")
    local st5 = TempleState.new(t, GridMap.from_temple(t, TS), { progression = { gold_total = 0, relics = {},
      garments = { "greaves", "arms", "breastplate", "helmet" } }, temple_key = "s5", world = "souterrain" })
    h.is_true(st5.garment and st5.garment.id == "sword", "5e donjon : l'épée lumineuse")
  end },
  { name = "un objet par coffre : relique, carte et vêtement jamais dans le même coffre (400 temples)", fn = function()
    local added = 0
    for seed = 1, 400 do
      local t = generator.generate(seed, 1 + seed % 4)
      local map = GridMap.from_temple(t, TS)
      local progress = {}
      local st = TempleState.new(t, map, { progress = progress, progression = { gold_total = 0, relics = {} },
                                           temple_key = "n1" })
      local fc, gc = st.fragment_chest, st.garment_chest
      h.is_true(fc and gc, "carte et vêtement ont un coffre (temple " .. seed .. ")")
      h.is_true(fc ~= gc, "pas le même coffre (temple " .. seed .. ")")
      h.is_true(t.chests[fc].content ~= "relic" and t.chests[gc].content ~= "relic", "pas la relique")
      local c = t.chests[gc]
      h.is_true(map:get(c.tx, c.ty) == GridMap.FLOOR, "coffre posé sur le sol")
      added = added + #progress.extra_chests
      -- visite suivante (temple régénéré) : le coffre ajouté revient au même endroit, sans doublon
      local t2 = generator.generate(seed, 1 + seed % 4)
      local st2 = TempleState.new(t2, GridMap.from_temple(t2, TS), { progress = codec.decode(codec.encode(progress)),
        progression = { gold_total = 0, relics = {} }, temple_key = "n1" })
      eq(#t2.chests, #t.chests, "même nombre de coffres")
      eq(st2.garment_chest, gc, "même coffre pour le vêtement")
      local st3 = TempleState.new(t2, GridMap.from_temple(t2, TS), { progress = codec.decode(codec.encode(progress)),
        progression = { gold_total = 0, relics = {} }, temple_key = "n1" })
      eq(#t2.chests, #t.chests, "pas de doublon si le temple est réutilisé")
      h.is_true(st3.garment_chest == gc, "toujours le même")
    end
    h.is_true(added > 0, "des coffres ont dû être ajoutés")
  end },
  { name = "labyrinthe bonus : sans danger ni clé, pièces seulement, une sortie, 2 min, sauvegardé", fn = function()
    local temple_codec = require("src.save.temple_codec")
    local backend = require("src.save.backend_memory").new():as_backend()
    for seed = 1, 150 do
      local t = generator.generate(seed, 3, { bonus = true })
      h.is_true(t ~= nil, "généré (" .. seed .. ")")
      h.is_true(t.bonus, "marqué bonus")
      eq(#t.traps + #t.creatures + #t.locks + #t.doors + #t.chests + #t.relics + #t.secrets + #t.plates, 0,
        "aucun danger, clé, porte, coffre ni secret")
      eq(#t.exits, 1, "une seule sortie")
      eq(t.collapse_plan.countdown, 120, "deux minutes")
      h.is_true(#t.gold >= 50, "beaucoup de pièces")
      local st = TempleState.new(t, GridMap.from_temple(t, TS), { temple_key = "h1" })
      h.is_true(st.fragment_chest == nil and st.garment_chest == nil, "ni carte ni vêtement")
      eq(#t.chests, 0, "aucun coffre ajouté")
      local back = temple_codec.decode(temple_codec.encode(t, backend), backend)
      h.is_true(back.bonus, "le drapeau bonus survit à la sauvegarde")
    end
  end },
  { name = "salles au trésor : la dalle ouvre le mur, les pièces disparaissent après le délai", fn = function()
    local icfg = require("data.interactions")
    local t = generator.generate(11, 3)
    h.is_true(#t.vaults >= 2, "au moins 2 salles au trésor")
    local map = GridMap.from_temple(t, TS)
    local progress, prog = {}, { gold_total = 0, relics = {} }
    local st = TempleState.new(t, map, { progress = progress, progression = prog, temple_key = "n1" })
    local v = t.vaults[1]
    h.is_true(map:is_solid(v.wall[1], v.wall[2]), "salle murée au départ")
    local plate
    for _, pl in ipairs(t.plates) do if pl.kind == "vault" and pl.vault == 1 then plate = pl end end
    h.is_true(plate ~= nil, "dalle de la salle")
    h.is_true(st.secret_at[v.wall[2] * map.w + v.wall[1] + 1] == nil, "la fouille ne l'ouvre pas")
    st:update(plate.tx * TS + 8, plate.ty * TS + 8, 5, 4, 3)
    local opened = false
    for _, e in ipairs(st:take_events()) do if e.type == "vault_open" then opened = true end end
    h.is_true(opened, "salle ouverte")
    h.is_true(not map:is_solid(v.wall[1], v.wall[2]), "passage libre")
    -- on ramasse une pièce de la salle, puis on attend la fin du délai
    local coins = {}
    for i, g in ipairs(t.gold) do if g.vault == 1 then coins[#coins + 1] = i end end
    st:take_gold(coins[1])
    st:tick(icfg.vault_time + 0.1)
    local vanish
    for _, e in ipairs(st:take_events()) do if e.type == "vault_vanish" then vanish = e end end
    eq(vanish.lost, #coins - 1, "les autres pièces s'évaporent")
    local g2 = t.gold[coins[2]]
    st:update(g2.tx * TS + 8, g2.ty * TS + 8, 5, 4, 3)
    h.is_true(not st.gold_taken[coins[2]], "une pièce évaporée ne se ramasse plus")
    local taken, total, lost = st:gold_status()
    eq(lost, #coins - 1, "or perdu compté")
    h.is_true(taken < total, "le total inclut les pièces des salles")
    -- persistance : salle ouverte et pièces perdues ; reprise avec minuteur
    local p2 = codec.decode(codec.encode(progress))
    local map2 = GridMap.from_temple(t, TS)
    local st2 = TempleState.new(t, map2, { progress = p2 })
    h.is_true(not map2:is_solid(v.wall[1], v.wall[2]), "passage resté ouvert")
    h.is_true(st2.gold_lost[coins[2]], "pièce toujours perdue")
    local st3 = TempleState.new(t, GridMap.from_temple(t, TS), {})
    local plate2
    for _, pl in ipairs(t.plates) do if pl.kind == "vault" and pl.vault == 2 then plate2 = pl end end
    st3:update(plate2.tx * TS + 8, plate2.ty * TS + 8, 5, 4, 3)
    st3:tick(3)
    local snap = codec.decode(codec.encode(st3:visit_snapshot()))
    local st4 = TempleState.new(t, GridMap.from_temple(t, TS), { progress = st3.progress, visit = snap })
    h.is_true(math.abs(st4:vault_time_left() - (icfg.vault_time - 3)) < 1e-6, "minuteur repris")
    local st5 = TempleState.new(t, GridMap.from_temple(t, TS), { progress = codec.decode(codec.encode(st3.progress)) })
    h.is_true(st5:vault_time_left() == nil, "nouvelle visite : minuteur perdu…")
    local any_lost = false
    for i, g in ipairs(t.gold) do if g.vault == 2 and st5.gold_lost[i] then any_lost = true end end
    h.is_true(any_lost, "… et les pièces non ramassées ont disparu")
  end },
  { name = "trésor complet : toutes les pièces du temple", fn = function()
    local t = generator.generate(5, 1)
    local st = TempleState.new(t, GridMap.from_temple(t, TS), {})
    local done = 0
    for i in ipairs(t.gold) do
      st:take_gold(i)
      for _, e in ipairs(st:take_events()) do if e.type == "all_gold" then done = done + 1 end end
    end
    eq(done, 1, "message « trésor complet » une seule fois")
  end },
}
