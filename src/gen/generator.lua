-- src/gen/generator.lua — Orchestration de la génération d'un temple (GAME_RULES.md §2 à §4).
-- generator.generate(seed, difficulty) → temple (table de données) ou nil, raison
-- Même seed + même difficulté + même GENERATOR_VERSION ⇒ temple identique sur toutes les plateformes.
-- Lua pur : aucun appel à love.* (CLAUDE.md §4).
local rng = require("src.core.rng")
local grid = require("src.gen.grid")
local layout = require("src.gen.layout")
local locks = require("src.gen.locks")
local rasterize = require("src.gen.rasterize")
local populate = require("src.gen.populate")
local plates = require("src.gen.plates")
local chasms = require("src.gen.chasms")
local rivers = require("src.gen.rivers")
local collapse_plan = require("src.gen.collapse_plan")
local flames = require("src.gen.flames")
local validator = require("src.gen.validator")
local default_cfg = require("data.temple_gen")

local generator = {}

-- À incrémenter à CHAQUE modification qui change le résultat de la génération.
-- 2 (03/12/2026) : herses de pics et dalles de pression (verrou « plate », dalles surprise).
-- 3 (03/12/2026) : plus de pièges à fléchettes.
-- 4 (04/12/2026) : salles au trésor ouvertes par une dalle.
-- 5 (06/12/2026) : 2 à 3 serpents garantis par temple.
-- 6 (06/12/2026) : pièges à loup (et pics) à la place des flammes et du sol fragile.
-- 7 (06/12/2026) : gouffres franchis par un pont de corde.
-- 8 (06/12/2026) : rivières à piranhas.
-- 9 (06/12/2026) : aucune créature sur un piège ni à côté.
-- 10 (06/12/2026) : clé ancienne toujours présente (porte de l'idole), gouffre jamais devant un mur secret.
-- 11 (06/12/2026) : portes de sortie, ouvertes par la clé des sorties (dans un coffre).
-- 12 (06/12/2026) : plus de porte ailleurs que devant la salle de l'idole et les sorties.
-- 13 (06/12/2026) : l'entrée est bouchée par un rocher dès la prise de l'idole.
-- 14 (06/12/2026) : plus d'araignées.
-- 15 (16/12/2026) : bouches à flammes (allumées à partir du 3e labyrinthe visité).
generator.GENERATOR_VERSION = 15

local function try_build(seed, p, cfg)
  local root = rng.new(seed)
  local r_layout = root:derive("layout")
  local r_locks = root:derive("locks")
  local r_secrets = root:derive("secrets")
  local r_populate = root:derive("populate")
  local r_collapse = root:derive("collapse")
  local r_plates = root:derive("plates")
  local r_vaults = root:derive("vaults")
  local r_chasms = root:derive("chasms")
  local r_rivers = root:derive("rivers")
  local r_exitkey = root:derive("exitkey")

  local L, why = layout.build(r_layout, p.size, p, cfg)
  if not L then return nil, why end
  locks.place(r_locks, L, r_locks:int(p.locks[1], p.locks[2]), cfg.lock_kinds)
  -- Pièges qui se referment : choisis avant la rasterisation (couloir réduit à une voie)
  plates.choose_closing_edges(r_plates, L, cfg.closing_traps and cfg.closing_traps[p.index] or 0)
  layout.add_secrets(r_secrets, L, r_secrets:int(p.secrets[1], p.secrets[2]), cfg.room_margin,
    rasterize.corridor_mask(L))
  local vault_count = cfg.vaults and r_vaults:int(cfg.vaults[1], cfg.vaults[2]) or 0
  layout.add_vaults(r_vaults, L, vault_count, cfg.room_margin, rasterize.corridor_mask(L))
  local ok
  ok, why = rasterize.build(L)
  if not ok then return nil, why end
  chasms.place(r_chasms, L, cfg.chasms and cfg.chasms[p.index] or 0)
  rivers.place(r_rivers, L, cfg.rivers and cfg.rivers[p.index] or 0)
  if cfg.exit_doors then
    local busy = chasms.tiles(L)
    for _, t in ipairs(rivers.tiles(L)) do busy[#busy + 1] = t end
    ok, why = locks.place_exit_key(r_exitkey, L, busy)
    if not ok then return nil, why end
  end
  ok, why = plates.place(r_plates, L, cfg)
  if not ok then return nil, why end
  populate.run(r_populate, L, p, cfg)
  flames.place(root:derive("flames"), L, cfg.flames and cfg.flames[p.index] or 0)
  ok, why = collapse_plan.build(r_collapse, L, p, cfg)
  if not ok then return nil, why end
  return L
end

-- Copie des données utiles (sans fonctions) : c'est ce qui sera sauvegardé (SAVE_SYSTEM.md §4.3)
local function to_temple(L, seed, difficulty, attempt)
  return {
    seed = seed,
    generator_version = generator.GENERATOR_VERSION,
    difficulty = difficulty,
    attempt = attempt,
    w = L.size, h = L.size, size = L.size,
    tiles = L.tiles,
    rooms = L.rooms,
    edges = L.edges,
    entrance = { room = L.entrance.room, tx = L.entrance.tx, ty = L.entrance.ty, side = L.entrance.side },
    exits = L.exits,
    treasure = L.treasure,
    treasure_room = L.treasure_room,
    doors = L.doors,
    locks = L.locks,
    secrets = L.secrets,
    gold = L.gold, chests = L.chests, relics = L.relics,
    traps = L.traps, creatures = L.creatures,
    plates = L.plates,
    vaults = L.vaults,
    chasms = L.chasms,
    rivers = L.rivers,
    collapse_plan = L.collapse_plan,
    bonus = L.bonus,
  }
end

-- Labyrinthe bonus (16/12/2026, trouvé avec les 5 fragments de carte) : sans danger, sans clé, porte,
-- coffre ni salle secrète ; uniquement des pièces (beaucoup), une entrée, une sortie, et 2 minutes avant
-- que tout s'écroule (17/12/2026 ; 60 s auparavant, labyrinthe un peu agrandi et plus de pièces).
generator.BONUS_VERSION = 2 -- labyrinthe bonus déjà généré mais jamais joué : refait s'il est plus ancien
local BONUS = {
  params = { size = 52, rooms = { 11, 12 }, room_size = { 4, 7 }, locks = { 0, 0 }, secrets = { 0, 0 },
             exits = { 1, 1 }, traps = 0, creatures = 0, collapses = 3, countdown_factor = 1, coins_per_room = { 6, 9 } },
  cfg = { vaults = { 0, 0 }, closing_traps = { 0, 0, 0, 0, 0 }, chasms = { 0, 0, 0, 0, 0 }, rivers = { 0, 0, 0, 0, 0 },
          flames = { 0, 0, 0, 0, 0 }, snakes = { 0, 0, 0, 0, 0 }, exit_doors = false, countdown_fixed = 120 },
}

local function bonus_settings(cfg)
  local c = {}
  for k, v in pairs(cfg) do c[k] = v end
  for k, v in pairs(BONUS.cfg) do c[k] = v end
  local p = {}
  for k, v in pairs(BONUS.params) do p[k] = v end
  p.index = 1
  return c, p
end

local function strip_bonus(L)
  L.bonus = true
  L.locks, L.doors, L.plates, L.chests, L.relics, L.traps, L.creatures = {}, {}, {}, {}, {}, {}, {}
  L.secrets, L.vaults, L.chasms, L.rivers = {}, {}, {}, {}
  return L
end

-- Réglages d'un monde (data/temple_gen.lua, worlds) appliqués sur des copies (17/12/2026)
local function world_settings(cfg, p, world)
  local w = cfg.worlds and world and cfg.worlds[world]
  if not w then return cfg, p end
  local c, q = {}, {}
  for k, v in pairs(cfg) do c[k] = v end
  for k, v in pairs(w.cfg or {}) do c[k] = v end
  for k, v in pairs(p) do q[k] = v end
  for k, v in pairs(w.params or {}) do q[k] = v end
  return c, q
end

-- options (facultatif) : { cfg = table de paramètres (tests) }
-- options.bonus : labyrinthe bonus (voir BONUS)
-- options.world : monde du temple (réglages propres : data/temple_gen.lua, worlds), 17/12/2026
function generator.generate(seed, difficulty, options)
  local cfg = (options and options.cfg) or default_cfg
  difficulty = math.max(1, math.min(#cfg.difficulties, difficulty or 1))
  local p = cfg.difficulties[difficulty]
  p.index = difficulty
  cfg, p = world_settings(cfg, p, options and options.world)
  local bonus = options and options.bonus
  if bonus then cfg, p = bonus_settings(cfg) end
  local reasons = {}

  for attempt = 0, cfg.max_attempts - 1 do
    local sub_seed = rng.hash32(seed, attempt)
    local L, why = try_build(sub_seed, p, cfg)
    if L and bonus then strip_bonus(L) end
    if L then
      local temple = to_temple(L, seed, difficulty, attempt)
      temple.world = options and options.world or nil
      local valid, failures = validator.run(temple, cfg, p)
      if valid then
        return temple, reasons
      end
      why = table.concat(failures, " ; ")
    end
    reasons[#reasons + 1] = string.format("essai %d : %s", attempt, why or "?")
  end
  return nil, reasons
end

-- Empreinte stable d'un temple (tests de reproductibilité, GAME_RULES.md §3.3)
function generator.fingerprint(t)
  local h = rng.hash32(t.size, t.generator_version)
  local tiles = t.tiles
  for i = 1, #tiles, 64 do
    local acc = 0
    for k = i, math.min(i + 63, #tiles) do acc = (acc * 7 + tiles[k]) % 1000000007 end
    h = rng.hash32(h, acc)
  end
  local function add_points(list)
    for _, e in ipairs(list) do h = rng.hash32(h, e.tx, e.ty) end
  end
  add_points(t.exits); add_points(t.doors); add_points(t.locks)
  add_points(t.gold); add_points(t.chests); add_points(t.traps); add_points(t.creatures)
  add_points(t.plates or {})
  h = rng.hash32(h, t.entrance.tx, t.entrance.ty, t.treasure.tx, t.treasure.ty, t.collapse_plan.countdown)
  for _, ev in ipairs(t.collapse_plan.events) do
    for _, tile in ipairs(ev.tiles) do h = rng.hash32(h, tile[1], tile[2], ev.time_ds) end
  end
  return h
end

generator.grid = grid
return generator
