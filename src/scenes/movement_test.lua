-- src/scenes/movement_test.lua — Scène d'exploration et d'évasion (Missions 02 à 08).
-- Sert au terrain de test, à l'exploration d'un temple du visualiseur (non sauvegardée) et à
-- l'exploration du temple de la partie (mode « monde » : cases explorées et position sauvegardées).
local display = require("src.platform.display")
local clock = require("src.core.clock")
local scenes = require("src.core.scene_manager")
local log = require("src.core.log")
local actions = require("src.input.actions")
local keyboard = require("src.input.keyboard")
local GridMap = require("src.game.grid_map")
local Player = require("src.game.player")
local Camera = require("src.render.camera")
local TempleRenderer = require("src.render.temple_renderer")
local TouchControls = require("src.ui.touch_controls")
local music = require("src.audio.music")
local sfx = require("src.audio.sfx")
local text = require("src.ui.text")
local session = require("src.progression.session")
local TempleState = require("src.game.temple_state")
local Minimap = require("src.ui.minimap")
local Hud = require("src.ui.hud")
local debug_overlay = require("src.ui.debug_overlay")
local icfg = require("data.interactions")
local dcfg = require("data.dangers")
local Health = require("src.game.health")
local Items = require("src.game.items")
local haptics = require("src.platform.haptics")
local Dangers = require("src.game.dangers")
local Escape = require("src.game.escape")
local scoring = require("src.game.scoring")
local ecfg = require("data.escape")
local GridMap = require("src.game.grid_map")

local DEFAULT_WORLD = "jungle" -- hors partie (visualiseur) ; en partie : le monde du temple (17/12/2026)

local ITEM_NAMES = { hourglass = "Sablier", torch = "Torche", antidote = "Antidote" }

local SAVE_INTERVAL = 30   -- s : sauvegarde périodique en mode monde (SAVE_SYSTEM.md §6)
local EXPLORE_RADIUS = 5   -- cases découvertes autour du joueur

local MovementTest = {}
MovementTest.__index = MovementTest

local ACTION_NAMES = {
  interact = "Interaction",
  item_1 = "Sablier",
  item_2 = "Torche",
  item_3 = "Antidote",
}

