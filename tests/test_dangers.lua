local h = require("tests.helpers")
local Health = require("src.game.health")
local Items = require("src.game.items")
local Dangers = require("src.game.dangers")
local GridMap = require("src.game.grid_map")
local Memory = require("src.save.backend_memory")
local Profile = require("src.progression.profile")
local cfg = require("data.dangers")

local function eq(a, b, msg)
  if a ~= b then error(string.format("%s : attendu %s, obtenu %s", msg or "égalité", tostring(b), tostring(a)), 2) end
end

local TS = 16

-- Petite salle de test : 9×7 cases, murs autour
local function room_map()
  return GridMap.from_ascii({
    "#########",
    "#.......#",
    "#.......#",
    "#.......#",
    "#.......#",
    "#.......#",
    "#########",
  }, TS)
end

local function temple_with(traps, creatures)
  return { seed = 1, rooms = { { x = 1, y = 1, w = 7, h = 5, role = "normal" } },
           traps = traps or {}, creatures = creatures or {} }
end

local function player_at(tx, ty)
  return { x = tx * TS + 8, y = ty * TS + 8, hw = 5, hh = 4 }
end

local function run(d, p, health, seconds, step)
  step = step or 1 / 60
  for _ = 1, math.floor(seconds / step) do d:update(step, p, health); health:update(step) end
end

