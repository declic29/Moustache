local h = require("tests.helpers")
local generator = require("src.gen.generator")
local GridMap = require("src.game.grid_map")
local TempleState = require("src.game.temple_state")
local codec = require("src.save.codec")

local TS = 16

function h.eq(a, b, msg)
  if a ~= b then error(string.format("%s : attendu %s, obtenu %s", msg or "égalité", tostring(b), tostring(a)), 2) end
end

-- Premier temple (seed croissante) qui contient les éléments demandés
-- Leviers : plus générés depuis le 06/12/2026 (seules portes : idole et sorties), mais toujours gérés
-- pour les temples déjà sauvegardés ; les tests les obtiennent avec des paramètres modifiés.
local LEVER_CFG = {}
for k, v in pairs(require("data.temple_gen")) do LEVER_CFG[k] = v end -- copie : ordre sans effet
LEVER_CFG.lock_kinds = { "lever" }

local function find_temple(pred, difficulty, cfg)
  for seed = 1, 3000 do
    local t = generator.generate(seed, difficulty or 2, cfg and { cfg = cfg } or nil)
    if t and pred(t) then return t, seed end
  end
  error("aucun temple ne convient")
end

local function has_lock(t, kind)
  for _, l in ipairs(t.locks) do if l.kind == kind then return l end end
end

local function center(tx, ty) return tx * TS + TS / 2, ty * TS + TS / 2 end

local function new_state(t, progress, visit, progression)
  local map = GridMap.from_temple(t, TS)
  return TempleState.new(t, map, { progress = progress or {}, visit = visit,
    progression = progression or { gold_total = 0, relics = {} }, temple_key = "n1" }), map
end

local function count(events, kind)
  local n = 0
  for _, e in ipairs(events) do if e.type == kind then n = n + 1 end end
  return n
end