-- Protections des vêtements portés (data/garments.lua, champ protects) : bottes → piranhas sans effet,
-- short → serpents sans effet, veste → flammes sans effet (16/12/2026, vêtements échangés le 17/12/2026),
-- chapeau → plus de poison des scorpions (17/12/2026)
-- Épée lumineuse (18/12/2026) : le labyrinthe n'est plus dans l'ombre et toute la carte est dévoilée
-- (mini-carte comprise), sauf les salles secrètes pas encore trouvées (elles restent une surprise).
function MovementTest:apply_full_light()
  if not (self.full_light and self.explored and self.state) then return end
  local w = self.map.w
  local hidden = {}
  for i, s in ipairs(self.temple.secrets or {}) do
    local r = self.temple.rooms[s.room]
    if r and not self.state.secrets_found[i] then
      for y = r.y - 1, r.y + r.h do
        for x = r.x - 1, r.x + r.w do hidden[y * w + x + 1] = true end
      end
    end
  end
  -- pyramide : le couloir et la porte derrière le mur fragile restent cachés tant qu'il est debout
  local pyr = self.pyramid
  if pyr and not pyr.saved.wall_broken then
    for y = 0, pyr.d.wall[1][2] do
      for x = pyr.d.wall[1][1] - 1, pyr.d.wall[#pyr.d.wall][1] + 1 do hidden[y * w + x + 1] = true end
    end
  end
  for i = 1, w * self.map.h do
    if not hidden[i] then self.explored[i] = true end
  end
  self.explored_count = w * self.map.h
  self.renderer:set_fog(self.explored, icfg.fog)
  self.renderer.lighting.full_light = true
  if self.minimap then self.minimap:mark_dirty() end
end

-- Objets du marché à l'entrée du labyrinthe (23/12/2026) : le chat dit ce qu'il a, la carte magique
-- s'allume (le temps qui reste est gardé dans la progression du temple, pour une reprise)
function MovementTest:start_market_fx(resumed)
  local fx = self.market_fx
  if not (fx and self.hud) then return end
  if not resumed then
    if fx.antidote then self.hud:message("J'ai acheté une fiole d'antidote en plus : ça peut servir !") end
    if fx.compass and not self.state.artifact_taken and not self.temple.bonus then
      self.hud:message("Ma boussole magique montre où est l'artefact !")
    end
  end
  if (fx.map_time or 0) > 0 and not self.full_light then
    self.magic_map = true
    local mask = {}
    local hidden = self:secret_mask()
    for i = 1, self.map.w * self.map.h do
      if not hidden[i] then mask[i] = true end
    end
    self.renderer:set_fog(mask, icfg.fog)
    self.renderer.lighting.full_light = true
    self.hud:message(resumed and "Ma carte magique éclaire encore le labyrinthe !"
      or string.format("Ma carte magique éclaire tout le labyrinthe pendant %d minutes !", math.floor(fx.map_time / 60 + 0.5)))
  end
end

function MovementTest:update_magic_map(dt)
  if not self.magic_map then return end
  local fx = self.market_fx
  local before = fx.map_time
  fx.map_time = math.max(0, fx.map_time - dt)
  if before > 15 and fx.map_time <= 15 then self.hud:message("Ma carte magique commence à s'éteindre…") end
  if fx.map_time <= 0 then
    self.magic_map = false
    self.renderer:set_fog(self.explored, icfg.fog)
    self.renderer.lighting.full_light = self.full_light and true or false
    self.hud:message("La carte magique s'est éteinte.")
  end
end

-- Cases des salles secrètes pas encore trouvées (elles restent cachées même tout éclairé)
function MovementTest:secret_mask()
  local w = self.map.w
  local hidden = {}
  for i, s in ipairs(self.temple.secrets or {}) do
    local r = self.temple.rooms[s.room]
    if r and not self.state.secrets_found[i] then
      for y = r.y - 1, r.y + r.h do
        for x = r.x - 1, r.x + r.w do hidden[y * w + x + 1] = true end
      end
    end
  end
  return hidden
end

-- Boussole magique (marché, 23/12/2026) : flèche dorée autour du chat, tournée vers l'artefact
function MovementTest:draw_compass(px, py)
  local fx = self.market_fx
  if not (fx and fx.compass and self.state) or self.state.artifact_taken or self.state.carrying
     or self.temple.bonus or self.dying then return end
  local t = self.temple.treasure
  local ts = self.map.tile_size
  local tx, ty = (t.tx + 0.5) * ts, (t.ty + 0.5) * ts
  local cy = py - 4
  local dx, dy = tx - px, ty - cy
  local d = math.sqrt(dx * dx + dy * dy)
  if d < ts * 2.5 then return end
  local a = math.atan2(dy, dx)
  local fade = math.min(1, (d - ts * 2.5) / (ts * 2))
  local pulse = 0.5 + 0.5 * math.sin(clock.real_time * 5)
  local r = 21 + pulse * 2
  local sx, sy = px - self.camera.x + math.cos(a) * r, cy - self.camera.y + math.sin(a) * r
  local lg = love.graphics
  lg.push()
  lg.translate(math.floor(sx + 0.5), math.floor(sy + 0.5))
  lg.rotate(a)
  local tip, back, half = 7, -5, 5
  lg.setColor(0.25, 0.12, 0.02, 0.9 * fade)
  lg.polygon("fill", tip + 1.5, 0, back - 1.5, -half - 1.5, back + 1, 0, back - 1.5, half + 1.5)
  lg.setColor(1, 0.82 + 0.1 * pulse, 0.3, fade)
  lg.polygon("fill", tip, 0, back, -half, back + 2, 0, back, half)
  lg.setColor(1, 1, 0.85, 0.8 * fade)
  lg.polygon("fill", tip, 0, back + 1, -half + 1, back + 2.5, 0)
  lg.pop()
  lg.setColor(1, 1, 1, 1)
end

function MovementTest:apply_garment_protections()
  if not (self.state and self.dangers) then return end
  local owned = {} -- seulement les vêtements portés dans le monde de ce temple (17/12/2026)
  for _, id in ipairs(require("src.progression.garments").worn(self.state.progression.garments, self.world_id)) do
    owned[id] = true
  end
  self.dangers.piranha_proof, self.dangers.snake_proof, self.dangers.flame_proof = false, false, false
  self.dangers.scorpion_poison_proof = false
  self.dangers.spike_proof = false
  self.dangers.skeleton_proof = false
  -- vêtements lourds : le chat va moins vite (casque d'armure, 18/12/2026)
  local mult = 1
  for _, g in ipairs(require("data.garments")) do
    if owned[g.id] and g.speed then mult = mult * g.speed end
  end
  if self.player then self.player.speed_mult = mult end
  -- épée lumineuse (18/12/2026) : plus d'ombre, tout le labyrinthe dévoilé (voir apply_full_light)
  self.full_light = false
  for _, g in ipairs(require("data.garments")) do
    if owned[g.id] and g.lights then self.full_light = true end
  end
  -- secondes en plus pour s'échapper (némès de pharaon, 21/12/2026)
  self.escape_bonus = 0
  for _, g in ipairs(require("data.garments")) do
    if owned[g.id] and g.escape_bonus then self.escape_bonus = self.escape_bonus + g.escape_bonus end
  end
  self.garment_escape_bonus = self.escape_bonus
  -- sablier d'or acheté au marché (23/12/2026)
  if self.market_fx and self.market_fx.seconds then self.escape_bonus = self.escape_bonus + self.market_fx.seconds end
  for _, g in ipairs(require("data.garments")) do
    if owned[g.id] and g.protects == "piranha" then self.dangers.piranha_proof = true end
    if owned[g.id] and g.protects == "snake" then self.dangers.snake_proof = true end
    if owned[g.id] and g.protects == "flame" then self.dangers.flame_proof = true end
    if owned[g.id] and g.protects == "scorpion_poison" then self.dangers.scorpion_poison_proof = true end
    if owned[g.id] and g.protects == "spikes" then self.dangers.spike_proof = true end
    if owned[g.id] and g.protects == "skeleton" then self.dangers.skeleton_proof = true end
  end
end

-- Ce que dit le chat quand un vêtement le protège (data/garments.lua, champ blocked)
-- Phrase du vêtement qui donne du temps en plus à l'évasion (némès de pharaon, 21/12/2026)
function MovementTest:garment_bonus_line()
  local worn = {}
  for _, id in ipairs(require("src.progression.garments").worn(self.state.progression.garments, self.world_id)) do
    worn[id] = true
  end
  for _, g in ipairs(require("data.garments")) do
    if g.escape_bonus and worn[g.id] and g.bonus_line then return g.bonus_line end
  end
  return string.format("J'ai %d secondes de plus pour m'échapper !", self.garment_escape_bonus or 0)
end

function MovementTest:garment_blocked(danger)
  -- le vêtement porté dans ce monde (veste dans la jungle, plastron dans le Souterrain…), 18/12/2026
  local worn = {}
  for _, id in ipairs(require("src.progression.garments").worn(self.state.progression.garments, self.world_id)) do
    worn[id] = true
  end
  for _, g in ipairs(require("data.garments")) do
    if g.protects == danger and worn[g.id] then return g.blocked end
  end
  for _, g in ipairs(require("data.garments")) do
    if g.protects == danger then return g.blocked end
  end
  return "Ha ! Je suis protégé !"
end

function MovementTest:open_pause()
  local entries
  if self.on_exit then
    -- Labyrinthe bonus (17/12/2026) : le quitter avant la sortie le fait s'écrouler (une seule tentative,
    -- pièces de la course perdues) ; le bouton le dit
    local forfeit = self.temple.bonus and self.escape and not self.state.artifact_taken
    entries = { { label = forfeit and "Abandonner (tout s'écroule)" or self.exit_label or "Retour", on_press = function()
      scenes.pop() -- pause
      if forfeit then self:bonus_lose_gold() end
      self:persist_now()
      if self.entry then session.profile.store:backup() end -- copie de secours en quittant le temple
      self.on_exit({ quit = true })
    end } }
  else
    entries = {
      { label = "Titre", on_press = function()
        scenes.switch(require("src.scenes.title").new())
      end },
      { label = "Temples", on_press = function()
        scenes.switch(require("src.scenes.temple_viewer").new())
      end },
    }
  end
  local lighting = self.renderer.lighting
  table.insert(entries, 1, {
    label_fn = function() return lighting:preset_name() end,
    on_press = function()
      lighting:cycle_preset()
      session.settings:set("lighting_preset", lighting.preset)
    end,
  })
  self:persist_now() -- ouverture de la pause : moment sûr pour sauvegarder
  scenes.push(require("src.scenes.pause").new(entries))
end

-- options (facultatif) : temple (généré), entry (temple de la partie : active la sauvegarde),
-- resume (instantané de reprise), on_exit (fonction), exit_label (texte)
function MovementTest.new(options)
  options = options or {}
  local self = setmetatable({}, MovementTest)
  self.options = options
  self.pausable = true
  self.uses_multitouch = true -- le geste à 3 doigts du débogage est désactivé ici
  self.on_exit, self.exit_label = options.on_exit, options.exit_label
  if options.temple then
    self.map = GridMap.from_temple(options.temple, 16)
    self.temple = options.temple
  else
    self.map = GridMap.from_ascii(require("data.maps.test_playground"), 16)
  end
  local start = self.map:find_marker("P")
  local ts = self.map.tile_size
  self.player = Player.new(start.tx * ts + ts / 2, start.ty * ts + ts / 2)
  self.camera = Camera.new()

  -- Mode monde : temple de la partie, sauvegarde des cases explorées et de la position
  self.entry = options.entry
  -- musique du temple (data/world.lua, champ music), 15/12/2026
  local node, node_world = nil, nil
  if self.entry and self.entry.key then node, node_world = require("src.world.world_map").node_def(self.entry.key) end
  self.music_track = node and node.music
  -- monde du temple (vies et fragments par monde)
  self.world_id = node_world and node_world.id or DEFAULT_WORLD
  if self.temple then
    -- État du temple (Mission 06). Hors mode monde : état local, non sauvegardé.
    local profile = self.entry and session.profile
    self.state = TempleState.new(self.temple, self.map, {
      progress = self.entry and self.entry.progress or {},
      visit = (options.resume and options.resume.visit) or options.carry_visit or nil,
      progression = profile and profile.data.progression or { gold_total = 0, relics = {} },
      temple_key = self.entry and self.entry.key or "visualiseur",
      world = self.world_id,
    })
    self.explored = self.entry and session.profile:explored_mask(self.entry, self.map.w) or {}
    self.explored_count = 0
    for _ in pairs(self.explored) do self.explored_count = self.explored_count + 1 end
    self.hud = Hud.new()
    -- Dangers, santé et accessoires (Mission 07). Reprise : cœurs, poison et charges conservés.
    local run = options.resume and options.resume.run
    self.health = Health.new(run and run.health)
    self.items = Items.new(run and run.items)
    -- Objets du marché pour ce labyrinthe (23/12/2026, voir src/progression/market.lua)
    self.market_fx = self.entry and self.entry.progress.market_fx or nil
    if self.market_fx and self.market_fx.antidote and not (run and run.items) then
      self.items.charges.antidote = self.items.charges.antidote + self.market_fx.antidote
    end
    self.dangers = Dangers.new(self.temple, self.map)
    -- Bouches à flammes (16/12/2026) : allumées à partir du 3e labyrinthe visité (choix fait à la 1re
    -- visite et gardé dans la progression du temple) ; toujours allumées dans le visualiseur
    local prg = self.state.progress
    -- rang de ce temple dans l'ordre des visites (la sauvegarde ajoute chaque temple à sa 1re visite ;
    -- le labyrinthe bonus ne compte pas) : 0 pour le 1er labyrinthe visité
    local rank, world_rank = 0, 0 -- world_rank : rang dans les visites de ce monde (artefacts, 18/12/2026)
    if self.entry then
      for _, t in ipairs(session.profile.data.temples) do
        if t.key == self.entry.key then break end
        local def, wdef = require("src.world.world_map").node_def(t.key)
        if not (def and (def.bonus or def.pyramid)) then -- la pyramide ne compte pas non plus (23/12/2026)
          rank = rank + 1
          if wdef and wdef.id == self.world_id then world_rank = world_rank + 1 end
        end
      end
    end
    self.world_rank = world_rank
    if self.entry and prg.flames == nil then prg.flames = rank >= 2 end
    -- musique : celle du rang de visite (data/audio.lua, temple_music), sauf si le temple en impose une
    if self.entry and not self.music_track and not self.temple.bonus then
      local audio = require("data.audio")
      local wm = audio.world_music and audio.world_music[self.world_id]
      local tm = audio.temple_music -- au-delà de la liste, on repart du début
      self.music_track = (wm and wm[world_rank + 1]) or tm[rank % #tm + 1] -- musique du monde d'abord (19/12/2026)
    end
    self.dangers.flames_enabled = (not self.entry) or prg.flames == true
    -- Artefact du temple (16/12/2026) : selon l'ordre de visite (data/artifacts.lua), fixé à la 1re visite
    -- (le rang de visite décide toujours : src/progression/artifact_shelf.lua)
    local art = require("src.progression.artifact_shelf").resolve(self.entry and world_rank or 0, self.world_id)
    if self.entry then prg.artifact = art.id end
    self.artifact_def = art
    self.local_lives = dcfg.health.lives_per_world -- hors mode monde (visualiseur)
  end
  if self.entry then
    self.save_timer = SAVE_INTERVAL
    self.last_save_time = nil
    if options.resume then
      local p = options.resume.player
      self.player.x, self.player.y, self.player.facing = p.x, p.y, p.facing
      self.player.prev_x, self.player.prev_y = p.x, p.y
      log.info("Reprise du temple en (%.0f, %.0f)", p.x, p.y)
    end
  end
  -- Le rendu est créé après l'état : portes ouvertes et murs révélés sont déjà sur la carte
  -- décor du monde du temple (data/tilesets/<monde>.lua : jungle, souterrain…), 17/12/2026
  local biome = love.filesystem.getInfo("data/tilesets/" .. self.world_id .. ".lua", "file") and self.world_id or "jungle"
  self.renderer = TempleRenderer.new(self.map, self.temple, biome)
  self.renderer.state = self.state
  if self.artifact_def then self.renderer:set_artifact(self.artifact_def) end
  -- écureuil qui danse dans la 1re salle au trésor (22/12/2026)
  local sq_mod = require("src.game.squirrel")
  self.squirrel = sq_mod.here(self.world_id, self.world_rank) and sq_mod.place(self.temple, self.map) or nil
  self.renderer:set_squirrel(self.squirrel)
  -- coffre rigolo qui s'enfuit, dans une salle secrète des donjons du Souterrain (23/12/2026)
  self.runaway = require("src.game.runaway_chest").new(self.temple, self.map, self.world_id,
    function(n) return love.math.random(n) end)
  self.renderer:set_runaway(self.runaway)
  -- momie rigolote dans son sarcophage, 3e labyrinthe visité de l'Égypte (23/12/2026)
  self.sarcophagus = require("src.game.sarcophagus").new(self.temple, self.map, self.world_id, self.world_rank)
  self.renderer:set_sarcophagus(self.sarcophagus)
  -- intérieur de la pyramide (23/12/2026) : leviers, coffre, sceptre, mur fragile, porte à patte
  if self.temple.pyramid and self.state then
    self.pyramid = require("src.game.pyramid_level").new(self.temple, self.map, self.state.progress, self.state.progression)
    self.state.extra_target = function(x, y) return self.pyramid:target(x, y) end
    self.renderer:set_pyramid(self.pyramid)
    local d = self.temple.pyramid
    for _, list in ipairs({ d.wall, d.door }) do
      for _, c in ipairs(list) do self.renderer:tile_changed(c[1], c[2]) end
    end
  end
  -- sceptre patte de chat : le chat le tient dans tous les mondes une fois trouvé (23/12/2026)
  self.renderer:set_hold_scepter(self.state and self.state.progression.scepter)
  if self.state and self.renderer.character then
    self.renderer.character:set_garments(require("src.progression.garments").worn(self.state.progression.garments, self.world_id)) -- vêtements portés dans ce monde
  end
  self:apply_garment_protections()
  if self.pyramid then self.full_light = true end -- la pyramide est éclairée par ses braseros
  self.renderer.dangers, self.renderer.health, self.renderer.items = self.dangers, self.health, self.items
  self.renderer.lighting.preset = session.settings:get("lighting_preset") or 1
  if self.state then
    self.minimap = Minimap.new(self.map, self.temple, self.state)
    self.renderer:set_fog(self.explored, icfg.fog)
    self:mark_explored()
    self:apply_full_light()
    self:start_market_fx(options.resume ~= nil)
    self.gold_at_start = self.state.progression.gold_total or 0
    -- Reprise pendant une évasion : même temps écoulé, éboulements passés réappliqués
    local r = options.resume
    if r and r.phase == "escape" and r.escape then self:start_escape(r.escape.elapsed or 0) end
    -- Labyrinthe bonus (16/12/2026) : les 2 minutes commencent dès l'entrée (s'il n'est pas déjà réussi)
    if self.temple.bonus and not self.escape and not self.state.artifact_taken then self:start_escape(0) end
  end
  self.controls = TouchControls.new()
  -- écran tactile : le héros ne dit que les infos principales (20/12/2026)
  if self.hud then self.hud.essential_only = self.controls.visible end
  self.last_action = nil
  self.last_action_time = 0
  self.panel_text = ""
  self.panel_timer = 0
  actions.reset()
  return self
end

function MovementTest:display_changed()
  self.controls:layout()
end

function MovementTest:pause()
  sfx.stop_loops()
  self.controls:cancel_all()
  keyboard.reset()
  actions.reset()
end

function MovementTest:resume()
  actions.reset() -- un appui fait dans la pause ne doit pas agir au retour
end

-- Entrées : appelé par app.lua avant la simulation
function MovementTest:input_update(dt)
  self.controls:update(dt)
end

-- Vies restantes dans le monde courant
function MovementTest:lives()
  if self.entry then return session.profile:lives(self.world_id, dcfg.health.lives_per_world) end
  return self.local_lives
end

-- Plus de cœurs : une vie perdue (D28), message, puis retour à l'entrée ou à la carte
function MovementTest:start_dying(reason)
  local left
  -- 06/12/2026 (remplace D08) : une vie perdue ne fait rien perdre de ce qui a été ramassé :
  -- reliques acquises tout de suite, pièces, clés et portes ouvertes conservées, idole gardée
  if self.state then self.state:commit_run_relics() end
  -- Pendant l'évasion (sauf chrono écoulé) : le chat repart d'où il est, l'idole en main
  local respawn = self.escape ~= nil and reason ~= "timeout"
  if self.entry then
    left = session.profile:lose_life(self.world_id, dcfg.health.lives_per_world)
    session.profile:store_explored(self.entry, self.explored, self.map.w) -- la carte reste acquise
    session.profile:save()
    if not (respawn and left > 0) then
      session.profile:invalidate_suspend() -- la visite recommence : l'instantané ne vaut plus
    end
  else
    self.local_lives = self.local_lives - 1
    left = self.local_lives
    if left <= 0 then self.local_lives = dcfg.health.lives_per_world end
  end
  self.dying = { timer = dcfg.death.duration, lives_left = left, reason = reason, respawn = respawn and left > 0 }
  self.hud:lose_life(left + 1) -- le cœur perdu s'efface en fondu
  actions.reset()
end

-- Évasion (Mission 08) -------------------------------------------------------------

-- Prise de l'artefact (ou « rejouer l'évasion » dans un temple déjà réussi, D07) : alarme et chrono
function MovementTest:start_escape(elapsed)
  local resumed = elapsed and elapsed > 0
  self.escape = Escape.new(self.temple, self.map, { elapsed = elapsed, bonus = self.escape_bonus })
  self.renderer.escape = self.escape
  self.state.carrying = true
  self.escape_started_gold = self.state.progression.gold_total or 0
  -- Éboulements déjà passés (reprise) : gravats à l'écran
  for _, ev in ipairs(self.escape.events) do
    if ev.done then
      for _, t in ipairs(ev.tiles) do self.renderer.tilemap:set_rubble(t[1], t[2]) end
    end
  end
  self.minimap:mark_dirty()
  if not resumed and self.temple.bonus then
    self.camera:shake(ecfg.alarm_shake[1], ecfg.alarm_shake[2])
    local secs = self.escape.countdown
    local delay = secs % 60 == 0 and (secs == 60 and "une minute" or (secs / 60 == 2 and "deux minutes" or (secs / 60) .. " minutes"))
      or (secs .. " secondes")
    self.hud:message("Ce labyrinthe va s'écrouler dans " .. delay .. " ! Vite, un max de pièces et la sortie !", true)
  elseif not resumed then
    self.player:celebrate()
    self:react(dcfg.portraits.joy)
    self.camera:shake(ecfg.alarm_shake[1], ecfg.alarm_shake[2])
    self.alarm_flash = 1.0
    -- le temple commence à s'effondrer autour du chat
    for _ = 1, ecfg.urgency.alarm_falls or 2 do self.renderer:ambient_fall(self.player.x, self.player.y) end
    self.hud:message("Le temple s'effondre ! Je dois trouver une sortie !", true)
    if (self.garment_escape_bonus or 0) > 0 then
      self.hud:message(self:garment_bonus_line(), true)
    end
    if self.market_fx and self.market_fx.seconds then
      self.hud:message(string.format("Mon sablier d'or me donne %d secondes de plus !", self.market_fx.seconds), true)
    end
    self.save_soon = true
  end