return {
  { name = "santé : coup, invulnérabilité, mort", fn = function()
    local hl = Health.new()
    eq(hl.hearts, cfg.health.hearts, "cœurs au départ")
    h.is_true(hl:hit(1), "premier coup")
    h.is_true(not hl:hit(1), "invulnérable juste après")
    hl:update(cfg.health.invulnerable + 0.01)
    h.is_true(hl:hit(1), "à nouveau vulnérable")
    hl:update(2); hl:hit(1)
    h.is_true(hl:dead(), "mort à 0 cœur")
  end },
  { name = "poison : perte de cœurs dans le temps, soigné par l'antidote", fn = function()
    local hl = Health.new()
    hl:hit(0, true)
    h.is_true(hl:poisoned(), "empoisonné")
    for _ = 1, math.ceil(cfg.poison.tick * 60) + 1 do hl:update(1 / 60) end
    eq(hl.hearts, cfg.health.hearts - 1, "un cœur perdu au premier palier")
    local items = Items.new()
    eq(items:use(3, hl), "used", "antidote pris")
    h.is_true(not hl:poisoned(), "poison soigné")
    eq(items.charges.antidote, cfg.items.antidote.charges - 1, "une dose en moins")
    eq(items:use(3, hl), "useless", "antidote inutile sans poison : pas de dose perdue")
    eq(items.charges.antidote, cfg.items.antidote.charges - 1, "dose conservée")
    -- Sans antidote, le poison s'arrête après sa durée
    local h2 = Health.new()
    h2:hit(0, true)
    for _ = 1, 60 * 30 do h2:update(1 / 60) end
    eq(h2.hearts, cfg.health.hearts - math.floor(cfg.poison.duration / cfg.poison.tick), "pertes limitées à la durée")
  end },
  { name = "sablier et torche : charges, durée, facteur de temps", fn = function()
    local it = Items.new()
    eq(it:time_scale(), 1, "temps normal")
    eq(it:use(1), "used", "sablier")
    eq(it:time_scale(), cfg.items.hourglass.time_scale, "temps ralenti")
    eq(it:use(1), "active", "pas deux sabliers en même temps")
    it:update(cfg.items.hourglass.duration + 0.1)
    eq(it:time_scale(), 1, "fin du ralenti")
    eq(it:use(2), "used", "torche")
    h.is_true(it:torch_active(), "torche allumée")
    it:use(1); it:update(10)
    eq(it:use(1), "empty", "plus de sablier")
    local copy = Items.new(it:snapshot())
    eq(copy.charges.hourglass, 0, "charges reprises")
    h.is_true(copy:torch_active(), "torche reprise allumée")
  end },
  { name = "pics : annoncés avant de blesser, puis blessent sur la case", fn = function()
    local map = room_map()
    local d = Dangers.new(temple_with({ { tx = 4, ty = 3, kind = "spikes" } }), map)
    local tr = d.traps[1]
    local hl = Health.new()
    local p = player_at(4, 3)
    local seen = {}
    local first_on_before_warn = false
    for _ = 1, 60 * 8 do
      d:update(1 / 60, p, hl)
      if tr.state == "on" and not seen.warn then first_on_before_warn = true end
      seen[tr.state] = true
      hl.invulnerable = 0
    end
    h.is_true(seen.warn and seen.on and seen.off, "trois états")
    h.is_true(not first_on_before_warn, "toujours annoncé avant d'être dangereux")
    h.is_true(hl.hearts < cfg.health.hearts, "blessure sur la case")
    -- À côté : jamais blessé
    local d2 = Dangers.new(temple_with({ { tx = 4, ty = 3, kind = "spikes" } }), map)
    local h2 = Health.new()
    run(d2, player_at(6, 3), h2, 8)
    eq(h2.hearts, cfg.health.hearts, "pas de dégâts à côté")
  end },
  { name = "fléchettes retirées : jamais générées, ignorées dans les anciens temples", fn = function()
    local generator = require("src.gen.generator")
    for seed = 1, 40 do
      local t = generator.generate(seed * 31, 5)
      for _, tr in ipairs(t.traps) do h.is_true(tr.kind ~= "darts", "pas de fléchettes") end
    end
    local d = Dangers.new(temple_with({ { tx = 2, ty = 3, kind = "darts" } }), room_map())
    eq(#d.traps, 0, "fléchettes d'un ancien temple ignorées")
  end },
  { name = "piège à loup : se referme sur le chat, le retient, puis se rouvre", fn = function()
    local map = room_map()
    local d = Dangers.new(temple_with({ { tx = 4, ty = 3, kind = "bear_trap" } }), map)
    local tr = d.traps[1]
    local hl = Health.new()
    d:update(1 / 60, player_at(2, 3), hl)
    eq(tr.state, "open", "ouvert au départ")
    eq(hl.hearts, cfg.health.hearts, "pas de dégâts à côté")
    d:update(1 / 60, player_at(4, 3), hl)
    eq(tr.state, "snap", "se referme")
    eq(hl.hearts, cfg.health.hearts - 1, "une patte en moins")
    local caught
    for _, e in ipairs(d:take_events()) do if e.type == "caught" then caught = e end end
    h.is_true(caught and caught.duration > 0, "chat retenu")
    local spec = cfg.traps.bear_trap
    local states = {}
    for _ = 1, math.ceil((spec.snap + spec.closed + spec.reopen + 0.2) * 60) do
      d:update(1 / 60, player_at(2, 3), hl)
      states[tr.state] = true
    end
    h.is_true(states.closed and states.reopen, "fermé puis réouverture")
    eq(tr.state, "open", "de nouveau ouvert")
  end },
  { name = "sol fragile : se fissure, s'effondre, le chat remonte, puis se referme", fn = function()
    local map = room_map()
    local d = Dangers.new(temple_with({ { tx = 4, ty = 3, kind = "fragile_floor" } }), map)
    local hl = Health.new()
    local p = player_at(3, 3)
    d:update(1 / 60, p, hl) -- dernière case sûre
    p.x = 4 * TS + 8
    local fell
    for _ = 1, 60 * 2 do
      d:update(1 / 60, p, hl)
      for _, e in ipairs(d:take_events()) do if e.type == "fell" then fell = e end end
      if fell then break end
    end
    h.is_true(fell ~= nil, "chute")
    eq(map:get(4, 3), GridMap.PIT, "trou ouvert")
    h.is_true(map:is_solid(4, 3), "trou infranchissable")
    eq(fell.x, 3 * TS + 8, "remonte sur la dernière case sûre")
    eq(hl.hearts, cfg.health.hearts - 1, "un cœur perdu")
    p.x = fell.x
    run(d, p, hl, cfg.traps.fragile_floor.open + 0.5)
    eq(map:get(4, 3), GridMap.FLOOR, "le sol se referme")
  end },
  { name = "créatures : restent dans leur salle ; le serpent s'éveille, annonce et charge", fn = function()
    local map = room_map()
    local d = Dangers.new(temple_with({}, {
      { tx = 2, ty = 2, kind = "spider" }, { tx = 6, ty = 4, kind = "scorpion" }, { tx = 2, ty = 5, kind = "snake" },
    }), map)
    local hl = Health.new()
    local p = player_at(7, 1) -- loin du serpent
    for _ = 1, 60 * 10 do
      d:update(1 / 60, p, hl)
      for _, cr in ipairs(d.creatures) do
        h.is_true(cr.x >= TS and cr.x <= 8 * TS and cr.y >= TS and cr.y <= 6 * TS, cr.kind .. " dans la salle")
      end
      hl.invulnerable = 0
    end
    local snake = d.creatures[3]
    eq(snake.state, "sleep", "le serpent dort loin du chat")
    local states = {}
    p = player_at(4, 5)
    for _ = 1, 60 * 3 do d:update(1 / 60, p, hl); states[snake.state] = true end
    h.is_true(states.alert and states.charge, "éveil, annonce puis charge")
  end },
  { name = "serpent : avec le short d'aventurier, plus de poison", fn = function()
    local function bites(proof)
      local map = room_map()
      local d = Dangers.new(temple_with({}, { { tx = 2, ty = 5, kind = "snake" } }), map)
      d.snake_proof = proof
      local hl = Health.new()
      local p = player_at(3, 5)
      local blocked = false
      for _ = 1, 60 * 4 do
        d:update(1 / 60, p, hl)
        for _, e in ipairs(d:take_events()) do if e.type == "snake_blocked" then blocked = true end end
      end
      return hl, blocked
    end
    local hl = bites(false)
    h.is_true(hl:poisoned(), "sans short : empoisonné")
    local hl2, blocked = bites(true)
    h.is_true(not hl2:poisoned(), "avec le short : pas de poison")
    eq(hl2.hearts, cfg.health.hearts, "aucun cœur perdu")
    h.is_true(blocked, "le serpent a tenté de mordre")
  end },
  { name = "scorpion : la piqûre empoisonne ; avec le chapeau, 1 cœur mais pas de poison", fn = function()
    local function sting(proof)
      local d = Dangers.new(temple_with({}, { { tx = 3, ty = 5, kind = "scorpion" } }), room_map())
      d.scorpion_poison_proof = proof
      local hl = Health.new()
      local blocked = false
      local cr = d.creatures[1]
      for _ = 1, 30 do
        d:update(1 / 60, player_at(math.floor(cr.x / TS), math.floor(cr.y / TS)), hl)
        for _, e in ipairs(d:take_events()) do if e.type == "scorpion_venom_blocked" then blocked = true end end
        if hl.hearts < cfg.health.hearts then break end
      end
      return hl, blocked
    end
    local hl = sting(false)
    eq(hl.hearts, cfg.health.hearts - 1, "sans chapeau : 1 cœur perdu")
    h.is_true(hl:poisoned(), "sans chapeau : empoisonné")
    local hl2, blocked = sting(true)
    eq(hl2.hearts, cfg.health.hearts - 1, "avec le chapeau : 1 cœur perdu quand même")
    h.is_true(not hl2:poisoned(), "avec le chapeau : pas de poison")
    h.is_true(blocked, "le chat le dit")
  end },
  { name = "bras d'armure : les coups des squelettes ne blessent plus (le squelette reste étourdi)", fn = function()
    local d = Dangers.new(temple_with({}, { { tx = 4, ty = 3, kind = "skeleton" } }), room_map())
    d.skeleton_proof = true
    local hl = Health.new()
    local blocked = false
    for _ = 1, 60 * 5 do
      d:update(1 / 60, player_at(4, 3), hl); hl:update(1 / 60)
      for _, e in ipairs(d:take_events()) do if e.type == "skeleton_blocked" then blocked = true end end
    end
    eq(hl.hearts, cfg.health.hearts, "aucun cœur perdu")
    h.is_true(blocked, "le chat le dit")
  end },
  { name = "jambières d'armure : ni les pics ni les pièges à loup ne blessent le chat", fn = function()
    for _, kind in ipairs({ "spikes", "bear_trap" }) do
      local d = Dangers.new(temple_with({ { tx = 4, ty = 3, kind = kind } }), room_map())
      d.spike_proof = true
      local hl = Health.new()
      local blocked = false
      for _ = 1, 60 * 4 do
        d:update(1 / 60, player_at(4, 3), hl); hl:update(1 / 60)
        for _, e in ipairs(d:take_events()) do
          if e.type == "spikes_blocked" then blocked = true end
          h.is_true(e.type ~= "caught", kind .. " : pas retenu")
        end
      end
      eq(hl.hearts, cfg.health.hearts, kind .. " : aucun cœur perdu")
      h.is_true(blocked, kind .. " : le chat le dit")
    end
  end },
  { name = "araignée : voit le chat, se ramasse, bondit sur lui (1 cœur), puis souffle", fn = function()
    local d = Dangers.new(temple_with({}, { { tx = 2, ty = 3, kind = "spider" } }), room_map())
    local cr = d.creatures[1]
    h.is_true(cr ~= nil and cr.kind == "spider", "araignée créée")
    local hl = Health.new()
    local p = player_at(4, 3)
    local states, leapt = {}, false
    for _ = 1, 60 * 3 do
      d:update(1 / 60, p, hl); hl:update(1 / 60)
      states[cr.state] = true
      for _, e in ipairs(d:take_events()) do if e.type == "spider_leap" then leapt = true end end
      if hl.hearts < cfg.health.hearts then break end
    end
    h.is_true(states.crouch and leapt, "elle se ramasse puis bondit")
    eq(hl.hearts, cfg.health.hearts - 1, "un cœur perdu")
    eq(cr.state, "rest", "elle reprend son souffle")
  end },
  { name = "squelette : poursuit le chat qu'il voit, frappe (1 cœur), puis reste étourdi", fn = function()
    local d = Dangers.new(temple_with({}, { { tx = 2, ty = 5, kind = "skeleton" } }), room_map())
    local cr = d.creatures[1]
    h.is_true(cr ~= nil and cr.kind == "skeleton", "squelette créé")
    local hl = Health.new()
    local p = player_at(5, 5)
    local chased, x0 = false, cr.x
    for _ = 1, 30 do
      d:update(1 / 60, p, hl)
      for _, e in ipairs(d:take_events()) do if e.type == "skeleton_chase" then chased = true end end
    end
    h.is_true(chased and cr.state == "chase", "il voit le chat et le poursuit")
    h.is_true(cr.x > x0, "il s'approche")
    for _ = 1, 60 * 3 do
      d:update(1 / 60, p, hl); hl:update(1 / 60)
      if hl.hearts < cfg.health.hearts then break end
    end
    eq(hl.hearts, cfg.health.hearts - 1, "un cœur perdu")
    h.is_true(not hl:poisoned(), "pas de poison")
    eq(cr.state, "dizzy", "étourdi après son coup")
    hl.invulnerable = 0
    local before = hl.hearts
    for _ = 1, 60 do d:update(1 / 60, p, hl) end
    eq(hl.hearts, before, "étourdi : il ne frappe pas")
    for _ = 1, 60 * 2 do d:update(1 / 60, player_at(8, 1), hl) end
    h.is_true(cr.state ~= "dizzy", "il se reprend")
  end },
  { name = "jets de flammes : éteints avant le 3e labyrinthe, brûlent ensuite, la veste protège", fn = function()
    local function stand(enabled, proof)
      local d = Dangers.new(temple_with({ { tx = 3, ty = 3, kind = "flames" } }), room_map())
      d.flames_enabled, d.flame_proof = enabled, proof
      local hl = Health.new()
      local blocked = false
      local p = player_at(3, 3)
      for _ = 1, 60 * 8 do
        d:update(1 / 60, p, hl); hl:update(1 / 60)
        for _, e in ipairs(d:take_events()) do if e.type == "flame_blocked" then blocked = true end end
      end
      return hl, blocked, d.traps[1]
    end
    local hl, _, tr = stand(false, false)
    eq(hl.hearts, cfg.health.hearts, "éteinte : aucun dégât")
    h.is_true(tr.off, "éteinte : ni dessin ni danger")
    hl = stand(true, false)
    h.is_true(hl.hearts < cfg.health.hearts, "allumée : le chat est brûlé")
    local hl3, blocked = stand(true, true)
    eq(hl3.hearts, cfg.health.hearts, "avec la veste : aucun dégât")
    h.is_true(blocked, "les flammes ont touché la veste")
  end },
  { name = "sablier : les dangers avancent moins vite", fn = function()
    local map = room_map()
    local a = Dangers.new(temple_with({}, { { tx = 2, ty = 2, kind = "spider" } }), map)
    local b = Dangers.new(temple_with({}, { { tx = 2, ty = 2, kind = "spider" } }), map)
    local hl = Health.new()
    local p = player_at(7, 5)
    local x0 = a.creatures[1].x
    for _ = 1, 30 do a:update(1 / 60, p, hl); b:update(1 / 60 * cfg.items.hourglass.time_scale, p, hl) end
    h.is_true(math.abs(b.creatures[1].x - x0) < math.abs(a.creatures[1].x - x0), "araignée ralentie")
  end },
  { name = "9 vies : une vie perdue par mort, badge perdu, retour à 9 à zéro", fn = function()
    local mem = Memory.new()
    local pr = Profile.new(mem:as_backend(), "test")
    pr:new_game(5)
    eq(pr:lives("jungle", 9), 9, "9 vies")
    h.is_true(pr:badge_intact("jungle"), "badge intact")
    eq(pr:lose_life("jungle", 9), 8, "8 vies")
    h.is_true(not pr:badge_intact("jungle"), "badge perdu")
    for _ = 1, 7 do pr:lose_life("jungle", 9) end
    eq(pr:lives("jungle", 9), 1, "1 vie")
    eq(pr:lose_life("jungle", 9), 0, "plus de vies")
    eq(pr:lives("jungle", 9), 9, "les vies reviennent à 9")
    pr:save()
    local p2 = Profile.new(mem:as_backend(), "test"); p2:load()
    eq(p2:lives("jungle", 9), 9, "vies sauvegardées")
    h.is_true(not p2:badge_intact("jungle"), "badge perdu sauvegardé")
  end },
  { name = "piranha : remous, bond, morsure dans l'eau ; rien sur la berge", fn = function()
    local map = room_map()
    for y = 1, 5 do map:set(4, y, GridMap.WATER); map:set(5, y, GridMap.WATER) end
    local t = temple_with()
    t.rivers = { { room = 1, x = 4, y = 1, w = 2, h = 5 } }
    local d = Dangers.new(t, map)
    eq(#d.piranhas, 1, "un piranha dans une rivière de 5 cases")
    local spec = cfg.creatures.piranha
    local hl = Health.new()
    -- sur la berge, loin : aucun dégât même après des sauts d'ambiance
    run(d, player_at(1, 3), hl, 8)
    eq(hl.hearts, cfg.health.hearts, "pas de morsure hors de l'eau")
    -- dans l'eau, immobile : remous puis bond qui mord
    local p = player_at(4, 3)
    local states = {}
    for _ = 1, 60 * 6 do
      d:update(1 / 60, p, hl); hl:update(1 / 60)
      states[d.piranhas[1].state] = true
      if hl.hearts < cfg.health.hearts then break end
    end
    h.is_true(states.warn, "annonce par des remous")
    eq(hl.hearts, cfg.health.hearts - 1, "mordu dans l'eau")
  end },
  { name = "rivière : le chat avance moins vite dans l'eau", fn = function()
    local Player = require("src.game.player")
    local map = room_map()
    for y = 1, 5 do map:set(4, y, GridMap.WATER) end
    local function distance(tx)
      local pl = Player.new(tx * TS + 8, 3 * TS + 8)
      for _ = 1, 15 do pl:update(1 / 60, 0, 1, map) end -- 0,25 s : sans toucher le mur de la salle
      return pl.y - (3 * TS + 8)
    end
    h.is_true(distance(4) < distance(2) * 0.7, "plus lent dans l'eau")
    h.is_true(not map:is_solid(4, 3), "eau franchissable")
  end },
  { name = "piranha : vise le chat qui traverse et le mord en passant", fn = function()
    local map = room_map()
    for y = 1, 5 do map:set(4, y, GridMap.WATER); map:set(5, y, GridMap.WATER) end
    local t = temple_with()
    t.rivers = { { room = 1, x = 4, y = 1, w = 2, h = 5 } }
    local d = Dangers.new(t, map)
    local hl = Health.new()
    -- le chat traverse la rivière à la vitesse de l'eau (≈ 40 px/s), de gauche à droite
    local p = { x = 3 * TS + 8, y = 3 * TS + 8, hw = 5, hh = 4, vx = 40, vy = 0 }
    local bitten = false
    for _ = 1, 60 * 3 do
      p.x = p.x + p.vx / 60
      if p.x > 6 * TS + 8 then p.x, p.vx = 6 * TS + 8, -40 elseif p.x < 3 * TS + 8 then p.x, p.vx = 3 * TS + 8, 40 end
      d:update(1 / 60, p, hl); hl:update(1 / 60)
      if hl.hearts < cfg.health.hearts then bitten = true break end
    end
    h.is_true(bitten, "mordu en traversant")
  end },
  { name = "piranha : avec les bottes de randonnée, plus de morsure", fn = function()
    local map = room_map()
    for y = 1, 5 do map:set(4, y, GridMap.WATER); map:set(5, y, GridMap.WATER) end
    local t = temple_with()
    t.rivers = { { room = 1, x = 4, y = 1, w = 2, h = 5 } }
    local d = Dangers.new(t, map)
    d.piranha_proof = true
    local hl = Health.new()
    local p = { x = 3 * TS + 8, y = 3 * TS + 8, hw = 5, hh = 4, vx = 40, vy = 0 }
    local blocked = false
    for _ = 1, 60 * 4 do
      p.x = p.x + p.vx / 60
      if p.x > 6 * TS + 8 then p.x, p.vx = 6 * TS + 8, -40 elseif p.x < 3 * TS + 8 then p.x, p.vx = 3 * TS + 8, 40 end
      d:update(1 / 60, p, hl); hl:update(1 / 60)
      for _, e in ipairs(d:take_events()) do if e.type == "piranha_blocked" then blocked = true end end
    end
    eq(hl.hearts, cfg.health.hearts, "aucun cœur perdu")
    h.is_true(blocked, "le piranha a tenté de mordre")
  end },
}