-- Atteignabilité : parcours en largeur sur les cases non solides depuis (sx, sy)
local function reachable(map, sx, sy)
  local seen, queue, head = { [sy * map.w + sx + 1] = true }, { { sx, sy } }, 1
  while head <= #queue do
    local c = queue[head]; head = head + 1
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local x, y = c[1] + d[1], c[2] + d[2]
      local i = y * map.w + x + 1
      if not seen[i] and not map:is_solid(x, y) then
        seen[i] = true
        queue[#queue + 1] = { x, y }
      end
    end
  end
  return seen
end

return {
  { name = "or ramassé au contact, une seule fois, ajouté à la progression", fn = function()
    local t = find_temple(function(tt) return #tt.gold > 0 end)
    local prog = { gold_total = 3, relics = {} }
    local st = new_state(t, nil, nil, prog)
    local g = t.gold[1]
    local x, y = center(g.tx, g.ty)
    st:update(x, y, 5, 4, 3)
    st:update(x, y, 5, 4, 3)
    h.eq(prog.gold_total, 3 + (g.value or 1), "or ajouté une fois")
    h.eq(count(st:take_events(), "gold"), 1, "un seul événement")
    h.eq(st.progress.gold_taken[1], 1, "indice sauvegardé")
  end },
  { name = "clé ancienne : coffre, la clé sort, « Ramasser », puis porte ouverte au contact", fn = function()
    local t = find_temple(function(tt) return has_lock(tt, "key") end)
    local st, map = new_state(t)
    local lock = has_lock(t, "key")
    local door
    for i, d in ipairs(t.doors) do if d.lock == lock.id then door = i end end
    local d = t.doors[door]
    -- Au contact de la porte sans la clé : rien
    local x, y = center(d.tx, d.ty)
    st:update(x - TS + 2, y, 5, 4, 1)
    h.eq(map:get(d.tx, d.ty), GridMap.DOOR, "porte fermée sans clé")
    -- … sauf l'événement « door_bump » (son « bloqué »), une fois par contact (19/12/2026)
    local bumps = 0
    for _, off in ipairs({ { -TS + 2, 0 }, { TS - 2, 0 }, { 0, -TS + 2 }, { 0, TS - 2 } }) do
      st:update(x + off[1], y + off[2], 5, 4, 1)
      st:update(x + off[1], y + off[2], 5, 4, 1)
      bumps = bumps + count(st:take_events(), "door_bump")
      st:update(x + off[1] * 4, y + off[2] * 4, 5, 4, 1) -- on s'éloigne
      st:take_events()
    end
    h.eq(bumps, 4, "un « door_bump » par contact, pas à chaque image")
    -- Marcher sur le coffre ne suffit plus : il faut l'ouvrir, puis ramasser la clé qui en sort
    local px, py = lock.tx * TS + 8, (lock.ty + 1) * TS + 8
    st:update(lock.tx * TS + 8, lock.ty * TS + 8, 5, 4, 3)
    h.eq(st:key_count(), 0, "pas de clé au simple contact")
    st:update(px, py, 5, 4, 7)
    h.eq(st.target and st.target.kind, "key_chest", "coffre de la clé ciblé")
    h.eq(st.target.label, "Ouvrir", "libellé « Ouvrir »")
    st:interact(px, py, 7)
    h.eq(count(st:take_events(), "key_chest_open"), 1, "coffre ouvert, la clé sort")
    st:update(px, py, 5, 4, 7)
    h.eq(st.target and st.target.kind, "key", "clé ciblée")
    h.eq(st.target.label, "Ramasser", "libellé « Ramasser »")
    st:interact(px, py, 7)
    h.eq(st:key_count(), 1, "clé tenue")
    h.eq(count(st:take_events(), "key"), 1, "événement clé (saut de joie)")
    local snap = codec.decode(codec.encode(st:visit_snapshot()))
    h.eq(#snap.key_chests, 1, "coffre de clé dans l'instantané")
    -- On se colle à la porte (à 2 px de sa case) : elle s'ouvre
    local touched = false
    for _, off in ipairs({ { -TS + 2, 0 }, { TS - 2, 0 }, { 0, -TS + 2 }, { 0, TS - 2 } }) do
      st:update(x + off[1], y + off[2], 5, 4, 1)
      if map:get(d.tx, d.ty) == GridMap.DOOR_OPEN then touched = true; break end
    end
    h.is_true(touched, "porte ouverte au contact avec la clé")
    h.is_true(not map:is_solid(d.tx, d.ty), "porte ouverte franchissable")
  end },
  { name = "levier : cible proposée, tirage, toutes les portes du verrou s'ouvrent", fn = function()
    local t = find_temple(function(tt) return has_lock(tt, "lever") end, 3, LEVER_CFG)
    local st, map = new_state(t)
    local lock = has_lock(t, "lever")
    local x, y = center(lock.tx, lock.ty)
    st:update(x, y + 6, 5, 4, 7)
    h.is_true(st.target and st.target.kind == "lever", "le levier est la cible")
    h.eq(st.target.label, "Tirer", "libellé du bouton")
    st:interact(x, y + 6, 7)
    local ev = st:take_events()
    h.eq(count(ev, "lever"), 1, "levier tiré")
    for _, d in ipairs(t.doors) do
      if d.lock == lock.id then h.eq(map:get(d.tx, d.ty), GridMap.DOOR_OPEN, "porte du verrou ouverte") end
    end
    st:update(x, y + 6, 5, 4, 7)
    h.is_true(not (st.target and st.target.kind == "lever" and st.target.index == st.lock_by_id[lock.id]),
      "un levier tiré n'est plus proposé")
  end },
  { name = "coffre ouvert et relique : permanents ; clés, leviers, portes : par visite (D15)", fn = function()
    local t = find_temple(function(tt)
      local relic = false
      for _, c in ipairs(tt.chests) do if c.content == "relic" then relic = true end end
      return relic and has_lock(tt, "lever")
    end, 3, LEVER_CFG)
    local progress, prog = {}, { gold_total = 0, relics = {} }
    local st, map = new_state(t, progress, nil, prog)
    for i, c in ipairs(t.chests) do st:open_chest(i) end
    local lever = has_lock(t, "lever")
    st:pull_lever(st.lock_by_id[lever.id])
    h.eq(#prog.relics, 1, "relique ajoutée à la collection")
    h.eq(#progress.chests_opened, #t.chests, "coffres marqués ouverts")
    local snapshot = st:visit_snapshot()
    -- Sauvegarde / relecture par le codec sûr
    local p2 = codec.decode(codec.encode(progress))
    local v2 = codec.decode(codec.encode(snapshot))
    -- Reprise (même visite) : la porte reste ouverte
    local st2, map2 = new_state(t, p2, v2, prog)
    for _, d in ipairs(t.doors) do
      if d.lock == lever.id then h.eq(map2:get(d.tx, d.ty), GridMap.DOOR_OPEN, "porte ouverte après reprise") end
    end
    h.is_true(st2.chests_opened[1], "coffre toujours ouvert")
    -- Nouvelle visite : coffres ouverts, mais portes refermées et leviers remis
    local st3, map3 = new_state(t, codec.decode(codec.encode(progress)), nil, prog)
    h.is_true(st3.chests_opened[1], "coffre ouvert entre deux visites")
    for _, d in ipairs(t.doors) do
      if d.lock == lever.id then h.eq(map3:get(d.tx, d.ty), GridMap.DOOR, "porte refermée à la visite suivante") end
    end
    st3:open_chest(1)
    h.eq(#prog.relics, 1, "une relique ne se prend qu'une fois")
  end },
  { name = "fouille : révèle le mur secret voisin, permanent", fn = function()
    local t = find_temple(function(tt) return #tt.secrets > 0 end)
    local progress = {}
    local st, map = new_state(t, progress)
    local s = t.secrets[1]
    local host = t.rooms[s.host]
    -- case de la salle hôte collée au mur secret
    local hx, hy = s.wall[1], s.wall[2]
    if hy == host.y - 1 then hy = hy + 1 elseif hy == host.y + host.h then hy = hy - 1
    elseif hx == host.x - 1 then hx = hx + 1 else hx = hx - 1 end
    local x, y = center(hx, hy)
    st:interact(x, y, 3)
    local ev = st:take_events()
    h.eq(count(ev, "secret"), 1, "secret révélé")
    h.eq(map:get(s.wall[1], s.wall[2]), GridMap.FLOOR, "passage ouvert")
    local _, map2 = new_state(t, codec.decode(codec.encode(progress)))
    h.eq(map2:get(s.wall[1], s.wall[2]), GridMap.FLOOR, "passage toujours ouvert à la visite suivante")
    -- Fouiller ailleurs : rien
    local st3 = new_state(t, {})
    local e = t.rooms[t.entrance.room]
    st3:interact(center(e.x + 1, e.y + 1))
    h.eq(count(st3:take_events(), "nothing"), 1, "rien de caché")
  end },
  { name = "sortie découverte quand elle est vue (ligne de vue, D05)", fn = function()
    local t = find_temple(function(tt) return #tt.exits > 0 end)
    local st = new_state(t)
    local ex = t.exits[1]
    -- Juste à côté de la sortie : vue
    local tiles = ex.tiles
    local near = tiles[math.max(1, #tiles - 2)]
    st:update(near[1] * TS + 8, near[2] * TS + 8, 5, 4, 3)
    local found = false
    for _, e in ipairs(st:take_events()) do if e.type == "exit" and e.exit == 1 then found = true end end
    h.is_true(found, "sortie vue de près")
    h.is_true(st.exits_discovered[1], "sortie marquée")
    -- Ligne de vue bloquée par un mur
    local map = GridMap.from_ascii({ "#####", "#.#.#", "#####" }, TS)
    local st2 = TempleState.new({ gold = {}, chests = {}, locks = {}, doors = {}, secrets = {}, exits = {}, relics = {} }, map)
    h.is_true(not st2:line_of_sight(1, 1, 3, 1), "mur entre les deux")
    h.is_true(st2:line_of_sight(1, 1, 1, 1), "même case")
  end },
  { name = "dalle de verrou : marcher dessus baisse la herse de pics", fn = function()
    local t = find_temple(function(tt) return has_lock(tt, "plate") end)
    local st, map = new_state(t)
    local lock = has_lock(t, "plate")
    local gate
    for i, d in ipairs(t.doors) do if d.lock == lock.id then gate = d end end
    h.eq(gate.kind, "spikes", "herse de pics")
    h.eq(map:get(gate.tx, gate.ty), GridMap.SPIKES, "pics levés au départ")
    h.is_true(map:is_solid(gate.tx, gate.ty), "pics infranchissables")
    st:update(lock.tx * TS + 8, lock.ty * TS + 8, 5, 4, 3)
    h.eq(count(st:take_events(), "plate"), 1, "dalle enfoncée")
    h.eq(map:get(gate.tx, gate.ty), GridMap.SPIKES_DOWN, "pics baissés")
    h.is_true(not map:is_solid(gate.tx, gate.ty), "passage libre")
    h.is_true(st.levers[lock.id], "dalle marquée enfoncée")
  end },
  { name = "piège qui se referme : pics levés après le passage, jamais sur le joueur", fn = function()
    local t = find_temple(function(tt)
      for _, pl in ipairs(tt.plates) do if pl.kind == "trap" then return true end end
    end, 3)
    local plate, pi
    for i, pl in ipairs(t.plates) do if pl.kind == "trap" then plate, pi = pl, i end end
    local st, map = new_state(t)
    local sx, sy = plate.spikes[1][1], plate.spikes[1][2]
    h.eq(map:get(sx, sy), GridMap.FLOOR, "couloir ouvert au départ")
    -- Joueur sur la dalle mais débordant sur la case des pics : rien ne se lève
    local px, py = plate.tx * TS + 8 + (sx - plate.tx) * 7, plate.ty * TS + 8 + (sy - plate.ty) * 7
    st:update(px, py, 5, 4, 3)
    h.eq(map:get(sx, sy), GridMap.FLOOR, "pas de pics sur le joueur")
    -- Joueur bien sur la dalle : les pics se lèvent
    st:update(plate.tx * TS + 8, plate.ty * TS + 8, 5, 4, 3)
    h.eq(count(st:take_events(), "trap_closed"), 1, "piège déclenché")
    h.eq(map:get(sx, sy), GridMap.SPIKES, "pics levés")
    st:update(plate.tx * TS + 8, plate.ty * TS + 8, 5, 4, 3)
    h.eq(count(st:take_events(), "trap_closed"), 0, "une seule fois par visite")
    -- Reprise : toujours levés ; nouvelle visite : couloir rouvert
    local v = codec.decode(codec.encode(st:visit_snapshot()))
    local _, map2 = new_state(t, {}, v)
    h.eq(map2:get(sx, sy), GridMap.SPIKES, "pics levés après reprise")
    local _, map3 = new_state(t, {})
    h.eq(map3:get(sx, sy), GridMap.FLOOR, "couloir rouvert à la visite suivante")
    h.is_true(pi ~= nil, "dalle trouvée")
  end },
  { name = "dalle secrète : ouvre le mur fissuré de la salle secrète", fn = function()
    local t = find_temple(function(tt)
      for _, pl in ipairs(tt.plates) do if pl.kind == "secret" then return true end end
    end)
    local plate
    for _, pl in ipairs(t.plates) do if pl.kind == "secret" then plate = pl end end
    local progress = {}
    local st, map = new_state(t, progress)
    local s = t.secrets[plate.secret]
    h.eq(map:get(s.wall[1], s.wall[2]), GridMap.SECRET, "mur fermé")
    st:update(plate.tx * TS + 8, plate.ty * TS + 8, 5, 4, 3)
    local ev = st:take_events()
    h.eq(count(ev, "secret"), 1, "passage secret découvert")
    h.eq(map:get(s.wall[1], s.wall[2]), GridMap.FLOOR, "mur ouvert")
    h.eq(progress.secrets_found[1], plate.secret, "secret sauvegardé")
  end },
  { name = "300 temples : artefact et une sortie atteignables avec les seules mécaniques du jeu", fn = function()
    for seed = 1, 60 do
      for difficulty = 1, 5 do
        local t = generator.generate(seed * 7919, difficulty)
        local st, map = new_state(t)
        local start = map:find_marker("P")
        -- Cas le plus défavorable : tous les pièges qui se referment sont déclenchés
        for _, pl in ipairs(t.plates) do
          if pl.kind == "trap" then
            for _, c in ipairs(pl.spikes) do map:set(c[1], c[2], GridMap.SPIKES) end
          end
        end
        -- Boucle : on ramasse/tire tout ce qui est atteignable, jusqu'à stabilité
        for _ = 1, #t.locks + 1 do
          local seen = reachable(map, start.tx, start.ty)
          for i, l in ipairs(t.locks) do
            if seen[l.ty * map.w + l.tx + 1] then
              if l.kind == "key" then st:take_key(i) else st:pull_lever(i) end
            end
          end
          for i, d in ipairs(t.doors) do
            local lock = st:lock_of_door(i)
            if lock.kind == "key" and st.keys[lock.id] then
              for _, n in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                if seen[(d.ty + n[2]) * map.w + d.tx + n[1] + 1] then st:open_door(i) end
              end
            end
          end
        end
        local seen = reachable(map, start.tx, start.ty)
        local tr = t.treasure
        h.is_true(seen[tr.ty * map.w + tr.tx + 1], "artefact atteignable, seed " .. seed * 7919 .. " diff " .. difficulty)
        local exit_ok = false
        for _, ex in ipairs(t.exits) do
          if seen[ex.ty * map.w + ex.tx + 1] then exit_ok = true end
        end
        h.is_true(exit_ok, "une sortie atteignable, seed " .. seed * 7919)
      end
    end
  end },
  { name = "porte de sortie : fermée sans la clé des sorties, s'ouvre avec elle", fn = function()
    local t = find_temple(function(t) return #t.exits > 0 end, 2)
    local st, map = new_state(t)
    local li, lock
    for i, l in ipairs(t.locks) do if l.exit then li, lock = i, l end end
    h.is_true(lock ~= nil, "clé des sorties")
    local di
    for i, d in ipairs(t.doors) do if d.exit == 1 then di = i end end
    local d = t.doors[di]
    h.is_true(map:is_solid(d.tx, d.ty), "porte fermée")
    h.eq(st:has_exit_key(), false, "pas encore de clé")
    local x, y = center(d.tx, d.ty)
    st:update(x, y + TS, 5, 4, 7)
    h.is_true(map:is_solid(d.tx, d.ty), "toujours fermée sans clé")
    st:open_key_chest(li)
    st:take_key(li)
    h.eq(st:has_exit_key(), true, "clé des sorties tenue")
    h.eq(st:key_count(), 0, "la clé des sorties n'est pas comptée avec les clés anciennes")
    -- au contact de la porte, depuis une case voisine libre
    for _, o in ipairs({ { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }) do
      if not map:is_solid(d.tx + o[1], d.ty + o[2]) then
        local px, py = center(d.tx + o[1], d.ty + o[2])
        st:update(px - o[1] * 5, py - o[2] * 5, 5, 4, 3)
        break
      end
    end
    h.is_true(not map:is_solid(d.tx, d.ty), "porte de sortie ouverte")
  end },
}