end

-- Ambiance d'urgence (visuelle) : secousses par intermittence et petits flashs rouges,
-- de plus en plus rapprochés à mesure que le compte à rebours s'écoule
local function lerp(a, b, t) return a + (b - a) * t end

function MovementTest:urgency_level()
  if not self.escape then return 0 end
  return 1 - self.escape:time_left() / math.max(1, self.escape.countdown)
end

function MovementTest:update_urgency(dt)
  if not self.escape or self.dying then return end
  local u = ecfg.urgency
  local k = self:urgency_level()
  self.rumble_timer = (self.rumble_timer or 1.0) - dt
  if self.rumble_timer <= 0 then
    local lo = lerp(u.rumble_every[1], u.rumble_every_end[1], k)
    local hi = lerp(u.rumble_every[2], u.rumble_every_end[2], k)
    self.rumble_timer = lo + love.math.random() * (hi - lo)
    self.camera:shake(u.rumble_shake[1] * (1 + k), u.rumble_shake[2])
    self.red_flash = u.flash[2]
    -- pierres qui tombent d'un mur proche, visibles à l'écran (décor, sans boucher le passage)
    self.renderer:ambient_fall(self.player.x, self.player.y)
  end
  -- chutes de pierres régulières, de plus en plus rapprochées
  if u.falls_every then
    self.fall_timer = (self.fall_timer or 0.5) - dt
    if self.fall_timer <= 0 then
      local lo = lerp(u.falls_every[1], u.falls_every_end[1], k)
      local hi = lerp(u.falls_every[2], u.falls_every_end[2], k)
      self.fall_timer = lo + love.math.random() * (hi - lo)
      for _ = 1, love.math.random(1, 2) do self.renderer:ambient_fall(self.player.x, self.player.y) end
    end
  end
  -- poussière et gravillons qui tombent du plafond (en pixels d'écran)
  if u.dust_rate then
    local rain = self.dust_rain or {}
    self.dust_rain = rain
    local w, h = love.graphics.getDimensions()
    self.dust_acc = (self.dust_acc or 0) + dt * lerp(u.dust_rate[1], u.dust_rate[2], k)
    local unit = math.max(1, math.floor(h / 240))
    while self.dust_acc >= 1 do
      self.dust_acc = self.dust_acc - 1
      local pebble = love.math.random() < 0.3
      rain[#rain + 1] = { x = love.math.random() * w, y = -4 * unit, vy = (pebble and 140 or 45) * unit * (0.7 + love.math.random() * 0.6),
                          vx = (love.math.random() - 0.5) * 12 * unit, pebble = pebble,
                          size = unit * (pebble and love.math.random(1, 3) or love.math.random(2, 4)),
                          life = h * (0.3 + love.math.random() * 0.7) }
    end
    for i = #rain, 1, -1 do
      local p = rain[i]
      p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
      if p.y > p.life then table.remove(rain, i) end
    end
  end
end

-- Bord rouge qui pulse + flashs (dessinés par-dessus le temple, sous l'interface)
function MovementTest:draw_urgency()
  local lg = love.graphics
  local u = ecfg.urgency
  local w, h = lg.getDimensions()
  lg.push("all")
  lg.origin()
  if self.escape and not self.dying then
    local k = self:urgency_level()
    local hz = lerp(u.pulse_hz[1], u.pulse_hz[2], k)
    local pulse = 0.6 + 0.4 * math.sin(clock.real_time * hz * 2 * math.pi)
    local a = lerp(u.vignette[1], u.vignette[2], k) * pulse
    local band = math.floor(math.min(w, h) * 0.12)
    local steps = 8
    local s = math.max(1, math.ceil(band / steps))
    for i = 0, steps - 1 do -- bandes de plus en plus transparentes vers le centre
      local f = 1 - i / steps
      lg.setColor(0.9, 0.05, 0.02, a * f * f / 2)
      local d = i * s
      lg.rectangle("fill", d, d, w - 2 * d, s)
      lg.rectangle("fill", d, h - d - s, w - 2 * d, s)
      lg.rectangle("fill", d, d + s, s, h - 2 * d - 2 * s)
      lg.rectangle("fill", w - d - s, d + s, s, h - 2 * d - 2 * s)
    end
  end
  if self.escape and not self.dying and u.dust_haze then
    local k = self:urgency_level()
    lg.setColor(0.55, 0.42, 0.28, lerp(u.dust_haze[1], u.dust_haze[2], k))
    lg.rectangle("fill", 0, 0, w, h)
    for _, p in ipairs(self.dust_rain or {}) do
      local fade = 1 - p.y / p.life
      if p.pebble then lg.setColor(0.30, 0.24, 0.19, 0.9 * fade + 0.1)
      else lg.setColor(0.78, 0.68, 0.52, 0.45 * fade) end
      lg.rectangle("fill", math.floor(p.x), math.floor(p.y), p.size, p.size)
    end
  end
  if (self.red_flash or 0) > 0 then
    lg.setColor(1, 0.1, 0.05, u.flash[1] * math.min(1, self.red_flash / u.flash[2]))
    lg.rectangle("fill", 0, 0, w, h)
  end
  if (self.dust_flash or 0) > 0 then
    lg.setColor(0.85, 0.75, 0.6, 0.35 * self.dust_flash / 0.35)
    lg.rectangle("fill", 0, 0, w, h)
  end
  lg.pop()
end

-- Code d'une case sous le centre du joueur, et clé de sortie si c'en est une
function MovementTest:exit_under_player()
  local ts = self.map.tile_size
  local tx, ty = math.floor(self.player.x / ts), math.floor(self.player.y / ts)
  local code = self.map:get(tx, ty)
  if code == GridMap.ENTRANCE then return "entrance", "l'entrée" end
  if code == GridMap.EXIT then
    for i, ex in ipairs(self.temple.exits) do
      if ex.tx == tx and ex.ty == ty then return "e" .. i, "sortie " .. i end
    end
    return "e?", "sortie"
  end
  return nil
end

function MovementTest:handle_escape_events(events)
  for _, e in ipairs(events) do
    local t = e.type
    if t == "collapse_warn" and e.kind == "entrance" and self.escape.elapsed < 0.5 then
      -- rocher devant l'entrée dès l'alarme : annoncé par le message de l'éboulement lui-même
    elseif t == "collapse_warn" then
      self.camera:shake(ecfg.warn_shake, ecfg.warn_time)
      self.red_flash = ecfg.urgency.flash[2]
      self.hud:message("Ça gronde… le plafond va céder !")
    elseif t == "tile_changed" then
      self.renderer:tile_changed(e.tx, e.ty)
      self.renderer.tilemap:set_rubble(e.tx, e.ty)
      self.minimap:mark_dirty()
    elseif t == "collapse" then
      self.camera:shake(ecfg.collapse_shake[1], ecfg.collapse_shake[2])
      self.red_flash = ecfg.urgency.flash[2] * 2
      self.dust_flash = 0.35
      self.renderer:dust_burst(e.tiles)
      self.renderer:collapse_burst(e.tiles)
      if e.kind == "entrance" and self.temple.bonus then
        self.hud:message("Un rocher bouche l'entrée ! Je dois trouver la sortie !", true)
      elseif e.kind == "entrance" then
        self.hud:message(self.state:has_exit_key() and "Un rocher bouche l'entrée ! Je prends une porte de sortie !"
          or "Un rocher bouche l'entrée ! Il me faut la clé des sorties !", true)
      end
      if e.crushed then
        -- pris sous l'éboulement : un cœur (sauf dans le labyrinthe bonus, sans danger), et retour sur
        -- la dernière case sûre
        self.health.invulnerable = 0
        if not self.temple.bonus then self.health:hit(1) end
        local sx, sy = self.dangers.last_safe_x, self.dangers.last_safe_y
        if sx then
          self.player.x, self.player.y, self.player.prev_x, self.player.prev_y = sx, sy, sx, sy
        end
      end
    elseif t == "timeout" and self.temple.bonus then
      self:bonus_timeout()
      return
    elseif t == "timeout" then
      self:start_dying("timeout")
      return
    end
  end
end

-- Labyrinthe bonus : pièces ramassées pendant cette course retirées (temps écoulé ou abandon)
function MovementTest:bonus_lose_gold()
  local st = self.state
  st.progression.gold_total = self.escape_started_gold or st.progression.gold_total
  st.progress.gold_taken = {}
  st.gold_taken = {}
end

-- Labyrinthe bonus : le temps est écoulé avant la sortie. Pas de vie perdue, mais les pièces de cette
-- course sont perdues ; retour sur la carte, où le labyrinthe écroulé est grisé (17/12/2026).
function MovementTest:bonus_timeout()
  self:bonus_lose_gold()
  self.escape = nil
  self.renderer.escape = nil
  self.state.carrying = false
  if self.entry then
    session.profile:invalidate_suspend()
    session.profile:save()
  end
  self.hud:message_now("Trop tard ! Le labyrinthe s'écroule, je perds les pièces ramassées…", true)
  self.camera:shake(ecfg.collapse_shake[1], ecfg.collapse_shake[2])
  self.bonus_end = 3.0
  actions.reset()
end

-- Sortie atteinte pendant l'évasion : score, médaille, records, sauvegarde, écran de résultat
-- Sortie réussie : zoom « façon Neo Geo » sur le héros (20/12/2026, demande du développeur). Le jeu se
-- fige, le chat saute de joie, la vue grossit par paliers de gros pixels, puis un éclair blanc mène à
-- l'écran de score.
local EXIT_ZOOM = { duration = 1.25, max = 3.4, steps = 10, flash = 0.22 }
function MovementTest:start_exit_zoom(exit_key, exit_label)
  if self.exit_zoom then return end
  self.exit_zoom = { t = 0, key = exit_key, label = exit_label }
  self.player:celebrate()
  sfx.play("found")
  if self.controls then self.controls:cancel_all() end
end

-- Facteur de zoom courant (1 = normal) : accélère, par paliers comme le matériel d'époque
function MovementTest:exit_zoom_factor()
  local z = self.exit_zoom
  if not z then return 1 end
  local e = math.min(1, z.t / EXIT_ZOOM.duration)
  e = math.floor(e * EXIT_ZOOM.steps + 0.5) / EXIT_ZOOM.steps
  return 1 + (EXIT_ZOOM.max - 1) * e * e
end

function MovementTest:escape_success(exit_key, exit_label)
  local st, t = self.state, self.temple
  local escape_time = self.escape.elapsed
  local gold_total, gold_taken = 0, 0
  for i, g in ipairs(t.gold) do
    gold_total = gold_total + (g.value or 1)
    if st.gold_taken[i] then gold_taken = gold_taken + (g.value or 1) end
  end
  local secrets_found = #st.progress.secrets_found
  local relics_taken = #st.progress.relics_taken
  local result = scoring.compute({
    time_left = self.escape:time_left(), countdown = self.escape.countdown,
    gold_taken = gold_taken, gold_total = gold_total,
    secrets_found = secrets_found, secrets_total = #t.secrets,
    relics_taken = relics_taken, relics_total = #t.relics,
    hearts = self.health.hearts, max_hearts = self.health.max,
  })
  st:commit_run_relics()
  local results = self.entry and self.entry.results or self.local_results or {}
  local first = not st.artifact_taken
  local beaten = scoring.update_records(results, result, escape_time, exit_key)
  if self.entry then
    self.entry.results = results
    self.entry.progress.artifact_taken = true
    local prog = session.profile.data.progression
    prog.stats = prog.stats or {}
    prog.stats.escapes = (prog.stats.escapes or 0) + 1
    session.profile:store_explored(self.entry, self.explored, self.map.w)
    session.profile:invalidate_suspend()
    session.profile:save()
  else
    self.local_results = results
  end
  local o = self.options
  local data = {
    score = result.score, medal = result.medal, points = result.points,
    escape_time = escape_time, countdown = self.escape.countdown, exit_label = exit_label,
    gold = { gold_taken, gold_total }, secrets = { secrets_found, #t.secrets },
    relics = { relics_taken, #t.relics }, hearts = { self.health.hearts, self.health.max },
    beaten = first and {} or beaten, first_escape = first,
    bonus = t.bonus, -- labyrinthe bonus : écran « trésor récupéré » (16/12/2026)
    artifact_image = self.artifact_def and self.artifact_def.image, -- artefact de ce temple
  }
  -- Étagère des artefacts rapportés (17/12/2026) : celui de ce temple vient s'y poser à sa 1re évasion
  if self.entry and not t.bonus then
    data.shelf = require("src.progression.artifact_shelf").collected(session.profile.data.temples,
      require("src.world.world_map").node_def)
    if first then -- { étage, place } de l'artefact qui vient d'être rapporté
      for fi, fl in ipairs(data.shelf) do
        for i, a in ipairs(fl.items) do if a.key == self.entry.key then data.shelf_new = { fi, i } end end
      end
    end
  end
  local exit_index = tonumber(tostring(exit_key):match("^e(%d+)$"))
  local back = o.on_exit and function() o.on_exit({ exit = exit_index, escaped = true }) end or function()
    scenes.switch(MovementTest.new({ temple = o.temple, entry = o.entry, exit_label = o.exit_label }))
  end
  scenes.switch(require("src.scenes.result").new(data, back))
end

function MovementTest:finish_dying()
  local d = self.dying
  if d.lives_left <= 0 and self.on_exit then
    self.on_exit({ lost = true }) -- retour sur la carte : le temple est à refaire
    return
  end
  if d.respawn then
    -- Évasion : le chat se relève sur la dernière case sûre, pattes pleines, chrono qui continue
    self.dying = nil
    self.health = Health.new()
    self.health.invulnerable = dcfg.health.invulnerable * 2
    self.renderer.health = self.health
    local sx, sy = self.dangers.last_safe_x or self.player.x, self.dangers.last_safe_y or self.player.y
    self.player.x, self.player.y, self.player.prev_x, self.player.prev_y = sx, sy, sx, sy
    self.player.vx, self.player.vy = 0, 0
    self.caught = 0
    actions.reset()
    self.hud:message("Je me relève… l'idole est toujours avec moi. Vite !", true)
    self.save_soon = true
    return
  end
  -- Nouvelle visite depuis l'entrée : cases explorées et secrets conservés, dangers remis à zéro ;
  -- clés ramassées, coffres de clés ouverts et portes ouvertes conservés (06/12/2026)
  local o = self.options
  local carry
  if self.state then
    local v = self.state:visit_snapshot()
    carry = { keys = v.keys, levers = v.levers, doors = v.doors, key_chests = v.key_chests,
              plates = {}, relics = {}, vault_timers = {} }
  end
  scenes.switch(MovementTest.new({ temple = o.temple, entry = o.entry, on_exit = o.on_exit,
                                   exit_label = o.exit_label, carry_visit = carry }))
end

function MovementTest:fixed_update(step)
  local p = self.player
  if self.dying then
    self.dying.timer = self.dying.timer - step
    -- 22/12/2026 : le « non ! » au moment où le cœur perdu s'envole et s'efface sur l'écran « une vie
    -- perdue » (0,45 s après son apparition, comme Hud:draw_death)
    if not self.dying.heart_sound and dcfg.death.duration - self.dying.timer >= 0.45 then
      self.dying.heart_sound = true
      sfx.play("heart_lost")
    end
    if self.dying.timer <= 0 then self:finish_dying() end
    return
  end
  if self.exit_zoom then -- zoom de sortie : le temple est figé, seul le saut de joie continue
    local z = self.exit_zoom
    z.t = z.t + step
    p:update(step, 0, 0, self.map)
    if z.t >= EXIT_ZOOM.duration then self:escape_success(z.key, z.label) end
    return
  end
  -- Pris dans un piège à loup : pas de déplacement pendant quelques instants
  if (self.caught or 0) > 0 then
    self.caught = self.caught - step
    p:update(step, 0, 0, self.map)
  else
    p:update(step, actions.move_x(), actions.move_y(), self.map)
  end

  local st = self.state
  if st then
    st:update(p.x, p.y, p.hw, p.hh, p.facing)
    -- Pas d'interaction pendant le saut de joie (le joueur garde la main juste après)
    if actions.consume("interact") and p:jump_progress() == 0 then
      st:interact(p.x, p.y, p.facing)
      self.last_action, self.last_action_time = "Interaction", clock.real_time
    end
    -- Minuteur des salles au trésor : temps du temple (le sablier le ralentit)
    st:tick(step * self.items:time_scale())
    self:handle_events(st:take_events())

    -- Accessoires
    for i = 1, 3 do
      if actions.consume("item_" .. i) then self:use_item(i) end
    end
    -- Dangers : temps du temple ralenti par le sablier ; le chat et son poison ne le sont pas
    local scale = self.items:time_scale()
    self.dangers:update(step * scale * (self.escape and ecfg.trap_speedup or 1), p, self.health)
    self.health:update(step)
    self.items:update(step)
    self:update_magic_map(step) -- carte magique du marché (23/12/2026)
    self:handle_danger_events(self.dangers:take_events())
    self:handle_danger_events(self.health:take_events())
    if self.escape and not self.dying then
      local cscale = ecfg.hourglass_slows_countdown and scale or 1 -- D03
      self.escape:update(step * cscale, p)
      self:handle_escape_events(self.escape:take_events())
    end
    if self.health:dead() and not self.dying then self:start_dying() end
    if self.dying then return end

    -- Sorties : pendant l'évasion, victoire ; dans un temple déjà réussi, départ libre (D07), aussi
    -- par l'entrée (19/12/2026), une fois que le chat s'en est éloigné (il y apparaît en arrivant)
    local exit_key, exit_label = self:exit_under_player()
    if not self.left_entrance and self.temple and self.temple.entrance then
      local ts = self.map.tile_size
      local ex, ey = (self.temple.entrance.tx + 0.5) * ts, (self.temple.entrance.ty + 0.5) * ts
      if (p.x - ex) ^ 2 + (p.y - ey) ^ 2 > (2 * ts) ^ 2 then self.left_entrance = true end
    end
    if exit_key and self.pyramid then
      -- pyramide (23/12/2026) : derrière la porte à patte, fin de l'Égypte ; l'entrée reste libre
      if exit_key ~= "entrance" and self.pyramid.saved.door_open then
        self:persist_now()
        if self.on_exit then self.on_exit({ escaped = true, pyramid = true }) end
        return
      elseif exit_key == "entrance" and self.left_entrance then
        self:persist_now()
        if self.on_exit then self.on_exit({}) end
        return
      end
    end
    if exit_key and self.escape then
      self:start_exit_zoom(exit_key, exit_label) -- zoom « Neo Geo » puis écran de score (20/12/2026)
      return
    elseif exit_key and st.artifact_taken and (exit_key ~= "entrance" or self.left_entrance) then
      self.hud:message("Je quitte le temple.")
      self:persist_now()
      if self.on_exit then self.on_exit({ exit = tonumber(tostring(exit_key):match("^e(%d+)$")) }) end
      return
    end

    -- Temple déjà réussi : le chat rappelle qu'il peut ressortir par où il est entré (19/12/2026)
    if not self.done_hint and st.artifact_taken and not self.escape and not self.temple.bonus then
      self.done_hint = true
      self.hud:message("Temple déjà réussi : je peux ressortir par l'entrée.", true)
    end

    -- D13 : message d'aide la première fois que le chat approche de l'artefact
    if not self.artifact_hint and not self.escape and not st.artifact_taken and not self.temple.bonus
        and not self.temple.pyramid then
      local tr, ts = self.temple.treasure, self.map.tile_size
      local dx, dy = (tr.tx + 0.5) * ts - p.x, (tr.ty + 0.5) * ts - p.y
      local r = ecfg.hint_tiles * ts
      if dx * dx + dy * dy < r * r then
        self.artifact_hint = true
        self.hud:message("L'artefact ! Si je le prends, le temple va s'effondrer…", true)
      end
    end
  end

  for action, name in pairs(ACTION_NAMES) do -- chaque action est indépendante : ordre sans effet
    if actions.consume(action) then
      -- Les accessoires arrivent en Mission 07
      self.last_action = name
      self.last_action_time = clock.real_time
    end
  end

  if self.explored then self:mark_explored() end
end

function MovementTest:use_item(i)
  local result, name = self.items:use(i, self.health)
  local label = ITEM_NAMES[name] or "?"
  local hud = self.hud
  if result == "used" then
    if name == "hourglass" then hud:message("Le temps ralentit autour de moi…")
    elseif name == "torch" then hud:message("J'allume ma torche.")
    else
      hud:message("Ouf, le poison est soigné !")
      sfx.play("antidote") -- le chat boit l'antidote (23/12/2026)
    end
    self.save_soon = true
  elseif result == "empty" then hud:message("Je n'ai plus de " .. label:lower() .. "…")
  elseif result == "useless" then hud:message("Je ne suis pas empoisonné.")
  elseif result == "active" then hud:message(label .. " : j'en profite déjà !") end
  self.last_action, self.last_action_time = label, clock.real_time
end

-- Brève expression du portrait (touché, content), puis retour à la tête liée aux vies
function MovementTest:react(name)
  if dcfg.portraits.reactions and name then
    self.reaction = { name = name, timer = dcfg.portraits.reaction_time }
  end
end

function MovementTest:handle_danger_events(events)
  for _, e in ipairs(events) do
    local t = e.type
    if t == "hurt" or t == "poison_tick" then
      self.camera:shake(2, 0.2)
      self.hurt_flash = 0.25
      self:react(dcfg.portraits.hurt)
      sfx.play("hurt") -- « oof » à chaque cœur perdu (14/12/2026, son changé le 20/12/2026)
      haptics.pulse("hit") -- vibration du téléphone (24/12/2026)
    elseif t == "poisoned" then
      self.hud:message(self.controls.visible and "Je suis empoisonné ! Vite, un antidote !"
        or "Je suis empoisonné ! Vite, un antidote (touche P) !", true)
    elseif t == "cured" then
      -- message déjà donné par l'accessoire
    elseif t == "spikes_up" or t == "bear_snap" then
      -- pics qui sortent du sol, piège à loup qui se referme (06/12/2026) ; un seul son à la fois
      local now = love.timer.getTime()
      if now - (self.spike_sound_at or -1) > 0.08 then
        sfx.play("spikes")
        self.spike_sound_at = now
      end
    elseif t == "snake_charge" then
      sfx.play("snake") -- un serpent se met en mouvement (06/12/2026)
    elseif t == "flames_up" then
      -- les flammes jaillissent de leur bouche (20/12/2026) ; un seul son pour plusieurs bouches à la fois
      local now = love.timer.getTime()
      if now - (self.flame_sound_at or -1) > 0.15 then
        sfx.play("flames")
        self.flame_sound_at = now
      end
    elseif t == "piranha_jump" then
      sfx.play("plop") -- un piranha bondit hors de l'eau (19/12/2026)
    elseif t == "caught" then
      -- pris dans un piège à loup : immobilisé un instant sur le piège
      self.caught = e.duration
      self.player.x, self.player.y, self.player.prev_x, self.player.prev_y = e.x, e.y, e.x, e.y
      self.player.vx, self.player.vy = 0, 0
      self.camera:shake(3, 0.25)
      self.hud:message("Clac ! Je suis pris au piège !")
    elseif t == "piranha_blocked" then
      if not self.piranha_told then -- une fois par visite
        self.piranha_told = true
        self.hud:message(self:garment_blocked("piranha"))
      end
    elseif t == "flame_blocked" then
      if not self.flame_told then -- une fois par visite
        self.flame_told = true
        self.hud:message(self:garment_blocked("flame"))
      end
    elseif t == "snake_blocked" then
      if not self.snake_told then -- une fois par visite
        self.snake_told = true
        self.hud:message(self:garment_blocked("snake"))
      end
    elseif t == "skeleton_blocked" then
      if not self.skeleton_block_told then -- une fois par visite (17/12/2026)
        self.skeleton_block_told = true
        self.hud:message(self:garment_blocked("skeleton"))
      end
    elseif t == "spikes_blocked" then
      if not self.spikes_told then -- une fois par visite (17/12/2026)
        self.spikes_told = true
        self.hud:message(self:garment_blocked("spikes"))
      end
    elseif t == "scorpion_venom_blocked" then
      if not self.venom_told then -- une fois par visite
        self.venom_told = true
        self.hud:message(self:garment_blocked("scorpion_poison"))
      end
    elseif t == "spider_leap" then
      if not self.spider_told then -- une fois par visite (18/12/2026)
        self.spider_told = true
        self.hud:message("Une araignée ! Elle me saute dessus !")
      end
    elseif t == "skeleton_chase" then
      if not self.skeleton_told then -- une fois par visite (17/12/2026)
        self.skeleton_told = true
        self.hud:message("Un squelette ! Il me fonce dessus !")
      end
    elseif t == "mummy_chase" then
      if not self.mummy_told then -- une fois par visite (21/12/2026)
        self.mummy_told = true
        self.hud:message("Une momie ! Elle se réveille et me poursuit !")
      end
    elseif t == "creature_hit" and e.kind == "mummy" then
      if not self.mummy_hit_told then
        self.mummy_hit_told = true
        self.hud:message("Aïe ! Quelle poigne ! Je file pendant qu'elle est sonnée !")
      end
    elseif t == "creature_hit" and e.kind == "skeleton" then
      if not self.skeleton_hit_told then
        self.skeleton_hit_told = true
        self.hud:message("Aïe ! Il frappe fort ! Je file pendant qu'il est sonné !")
      end
    elseif t == "creature_hit" and e.kind == "piranha" then
      self.hud:message("Aïe ! Un piranha ! Je sors vite de l'eau !")
    elseif t == "fell" then
      if e.x then
        self.player.x, self.player.y = e.x, e.y
        self.player.prev_x, self.player.prev_y = e.x, e.y
        self.player.vx, self.player.vy = 0, 0
      end
      self.hud:message("Le sol s'effondre sous mes pattes !")
    elseif t == "tile_changed" then
      self.renderer:tile_changed(e.tx, e.ty)
      if self.minimap then self.minimap:mark_dirty() end
    end
  end
end

-- Événements de l'état du temple → messages, saut de joie, secousse, sauvegarde
function MovementTest:handle_events(events)
  local hud, cam = self.hud, self.camera
  for _, e in ipairs(events) do
    local t = e.type
    if t == "tile_changed" then
      self.renderer:tile_changed(e.tx, e.ty)
      self.minimap:mark_dirty()
    elseif t == "gold" then
      self.gold_dirty = true
      sfx.play("coin") -- son de pièce (06/12/2026)
    elseif t == "key" then
      self.player:celebrate()
      self:react(dcfg.portraits.joy)
      hud:message(e.exit and "Et hop !" or "J'ai pris la clé !")
      sfx.play("key") -- son de clé (06/12/2026)
      self.save_soon = true
    elseif t == "door_unlocked" then
      haptics.pulse("door")
      hud:message(e.exit and "J'ouvre avec la clé !" or "J'ouvre la porte avec la clé spéciale !")
      cam:shake(icfg.lever_shake[1], icfg.lever_shake[2])
      self.save_soon = true
    elseif t == "lever" then
      cam:shake(icfg.lever_shake[1], icfg.lever_shake[2])
      hud:message(e.opened > 0 and "J'entends un mécanisme s'ouvrir au loin…" or "Clac !")
      self.save_soon = true
    elseif t == "artifact" then
      if not self.escape then
        sfx.play("artifact") -- cri de joie (14/12/2026)
        self:start_escape(0)
      end
    elseif t == "plate" then
      cam:shake(icfg.lever_shake[1], icfg.lever_shake[2])
      hud:message(e.opened > 0 and "Clic ! J'entends des pics se baisser…" or "Quelque chose a bougé !")
      self.save_soon = true
    elseif t == "trap_closed" then
      cam:shake(icfg.lever_shake[1] + 1, icfg.lever_shake[2])
      hud:message("Clac ! Des pics surgissent derrière moi !")
      sfx.play("spikes")
      self.save_soon = true
    elseif t == "plate_click" then
      hud:message("Quelque chose a bougé !")
      self.save_soon = true
    elseif t == "vault_open" then
      haptics.pulse("door")
      cam:shake(icfg.secret_shake[1] + 1, 0.35)
      self.renderer:dust_burst({ { e.tx, e.ty } })
      hud:message("Un passage s'ouvre ! Vite, avant que les pièces disparaissent !", true)
      sfx.play("secret_open") -- explosion 8 bits (14/12/2026)
      self.save_soon = true
    elseif t == "vault_vanish" then
      self.renderer:coin_vanish(e.tiles)
      if e.lost > 0 then
        hud:message(string.format("Trop tard… j'ai raté %d pièce%s !", e.lost, e.lost > 1 and "s" or ""))
      end
      self.save_soon = true
    elseif t == "all_gold" then
      self.player:celebrate()
      self:react(dcfg.portraits.joy)
      hud:message("J'ai trouvé toutes les pièces du temple !")
      self.save_soon = true
    elseif t == "key_chest_open" then
      self.renderer:key_chest_opened(e.lock)
      local l = self.temple.locks[e.index]
      hud:message(l and l.exit and "Une clé pour sortir !"
        or "Une clé spéciale sort du coffre !", l and l.exit)
      sfx.play("found") -- trouvaille magique (06/12/2026)
      self.save_soon = true
    elseif t == "fragment_out" then
      self.hud:message("Une carte sort du coffre !")
      sfx.play("found")
    elseif t == "garment_out" then
      self.renderer:garment_out()
      self.hud:message(e.garment.out, true)
      sfx.play("found")
    elseif t == "garment" then
      self.player:celebrate()
      self:react(dcfg.portraits.joy)
      if self.renderer.character then self.renderer.character:set_garments(require("src.progression.garments").worn(self.state.progression.garments, self.world_id)) end
      self:apply_garment_protections()
      self:apply_full_light()
      self.hud:message(e.garment.worn, true)
      self.save_soon = true
    elseif t == "fragment" then
      self.player:celebrate()
      self:react(dcfg.portraits.joy)
      self.hud:message(string.format("Un fragment de carte ! J'en ai %d sur 5.", e.count), true)
      sfx.play("map_fragment") -- froissement de papier (22/12/2026)
      self.save_soon = true
    elseif t == "chest" then
      self.renderer:chest_opened(e.chest)
      sfx.play("chest_open") -- grincement du couvercle (23/12/2026), quel que soit le contenu
      if e.value > 0 then
        hud:message(string.format("%d pièces d'or dans ce coffre !", e.value))
        sfx.play("coin")
      end
      self.save_soon = true
    elseif t == "relic" then
      self.renderer:chest_opened(e.chest)
      sfx.play("chest_open")
      self.player:celebrate()
      self:react(dcfg.portraits.joy)
      hud:message("Une relique ! Quelle trouvaille !")
      self.save_soon = true
    elseif t == "secret" then
      cam:shake(icfg.secret_shake[1], icfg.secret_shake[2])
      hud:message(string.format("Un passage secret ! (%d/%d)", e.found, e.total), true)
      self.save_soon = true
    elseif t == "exit" then
      hud:message(string.format("J'ai découvert une sortie ! (%d/%d)", e.found, e.total), true)
      self.minimap:mark_dirty()
      self.save_soon = true
    elseif t == "door_locked" or t == "door_bump" then
      local hints = { lever = "Un levier doit l'ouvrir quelque part…", plate = "Une dalle doit baisser ces pics quelque part…",
                      exit = "Une porte fermée pour l'instant." }
      hud:message(hints[e.kind] or "Il me manque la clé de cette pièce !", e.kind == "key" or e.kind == "exit")
      -- porte à clé sans la clé : son « bloqué » (19/12/2026), pas deux fois de suite trop vite
      if e.kind == "key" or e.kind == "exit" then
        local now = love.timer.getTime()
        if now - (self.blocked_sound_at or -1) > 0.5 then
          sfx.play("door_blocked")
          self.blocked_sound_at = now
        end
      end
    elseif t == "nothing" then
      hud:message("Rien de caché ici.")
    end
  end
end

-- Cases découvertes autour du joueur (brouillard de la future mini-carte, persistant)
-- Son de mystère quand le chat entre dans la salle de l'idole (06/12/2026) ; pas pendant l'évasion
function MovementTest:check_idol_room(cx, cy)
  local t = self.temple
  local room = t and t.treasure_room and t.rooms and t.rooms[t.treasure_room]
  if not room then return end
  local inside = cx >= room.x and cx < room.x + room.w and cy >= room.y and cy < room.y + room.h
  if inside and not self.in_idol_room and not self.escape and not t.bonus and not t.pyramid then sfx.play("idol_room") end
  self.in_idol_room = inside
end

function MovementTest:mark_explored()
  local ts, w, h = self.map.tile_size, self.map.w, self.map.h
  local cx, cy = math.floor(self.player.x / ts), math.floor(self.player.y / ts)
  if cx == self.last_explored_x and cy == self.last_explored_y then return end
  self.last_explored_x, self.last_explored_y = cx, cy
  self:check_idol_room(cx, cy)
  -- 06/12/2026 : seulement ce que le chat voit (ligne de vue arrêtée par les murs, qui eux se découvrent)
  local r = (icfg.fog and icfg.fog.reveal_tiles) or EXPLORE_RADIUS
  local map = self.map
  local function visible_from(x1, y1)
    local x, y = cx, cy
    local dx, dy = math.abs(x1 - cx), -math.abs(y1 - cy)
    local sx, sy = cx < x1 and 1 or -1, cy < y1 and 1 or -1
    local err = dx + dy
    while not (x == x1 and y == y1) do
      if not (x == cx and y == cy) and map:blocks_sight(x, y) then return false end
      local e2 = 2 * err
      if e2 >= dy then err = err + dy; x = x + sx end
      if e2 <= dx then err = err + dx; y = y + sy end
    end
    return true
  end
  for dy = -r, r do
    for dx = -r, r do
      local x, y = cx + dx, cy + dy
      if dx * dx + dy * dy <= r * r + 1 and x >= 0 and y >= 0 and x < w and y < h then
        local i = y * w + x + 1
        if not self.explored[i] and visible_from(x, y) then
          self.explored[i] = true
          self.explored_count = self.explored_count + 1
          self.renderer:reveal(i)
          if self.minimap then self.minimap:mark_dirty() end
        end
      end
    end
  end
end

-- Sauvegarde : cases explorées + partie (A/B) + instantané de reprise. Sans effet hors mode monde.
function MovementTest:persist_now()
  if not self.entry then return end
  local profile = session.profile
  profile:store_explored(self.entry, self.explored, self.map.w)
  local ok, err = profile:save()
  local p = self.player
  profile:write_suspend({ temple_key = self.entry.key, phase = self.escape and "escape" or "exploration",
                          escape = self.escape and { elapsed = self.escape.elapsed } or nil,
                          player = { x = p.x, y = p.y, facing = p.facing },
                          visit = self.state and self.state:visit_snapshot() or nil,
                          run = self.health and { health = self.health:snapshot(), items = self.items:snapshot() } or nil })
  self.save_soon, self.gold_dirty = false, false
  self.save_timer = SAVE_INTERVAL
  if ok then
    self.last_save_time = love.timer.getTime()
  else
    log.warn("Sauvegarde impossible : %s", tostring(err))
  end
end

function MovementTest:update(dt)
  -- 20/12/2026 : l'artefact pris, la musique s'arrête (fondu) ; seul reste le son de l'éboulement, pour le
  -- stress. Les bruitages continuent.
  if self.music_track and not self.escape then music.want(self.music_track) end
  if self.escape then music.want_ambience("collapse") end -- tout le long de l'éboulement (19/12/2026)
  self:update_footsteps()
  self:update_squirrel()
  if self.pyramid and not self.dying then
    self.pyramid:update(dt, self.player.x, self.player.y)
    self:handle_pyramid_events(self.pyramid:take_events())
  end
  if self.sarcophagus and not self.dying and self.sarcophagus:update(dt, self.player.x, self.player.y) == "wake" then
    self:react(dcfg.portraits.joy)
    self.hud:message("Le sarcophage s'ouvre… Une momie qui fait le V de la victoire ! Trop drôle !", true)
  end
  if self.runaway and self.state and not self.dying then
    local st = self.state
    local ev = self.runaway:update(dt, self.player.x, self.player.y, st.secrets_found[self.runaway.secret])
    if ev == "seen" or ev == "slip" then
      sfx.play("runaway_steps") -- petits pas rapides qui s'éloignent (23/12/2026)
    end
    if ev == "seen" then
      self:react(dcfg.portraits.joy)
      self.hud:message("Un coffre… avec des jambes ?! Hé, reviens ici !", true)
    elseif ev == "slip" and not self.runaway_slip_told then
      self.runaway_slip_told = true -- une fois par visite
      self.hud:message("Raté ! Il m'a filé entre les pattes !")
    end
  end
  self.renderer:update(dt)
  self.camera:update(dt)
  if self.hud then self.hud:update(dt) end
  if self.hurt_flash then self.hurt_flash = math.max(0, self.hurt_flash - dt) end
  if self.alarm_flash then self.alarm_flash = math.max(0, self.alarm_flash - dt) end
  if self.red_flash then self.red_flash = math.max(0, self.red_flash - dt) end
  if self.dust_flash then self.dust_flash = math.max(0, self.dust_flash - dt) end
  self:update_urgency(dt)
  if self.bonus_end then
    -- labyrinthe bonus raté : le temps de lire la bulle, puis retour sur la carte, où il est grisé
    -- (visualiseur, hors partie : nouvel essai)
    self.bonus_end = self.bonus_end - dt
    if self.bonus_end <= 0 then
      self.bonus_end = nil
      local o = self.options
      if self.on_exit then self.on_exit({})
      else scenes.switch(MovementTest.new({ temple = o.temple, exit_label = o.exit_label })) end
    end
    return
  end
  if self.reaction then
    self.reaction.timer = self.reaction.timer - dt
    if self.reaction.timer <= 0 then self.reaction = nil end
  end
  if self.minimap then self.minimap:update(dt, self.explored) end
  if self.entry then
    self.save_timer = self.save_timer - dt
    -- Événement important (clé, coffre, secret, sortie…) : sauvegarde immédiate
    if self.save_timer <= 0 or self.save_soon then self:persist_now() end
  end
  if actions.consume("pause") and not self.dying then
    self:open_pause()
  end
end

function MovementTest:keypressed(key)
  if key == "f4" then
    self.controls:set_visible(not self.controls.visible)
  elseif (key == "m" or key == "tab") and self.minimap then
    self.minimap:toggle()
  end
end

function MovementTest:pointer_pressed(id, x, y)
  -- Appui sur la mini-carte : agrandir / réduire (le doigt n'est pas transmis aux commandes)
  if self.minimap and self.minimap:contains(x, y) then
    self.minimap:toggle()
    return
  end
  self.controls:pointer_pressed(id, x, y)
end
function MovementTest:pointer_moved(id, x, y) self.controls:pointer_moved(id, x, y) end
function MovementTest:pointer_released(id, x, y) self.controls:pointer_released(id, x, y) end
function MovementTest:pointer_cancel_all()
  self.controls:cancel_all()
  keyboard.reset()
  actions.reset()
end

-- Dessin -------------------------------------------------------------------

function MovementTest:draw_panel()
  local now = love.timer.getTime()
  if now >= self.panel_timer then
    self.panel_timer = now + 0.1
    local p = self.player
    local since = self.last_action and string.format("%s (il y a %.1f s)", self.last_action,
      clock.real_time - self.last_action_time) or "aucune"
    self.panel_text = string.format(
      "Entrée : x=%+.2f y=%+.2f |%.2f|\nVitesse : %.0f px/s  Direction : %s%s\nDernière action : %s\nDoigts captés : %d%s",
      actions.move_x(), actions.move_y(),
      math.sqrt(actions.move_x() ^ 2 + actions.move_y() ^ 2),
      p:speed(), p:direction_name(),
      (p.blocked_x or p.blocked_y) and "  [contre un mur]" or "",
      since, self.controls.router:capture_count(),
      self.controls.visible and "" or "\nF4 : afficher les commandes tactiles (souris)")
    if self.entry then
      local ago = self.last_save_time and string.format("il y a %.0f s", now - self.last_save_time) or "pas encore"
      self.panel_text = self.panel_text .. string.format("\nExploré : %d cases — sauvegarde : %s",
        self.explored_count, ago)
    end
  end
  local lg = love.graphics
  local font = text.get("small")
  local safe = display.safe
  local pad = math.floor(display.mm(1.5))
  local top = (self.hud and self.hud.portrait_bottom > 0) and self.hud.portrait_bottom or safe.y
  local w = math.floor(math.min(safe.w * 0.5, font:getWidth("Doigts captés : 0 F4 : afficher les commandes tactiles") + pad * 2))
  local _, lines = font:getWrap(self.panel_text, w - pad * 2)
  lg.push("all")
  lg.origin()
  lg.setFont(font)
  lg.setColor(0, 0, 0, 0.55)
  lg.rectangle("fill", math.floor(safe.x + pad), math.floor(top + pad), w, #lines * font:getHeight() + pad * 2)
  lg.setColor(1, 1, 1, 1)
  lg.printf(self.panel_text, math.floor(safe.x + pad * 2), math.floor(top + pad * 2), w - pad * 2)
  lg.pop()
end

-- Bruit de pas (17/12/2026) : uniquement quand le héros se déplace vraiment (contre un mur, à l'arrêt,
-- mort ou pendant la fin du labyrinthe bonus : silence) ; plus rapide quand il va plus vite
function MovementTest:update_footsteps()
  local p = self.player
  local moved = p and not self.dying and not self.bonus_end
    and math.abs(p.x - p.prev_x) + math.abs(p.y - p.prev_y) > 0.01
  local pitch = 1
  if moved then
    local max = require("data.player").max_speed or p:speed()
    local f = max > 0 and math.min(1, p:speed() / max) or 1
    pitch = 0.85 + 0.3 * f
  end
  sfx.loop("footsteps", moved, pitch)
  self:update_skeleton_bones()
end

-- Événements de la pyramide (23/12/2026) : sons, répliques du chat, mur qui s'écroule, porte
function MovementTest:handle_pyramid_events(events)
  local hud = self.hud
  for _, e in ipairs(events) do
    local t = e.type
    if t == "lever_down" then
      sfx.play("secret_open")
    elseif t == "lever_wrong" then
      sfx.play("door_blocked")
      self.camera:shake(2, 0.25)
      hud:message(self.pyramid_wrong_told and "Raté… tous les leviers remontent !"
        or "Clac ! Tous les leviers remontent… Ce n'était pas le bon ordre !")
      self.pyramid_wrong_told = true
    elseif t == "solved" then
      sfx.play("found")
      self:react(dcfg.portraits.joy)
      hud:message("Les quatre leviers brillent ! Le coffre, en haut de l'escalier, doit être ouvert !", true)
      self.save_soon = true
    elseif t == "chest_locked" then
      sfx.play("door_blocked")
      hud:message("Le coffre est verrouillé… Ces quatre leviers doivent servir à quelque chose.", true)
    elseif t == "chest_open" then
      sfx.play("chest_open")
      self.save_soon = true
    elseif t == "scepter_out" then
      hud:message("Le sceptre patte de chat !", true)
    elseif t == "scepter_taken" then
      sfx.play("scepter_fanfare")
      self.player:celebrate()
      self:react(dcfg.portraits.joy)
      self.renderer:set_hold_scepter(true)
      hud:message("Le sceptre patte de chat est à moi ! Je ne le quitterai plus !", true)
      self.save_soon = true
    elseif t == "wall_break" then
      sfx.play("secret_open")
      self.camera:shake(ecfg.collapse_shake[1], ecfg.collapse_shake[2])
      self.dust_flash = 0.35
      self.renderer:dust_burst(e.tiles)
      for _, c in ipairs(e.tiles) do self.renderer:tile_changed(c[1], c[2]) end
      self:apply_full_light()
      if self.minimap then self.minimap:mark_dirty() end
      hud:message("Le mur s'écroule ! Derrière… une grande porte avec une patte de chat !", true)
      self.save_soon = true
    elseif t == "door_locked" then
      sfx.play("door_blocked")
      hud:message("Une patte de chat est gravée sur la porte… Il faut quelque chose pour l'ouvrir.", true)
    elseif t == "door_open" then
      haptics.pulse("big")
      sfx.play("secret_open")
      for _, c in ipairs(e.tiles) do self.renderer:tile_changed(c[1], c[2]) end
      if self.minimap then self.minimap:mark_dirty() end
      hud:message("Le sceptre brille… La grande porte s'ouvre !", true)
      self.save_soon = true
    end
  end
end

-- L'écureuil qui danse (22/12/2026) : le chat le salue la première fois qu'il arrive près de lui, salle
-- au trésor ouverte (une seule fois par temple, gardé dans la partie)
-- Son de l'écureuil (23/12/2026) : il danse sans arrêt ; son petit air rigolo (5,75 s) revient toutes les
-- 9 s tant que le chat est à moins de 6 cases, salle au trésor ouverte, plus faible de loin.
local SQUIRREL_SOUND = { hear_tiles = 6, every = 9, min_gain = 0.3 }
function MovementTest:update_squirrel()
  local sq, p, st = self.squirrel, self.player, self.state
  if not (sq and p and st) or self.dying then return end
  if not (st.vaults_opened and st.vaults_opened[sq.vault]) then return end
  local ts = self.map.tile_size
  local dx, dy = (sq.tx + 0.5) * ts - p.x, (sq.ty + 0.5) * ts - p.y
  local d = math.sqrt(dx * dx + dy * dy)
  local hear = SQUIRREL_SOUND.hear_tiles * ts
  local now = love.timer.getTime()
  if d < hear and not self.bonus_end and now >= (self.squirrel_sound_next or 0) then
    sfx.play("squirrel", math.max(SQUIRREL_SOUND.min_gain, 1 - d / hear))
    self.squirrel_sound_next = now + SQUIRREL_SOUND.every
  end
  if st.progress.squirrel_met then return end
  if dx * dx + dy * dy <= (2.5 * ts) ^ 2 then
    st.progress.squirrel_met = true
    self:react(dcfg.portraits.joy)
    self.hud:message("Un écureuil qui danse ! Il a le rythme dans la peau !", true)
    self.save_soon = true
  end
end

-- Cliquetis d'os des squelettes qui marchent (22/12/2026, demande du développeur) : près du chat
-- seulement (6 cases), plus faible de loin ; un cliquetis toutes les 0,9 s en marchant, toutes les
-- 0,5 s en poursuite ; silence quand il est étourdi. Jamais deux cliquetis à moins de 0,25 s d'écart
-- (plusieurs squelettes à la fois).
local BONES = { hear_tiles = 6, walk = 0.9, chase = 0.5, gap = 0.25, min_gain = 0.25 }
function MovementTest:update_skeleton_bones()
  local p = self.player
  if not (p and self.dangers and self.dangers.creatures) or self.dying or self.bonus_end then return end
  local now = love.timer.getTime()
  self.bone_next = self.bone_next or setmetatable({}, { __mode = "k" })
  local hear = BONES.hear_tiles * self.map.tile_size
  for _, cr in ipairs(self.dangers.creatures) do
    if cr.kind == "skeleton" and cr.state ~= "dizzy" then
      local dx, dy = cr.x - p.x, cr.y - p.y
      local d = math.sqrt(dx * dx + dy * dy)
      if d < hear then
        local due = self.bone_next[cr]
        if not due then
          -- squelettes décalés entre eux
          self.bone_next[cr] = now + math.random() * (cr.state == "chase" and BONES.chase or BONES.walk)
        elseif now >= due and now - (self.bone_sound_at or -1) >= BONES.gap then
          sfx.play("skeleton_bones", math.max(BONES.min_gain, 1 - d / hear))
          self.bone_sound_at = now
          self.bone_next[cr] = now + (cr.state == "chase" and BONES.chase or BONES.walk)
        end
      else
        self.bone_next[cr] = nil
      end
    end
  end
end

function MovementTest:exit()
  sfx.stop_loops()
  self.renderer:release()
  if self.minimap then self.minimap:release() end
end

function MovementTest:draw()
  local p = self.player
  local a = clock.alpha
  local px = p.prev_x + (p.x - p.prev_x) * a
  local py = p.prev_y + (p.y - p.prev_y) * a
  local world_w, world_h = self.map:pixel_size()
  self.camera:follow(px, py, display.logical_w, display.logical_h, world_w, world_h)

  display.begin_world()
  self.renderer:draw(px, py + p.hh, p, self.camera) -- position des pieds
  self:draw_compass(px, py)
  if self.exit_zoom then -- zoom de sortie centré sur le héros (pixels du canvas)
    local zf = self:exit_zoom_factor()
    display.end_world({ z = zf, cx = px - self.camera.x, cy = py - self.camera.y,
      center = (zf - 1) / (EXIT_ZOOM.max - 1) }) -- le héros glisse vers le centre en grossissant
    local left = EXIT_ZOOM.duration - self.exit_zoom.t
    if left < EXIT_ZOOM.flash then -- éclair blanc final
      love.graphics.push("all"); love.graphics.origin()
      love.graphics.setColor(1, 1, 1, 1 - math.max(0, left) / EXIT_ZOOM.flash)
      love.graphics.rectangle("fill", 0, 0, love.graphics.getDimensions())
      love.graphics.pop()
    end
    return
  end
  display.end_world()

  if debug_overlay.visible or not self.hud then self:draw_panel() end
  self.controls:draw(self.items)
  if self.hud then
    local lg = love.graphics
    -- Sablier : léger voile bleu ; coup reçu : bref voile rouge
    self:draw_urgency()
    if (self.alarm_flash or 0) > 0 then -- alarme : pulsations rouges
      lg.push("all"); lg.origin()
      lg.setColor(1, 0.15, 0.05, 0.25 * self.alarm_flash * (0.5 + 0.5 * math.sin(self.alarm_flash * 30)))
      lg.rectangle("fill", 0, 0, lg.getDimensions())
      lg.pop()
    end
    if self.items:time_scale() < 1 or (self.hurt_flash or 0) > 0 then
      lg.push("all")
      lg.origin()
      if self.items:time_scale() < 1 then lg.setColor(0.35, 0.5, 1.0, 0.13) else lg.setColor(1, 0.1, 0.05, self.hurt_flash) end
      lg.rectangle("fill", 0, 0, lg.getDimensions())
      lg.pop()
    end
    local st = self.state
    local target = st.target
    local g_taken, g_total = st:gold_status()
    self.hud:draw({
      gold = require("src.progression.market").purse(st.progression), -- bourse (marché, 23/12/2026)
      temple_gold = { g_taken, g_total },
      -- vault_time : chrono des salles au trésor retiré de l'écran (07/12/2026, demande du développeur)
      keys = st:key_count(),
      exit_key = st:has_exit_key(),
      hearts = self.health.hearts, max_hearts = self.health.max, poisoned = self.health:poisoned(),
      lives = self.dying and self.dying.lives_left or self:lives(),
      countdown = self.escape and self.escape:time_left() or nil,
      portrait = self.reaction and self.reaction.name or nil,
      items = self.items,
      prompt = (not self.dying and target) and target.label or nil,
      controls = self.controls,
      -- tête du chat à l'écran : la bulle de BD part de là (au-dessus des oreilles)
      speaker = { display.logical_to_units(px - self.camera.x + 2, py + p.hh - self.camera.y - 34) },
    })
    self.minimap:draw(self.controls, px, py)
    if not self.dying then
      -- écran tactile : bulle en haut, sur le compteur de pièces ; le labyrinthe reste visible (20/12/2026)
      self.hud:draw_bubble({ display.logical_to_units(px - self.camera.x + 2, py + p.hh - self.camera.y - 34) },
        self.controls.visible)
    end
    if self.dying then self.hud:draw_death(self.dying, dcfg.death.duration) end
  end
end

return MovementTest
