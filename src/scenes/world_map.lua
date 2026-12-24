-- src/scenes/world_map.lua — Scène de la carte du monde (Mission 09, GDD §2 bis).
-- Brouillard : seuls les temples découverts (et les chemins tracés par les sorties) sont visibles.
-- Le chat (le même que dans les temples) marche sur les chemins balisés avec le joystick ou les
-- flèches ; sur un temple, le bouton d'action (E, Entrée) y entre. Voyage libre (D12).
-- En revenant d'un temple : les nouveaux temples apparaissent (le brouillard s'ouvre), messages
-- (temple caché, monde suivant annoncé, badge « 9 vies », tenues gagnées).
-- Fond : illustration du développeur (data/world.lua, image) ; en attendant, fond provisoire dessiné.
local display = require("src.platform.display")
local scenes = require("src.core.scene_manager")
local text = require("src.ui.text")
local widgets = require("src.ui.widgets")
local session = require("src.progression.session")
local world_map = require("src.world.world_map")
local Hud = require("src.ui.hud")
local log = require("src.core.log")
local dcfg = require("data.dangers")
local actions = require("src.input.actions")
local TouchControls = require("src.ui.touch_controls")
local CharacterSprite = require("src.render.character_sprite")
local SpeechBubble = require("src.ui.speech_bubble")
local MapWalker = require("src.world.map_walker")
local Player = require("src.game.player")
local game_cfg = require("data.game")
local sfx = require("src.audio.sfx")
local music = require("src.audio.music")
local StoneButton = require("src.ui.stone_button")

local WALK_SPEED = 260    -- px de l'image de la carte par seconde (poussée maximale)

local WorldMap = {}
WorldMap.__index = WorldMap

local REVEAL_TIME = 1.6   -- s : ouverture du brouillard sur un temple découvert
-- Opacité du brouillard sur les zones non explorées (06/12/2026 : 0,93 → 0,62, pour deviner les autres
-- chemins possibles sous le voile)
local FOG_ALPHA = 0.62
local MESSAGE_TIME = 3.5  -- s par message d'arrivée
local MEDALS = { bronze = "bronze", silver = "argent", gold = "or" }

-- Entre dans le temple d'un nœud ; resume : instantané de reprise (facultatif)
function WorldMap.enter_temple(node_id, resume)
  local profile = session.profile
  profile:travel(node_id)
  local temple, entry = profile:temple_for_node(node_id)
  if not temple then
    log.error("Temple indisponible : %s", tostring(entry))
    return
  end
  -- Marché (23/12/2026) : les objets achetés servent dans ce labyrinthe (gardés pour une reprise ou
  -- une nouvelle tentative, oubliés au retour sur la carte). Pas dans la pyramide ; la boussole reste
  -- dans le sac pour un labyrinthe bonus (il n'a pas d'artefact).
  local def = world_map.node_def(node_id)
  if not resume and entry and not (def and def.pyramid) then
    local fx = require("src.progression.market").take(profile.data.progression, def and def.bonus and { compass = true } or nil)
    entry.progress.market_fx = fx
    profile:save()
  end
  scenes.switch(require("src.scenes.movement_test").new({
    temple = temple, entry = entry, resume = resume,
    exit_label = "Retour à la carte",
    on_exit = function(info) WorldMap.arrive(node_id, info) end,
  }))
end

-- Retour sur la carte depuis le temple du nœud ; info : { exit, escaped } (voir world_map.leave_temple)
function WorldMap.arrive(node_id, info)
  local node = world_map.find_node(session.profile.data.world, node_id)
  local entry = node and session.profile:find_temple_entry(node.temple_key or node_id)
  if entry then entry.progress.market_fx = nil end -- objets du marché : seulement pour cette visite
  local out = session.profile:leave_temple(node_id, info or {})
  if info and info.pyramid then -- sortie par la grande porte de la pyramide : la fin du jeu (23/12/2026)
    scenes.switch(require("src.scenes.ending").new())
    return
  end
  scenes.switch(WorldMap.new({ arrival = out, from = node_id }))
end

-- options : arrival (résultat de leave_temple), from (nœud quitté)
function WorldMap.new(options)
  options = options or {}
  local self = setmetatable({}, WorldMap)
  self.pausable = false
  self.time = 0
  self.hud = Hud.new()
  local profile = session.profile
  self.world = profile.data.world
  self.progression = profile.data.progression
  self.world_def = world_map.world_of(self.world.current_node) -- monde où se trouve le chat (17/12/2026)
  if self.world_def.image and love.filesystem.getInfo(self.world_def.image, "file") then
    self.image = love.graphics.newImage(self.world_def.image)
    self.image:setFilter("linear", "linear")
    if self.world_def.background and love.filesystem.getInfo(self.world_def.background, "file") then
      self.background = love.graphics.newImage(self.world_def.background)
      self.background:setFilter("linear", "linear")
    end
  end
  -- Entrée de temple posée sur la carte (mondes dont l'illustration n'a pas de bâtiments, 17/12/2026)
  if self.world_def.temple_image and love.filesystem.getInfo(self.world_def.temple_image, "file") then
    self.temple_img = love.graphics.newImage(self.world_def.temple_image)
    self.temple_img:setFilter("linear", "linear")
  end
  self.icons = love.graphics.newImage("assets/gfx/map_icons.png")
  self.icons:setFilter("nearest", "nearest")
  self.icon_quads = {}
  for i = 1, 4 do self.icon_quads[i] = love.graphics.newQuad((i - 1) * 24, 0, 24, 24, self.icons:getDimensions()) end
  if love.filesystem.getInfo("assets/gfx/map_pyramid.png", "file") then -- Cœur de la Pyramide (23/12/2026)
    self.pyramid_img = love.graphics.newImage("assets/gfx/map_pyramid.png")
    self.pyramid_img:setFilter("nearest", "nearest")
  end
  self.glow = WorldMap.make_glow()
  self.hole = WorldMap.make_glow(true)
  -- Animation d'arrivée et messages
  self.reveal_at = {}
  self.messages = {}
  local out = options.arrival
  -- temple bonus apparu au chargement de la partie (fragments remis en ordre, 24/12/2026)
  local pending = profile.hidden_on_load
  if pending and #pending > 0 then
    for i = #pending, 1, -1 do
      local id = pending[i]
      local _, w = world_map.node_def(id)
      if w and w.id == self.world_def.id then
        self.reveal_at[id] = 0.4
        self.focus_hidden = { id = id, at = 1.0 }
        self.messages[#self.messages + 1] = "J'ai les 5 fragments ! Un temple caché apparaît : " .. world_map.node_def(id).name .. " !"
        table.remove(pending, i)
      end
    end
  end
  if out then
    for _, id in ipairs(out.revealed or {}) do
      self.reveal_at[id] = 0.4
      local d = world_map.node_def(id)
      self.messages[#self.messages + 1] = "Je vois un nouveau temple : " .. d.name .. " !"
    end
    if out.hidden then
      self.reveal_at[out.hidden] = 0.4
      self.focus_hidden = { id = out.hidden, at = 1.0 } -- la lumière y va toute seule (23/12/2026)
      self.messages[#self.messages + 1] = "J'ai les 5 fragments ! Un temple caché apparaît : "
        .. world_map.node_def(out.hidden).name .. " !"
    end
    if out.final then
      self.reveal_at[out.final] = 0.4
      self.focus_hidden = { id = out.final, at = 1.0 }
      self.messages[#self.messages + 1] = "Les cinq temples sont à moi… Une pyramide s'illumine : "
        .. world_map.node_def(out.final).name .. " !"
    end
    if out.closed then
      local won = world_map.find_node(self.world, out.closed)
      self.messages[#self.messages + 1] = (won and won.won) and "Ouf ! Le labyrinthe s'est écroulé juste derrière moi !"
        or "Le labyrinthe s'est écroulé… Il n'y a plus moyen d'y entrer."
    end
    local here = self.world_def.name:gsub("^L", "l") -- « la Jungle », « le Souterrain »
    if out.next_world and out.world_opened then
      self.messages[#self.messages + 1] = "Une barque m'attend sur la rivière : direction " .. out.next_world.name:gsub("^L", "l") .. " !"
    elseif out.next_world then
      self.messages[#self.messages + 1] = out.next_world.name .. " : un nouveau monde m'attend… (à venir)"
    end
    if out.missing then
      local names = {}
      for _, id in ipairs(out.missing) do names[#names + 1] = world_map.node_def(id).name end
      self.messages[#self.messages + 1] = (#names == 1 and "Il me reste un temple à réussir avant de quitter "
        or ("Il me reste " .. #names .. " temples à réussir avant de quitter ")) .. here .. " : "
        .. table.concat(names, ", ") .. "."
    end
    if out.badge then
      self.messages[#self.messages + 1] = "Badge « 9 vies » ! J'ai traversé " .. here .. " sans perdre une seule vie !"
    end
    for _, o in ipairs(out.outfits or {}) do
      self.messages[#self.messages + 1] = "J'ai gagné une nouvelle tenue : " .. o.name .. " !"
    end
    if #self.messages == 0 and options.from and out.world_done then
      self.messages[#self.messages + 1] = "J'ai réussi tous les temples de " .. here .. " !"
    end
  elseif options.new_world then
    self.messages[1] = "Me voici dans " .. self.world_def.name:gsub("^L", "l") .. " ! Partons explorer !"
  else
    self.messages[1] = "Partons à l'aventure !"
  end
  self.message_t = 0
  -- Le chat dit les messages dans des bulles de BD (07/12/2026)
  self.bubble = SpeechBubble.new()
  for _, m in ipairs(self.messages) do self.bubble:say(m) end
  -- Le chat, sur le temple où il se trouve
  self.walker = MapWalker.new(self.world.current_node)
  self.selected = self.world.current_node
  self.sprite = CharacterSprite.load(game_cfg.player_character or "hero")
  if self.sprite then -- vêtements portés dans le monde de cette carte (17/12/2026)
    self.sprite:set_garments(require("src.progression.garments").worn(self.progression.garments, self.world_def.id))
  end
  self.cat = Player.new(0, 0)
  self.cat.facing = 3
  self.controls = TouchControls.new({ items = false })
  -- « Accueil » (retour à l'écran titre ; « Titre » jusqu'au 22/12/2026) : inutile sur l'écran tactile, où
  -- le bouton pause ramène déjà à l'écran titre (20/12/2026)
  self.buttons = {}
  if not self.controls.visible then
    self.buttons[1] = widgets.button({ label = "Accueil", on_press = function()
      sfx.play("menu_select")
      scenes.switch(require("src.scenes.title").new())
    end })
  end
  -- Marché (23/12/2026) : sous « Accueil » (ou sous le bouton pause de l'écran tactile) ; touche M
  self.market_button = widgets.button({ label = "Marché", on_press = function() self:open_market() end })
  self.buttons[#self.buttons + 1] = self.market_button
  self:layout()
  actions.reset()
  return self
end

-- Position d'un temple en pixels de l'image de la carte (logique de marche)
function WorldMap:map_pos(id)
  local def = world_map.node_def(id)
  local iw, ih = self.map_rect.w / self.map_rect.s, self.map_rect.h / self.map_rect.s
  return def.x * iw, def.y * ih
end

-- Tracé d'un chemin en pixels de l'image (mis en cache : il ne change pas)
function WorldMap:route(a, b)
  self.route_cache = self.route_cache or {}
  local key = a .. "|" .. b
  if not self.route_cache[key] then
    local iw, ih = self.map_rect.w / self.map_rect.s, self.map_rect.h / self.map_rect.s
    local pts = {}
    for _, p in ipairs(world_map.route(a, b)) do pts[#pts + 1] = { p[1] * iw, p[2] * ih } end
    self.route_cache[key] = pts
  end
  return self.route_cache[key]
end

-- Point du tracé (pixels d'écran) à la fraction f de sa longueur
function WorldMap:screen_route(a, b)
  local r = self.map_rect
  local pts = {}
  for _, p in ipairs(self:route(a, b)) do pts[#pts + 1] = { r.x + p[1] * r.s, r.y + p[2] * r.s } end
  local cum, total = { 0 }, 0
  for i = 2, #pts do
    total = total + math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
    cum[i] = total
  end
  return function(f)
    local s = f * total
    for i = 2, #pts do
      if s <= cum[i] then
        local seg = cum[i] - cum[i - 1]
        local k = seg > 0 and (s - cum[i - 1]) / seg or 0
        return pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * k, pts[i - 1][2] + (pts[i][2] - pts[i - 1][2]) * k
      end
    end
    return pts[#pts][1], pts[#pts][2]
  end, total
end

-- Vitesse de marche en pixels de l'image (WALK_SPEED est donné pour une carte de 1920 px de large)
function WorldMap:walk_scale()
  return (self.map_rect.w / self.map_rect.s) / 1920
end

function WorldMap:input_update(dt)
  self.controls:update(dt)
end

function WorldMap:pause()
  sfx.stop_loops()
  self.controls:cancel_all()
  actions.reset()
end

function WorldMap:resume() actions.reset() end
function WorldMap:exit() sfx.stop_loops() end

-- Halo doux (sélection) ; inverse = trou dans le brouillard (multiplié : transparent au centre)
function WorldMap.make_glow(inverse)
  local n = 64
  local data = love.image.newImageData(n, n)
  data:mapPixel(function(x, y)
    local dx, dy = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1
    local d = math.sqrt(dx * dx + dy * dy)
    local a = math.max(0, math.min(1, (1 - d) * 1.8))
    a = a * a * (3 - 2 * a)
    if inverse then return 1 - a, 1 - a, 1 - a, 1 - a end
    return 1, 1, 1, a
  end)
  local img = love.graphics.newImage(data)
  img:setFilter("linear", "linear")
  return img
end

function WorldMap:layout()
  local safe, mm = display.safe, display.mm
  local w, h = love.graphics.getDimensions()
  -- Illustration : toute la largeur de l'écran (16/12/2026) ; plus haute que l'écran, elle défile
  -- verticalement en suivant le chat (WorldMap:update_scroll). Fond provisoire : couvre l'écran.
  local iw, ih = 1920, 1080
  if self.image then iw, ih = self.image:getDimensions() end
  local s = math.max(w / iw, h / ih)
  self.map_rect = { x = (w - iw * s) / 2, y = (h - ih * s) / 2, w = iw * s, h = ih * s, s = s }
  self:update_scroll(0, true)
  self.icon_k = math.max(2, math.floor(mm(9) / 24))
  local bw, bh = math.floor(mm(24)), math.floor(mm(9))
  -- « Accueil » en haut à droite (le bas droit est au bouton d'action) : bouton de pierre orange, comme
  -- ceux du menu principal (22/12/2026, src/ui/stone_button.lua)
  if StoneButton.image() then
    local k = StoneButton.scale_for(mm(9))
    self.button_k = k
    bh = StoneButton.size(k)
    bw = 0
    for _, b in ipairs(self.buttons) do bw = math.max(bw, math.ceil(StoneButton.width_for(b.label, k))) end
  end
  if self.controls then self.controls:layout() end
  local y = safe.y + mm(4)
  local pb = self.controls and self.controls.visible and self.controls.pause
  if pb and pb.hh then y = pb.y + pb.hh + mm(3) end -- sous le bouton pause de l'écran tactile
  for _, b in ipairs(self.buttons) do
    b:set_rect(math.floor(safe.x + safe.w - bw - mm(4)), math.floor(y), bw, bh)
    y = y + bh + mm(2)
  end
end

function WorldMap:display_changed() self:layout() end

-- Défilement vertical : la carte suit le chat (centré quand c'est possible, jamais de vide en haut
-- ni en bas). instant : sans glissement (ouverture, changement de taille d'écran).
function WorldMap:update_scroll(dt, instant)
  local r = self.map_rect
  if not r then return end
  local h = love.graphics.getHeight()
  if r.h <= h + 1 then r.y = (h - r.h) / 2 return end
  local my
  if self.walker then
    local _, y = self.walker:position(function(id) return self:map_pos(id) end)
    my = y
  end
  if not my then return end
  local target = math.max(h - r.h, math.min(0, h * 0.55 - my * r.s))
  if instant then r.y = target
  else r.y = r.y + (target - r.y) * math.min(1, dt * 5) end
  r.y = math.floor(r.y + 0.5)
end

-- Panneau « monde suivant » : au bord droit de la carte, dans l'écran
function WorldMap:sign_pos()
  local at = self.world_def.next_world_at or { x = 0.95, y = 0.18 }
  local x = self.map_rect.x + at.x * self.map_rect.w
  local y = self.map_rect.y + at.y * self.map_rect.h
  return math.min(x, display.safe.x + display.safe.w - 14 * self.icon_k), y
end

-- Entrée de temple dessinée sur ce temple : x, y (coin haut gauche), échelle, largeur, hauteur
-- (pixels d'écran) ; nil sans image, pour le temple bonus et les barques
function WorldMap:temple_sprite(def)
  if not self.temple_img or def.bonus or def.pyramid or def.to then return nil end
  local x, y = self:node_pos(def)
  local iw, ih = self.temple_img:getDimensions()
  local s = (self.world_def.temple_size or 0.1) * self.map_rect.w / iw
  local a = self.world_def.temple_anchor or { 0.5, 0.6 }
  return x - a[1] * iw * s, y - a[2] * ih * s, s, iw * s, ih * s
end

function WorldMap:node_pos(def)
  local r = self.map_rect
  return r.x + def.x * r.w, r.y + def.y * r.h
end

-- Nœuds visibles, dans l'ordre du monde (pour la sélection au clavier)
function WorldMap:visible_nodes()
  local list = {}
  for _, n in ipairs(self.world.nodes) do
    if n.state ~= "hidden" and n.world == self.world_def.id then list[#list + 1] = n end
  end
  return list
end

-- Entre dans le temple où se trouve le chat (seulement s'il est arrêté dessus)
function WorldMap:enter_selected()
  if not self.walker.at then return end
  local node = world_map.find_node(self.world, self.walker.at)
  if not node or node.state == "hidden" then return end
  actions.reset()
  local gate = world_map.gate_def(node.id)
  if gate then -- passage vers un autre monde (17/12/2026) : on change de carte
    if session.profile:travel(gate.to_gate) then
      scenes.switch(WorldMap.new({ new_world = gate.to }))
    end
    return
  end
  if node.state == "closed" then -- labyrinthe bonus écroulé : plus accessible (17/12/2026)
    self.messages = { "Ce labyrinthe s'est écroulé, je ne peux plus y entrer." }
    self.message_t = 0
    return
  end
  if node.state == "done" then -- temple déjà réussi : on demande avant d'y retourner (21/12/2026)
    self:confirm_return(node)
    return
  end
  self:start_enter_zoom(node.id)
end

-- Entrée dans un labyrinthe : zoom « façon Neo Geo » sur le temple choisi (21/12/2026, demande du
-- développeur, comme le zoom de sortie des temples). La carte se fige, grossit par paliers de gros
-- pixels en amenant le temple au centre, puis un éclair blanc mène au temple.
local ENTER_ZOOM = { duration = 1.0, max = 3.6, steps = 10, flash = 0.22 }
function WorldMap:start_enter_zoom(node_id)
  if self.enter_zoom then return end
  self.enter_zoom = { t = 0, id = node_id }
  self.controls:cancel_all()
  actions.reset()
  sfx.stop_loops()
end

function WorldMap:enter_zoom_factor()
  local z = self.enter_zoom
  if not z then return 1 end
  local e = math.min(1, z.t / ENTER_ZOOM.duration)
  e = math.floor(e * ENTER_ZOOM.steps + 0.5) / ENTER_ZOOM.steps -- par paliers, comme le matériel d'époque
  return 1 + (ENTER_ZOOM.max - 1) * e * e
end

-- Question « y retourner ? » pour un temple déjà réussi, avec Confirmer / Annuler (21/12/2026, demande du
-- développeur). Rappel : dans un temple réussi, on peut ressortir par l'entrée.
function WorldMap:confirm_return(node)
  local def = world_map.node_def(node.id)
  local entry = session.profile:find_temple_entry(node.temple_key)
  local res = entry and entry.results
  local record = "Idole déjà rapportée"
  if res and res.best_score then
    record = string.format("Record : %d pts%s", res.best_score,
      res.best_medal and (" · médaille " .. (MEDALS[res.best_medal] or res.best_medal)) or "")
  end
  sfx.play("menu_select")
  scenes.push(require("src.scenes.confirm").new({
    lines = { "Temple déjà exploré", def.name, record, "Sortie possible par l'entrée" },
    confirm_label = "Y retourner",
    cancel_label = "Annuler",
    on_confirm = function() self:start_enter_zoom(node.id) end,
  }))
end

-- Ambiance de la carte (23/12/2026) : vent dans les herbes sur la carte de la jungle, ambiance de donjon
-- sur celle du Souterrain, insectes et corbeaux du désert sur celle de l'Égypte, en boucle (canal
-- d'ambiance de src/audio/music.lua : fondu d'entrée, fondu de sortie en quittant la carte)
local MAP_AMBIENCE = { jungle = "map_jungle", souterrain = "map_souterrain", egypte = "map_egypte" }

function WorldMap:update(dt)
  self.time = self.time + dt
  local amb = MAP_AMBIENCE[self.world_def.id]
  if amb then music.want_ambience(amb) end
  if self.enter_zoom then -- zoom d'entrée : la carte est figée, plus d'entrée du joueur
    local z = self.enter_zoom
    z.t = z.t + dt
    actions.reset()
    if z.t >= ENTER_ZOOM.duration and not z.done then
      z.done = true
      WorldMap.enter_temple(z.id, nil)
    end
    return
  end
  self.bubble:update(dt)
  for id, t in pairs(self.reveal_at) do self.reveal_at[id] = t + dt end -- avance : ordre sans effet
  if #self.messages > 0 then
    self.message_t = self.message_t + dt
    if self.message_t > MESSAGE_TIME and #self.messages > 1 then
      table.remove(self.messages, 1)
      self.message_t = 0
    end
  end
  -- Choix du temple à la lumière (20/12/2026, demande du développeur : les chemins restaient difficiles
  -- aux croisements). Une lumière éclaire le temple choisi ; le joystick la déplace vers le temple visible
  -- le plus proche dans la direction poussée, et le chat y saute. Plus de marche sur les chemins (leur
  -- tracé n'est plus dessiné). Action (ou toucher le temple éclairé) : entrer.
  local ix, iy = actions.move_x(), actions.move_y()
  local pushed = math.sqrt(ix * ix + iy * iy) > 0.35
  if not pushed then
    self.push_fresh, self.push_hold = true, 0
  else
    self.push_hold = (self.push_hold or 0) + dt
    if self.push_fresh ~= false or self.push_hold > 0.4 then -- nouvelle poussée, ou maintenue : temple suivant
      local target = self:node_in_direction(ix, iy)
      if target then self:select_node(target) end
      self.push_fresh, self.push_hold = false, 0
    end
  end
  if self.glide then self.glide.t = self.glide.t + dt end
  self.light_t = (self.light_t or 1) + dt
  sfx.loop("footsteps", false)
  self.cat.vx, self.cat.vy = 0, 0
  self.selected = self.walker.at or self.walker:nearest()
  -- Temple caché qui vient d'apparaître : la lumière (et le chat) y vont d'eux-mêmes, la carte défile
  local fh = self.focus_hidden
  if fh and self.time >= fh.at then
    self.focus_hidden = nil
    self:select_node(fh.id)
  end
  self:update_scroll(dt)
  if actions.consume("interact") then self:enter_selected() end
  if actions.consume("pause") then self:open_pause() end
end

-- Menu pause de la carte (24/12/2026 ; avant, le bouton pause ramenait directement à l'écran titre) :
-- Reprendre, Accueil, Son, Vibrations, Sortir du jeu
function WorldMap:open_pause()
  if self.enter_zoom then return end
  sfx.loop("footsteps", false)
  scenes.push(require("src.scenes.pause").new({
    { label = "Accueil", on_press = function() scenes.switch(require("src.scenes.title").new()) end },
  }))
end

-- Marché de la carte (23/12/2026, src/scenes/market.lua)
function WorldMap:open_market()
  if self.enter_zoom then return end
  sfx.play("menu_select")
  sfx.loop("footsteps", false)
  scenes.push(require("src.scenes.market").new(self.world_def.id, MAP_AMBIENCE[self.world_def.id]))
end

function WorldMap:keypressed(key)
  if self.enter_zoom then return end
  if key == "m" then self:open_market() return end
  if key == "return" or key == "kpenter" or key == "space" then self:enter_selected()
  end -- Échap : action « pause » (src/input/keyboard.lua), menu pause dans WorldMap:update
end

function WorldMap:pointer_pressed(id, x, y)
  if self.enter_zoom then return end
  if widgets.dispatch(self.buttons, "pointer_pressed", id, x, y) then return end
  -- toucher (ou cliquer) un temple visible : le chat y va par les chemins ; sur le sien : y entrer
  -- (20/12/2026). Les boutons tactiles restent prioritaires ; la zone du joystick ne l'est pas.
  local hit = self:node_at(x, y)
  local c = self.controls
  local on_button = c.visible and ((c.interact and c.interact:contains(x, y)) or (c.pause and c.pause:contains(x, y)))
  if hit and not on_button then -- toucher un temple : la lumière y va ; le temple éclairé : y entrer
    if hit == self.walker.at then self:enter_selected()
    else self:select_node(hit) end
    return
  end
  self.controls:pointer_pressed(id, x, y)
end

-- Temple visible le plus proche dans la direction (ix, iy), depuis le temple éclairé : à moins de ~70°,
-- le plus près en tenant compte de l'écart d'angle (un temple bien dans l'axe passe devant un temple
-- plus proche mais de biais)
function WorldMap:node_in_direction(ix, iy)
  local from = self.walker.at
  if not from then return nil end
  local x0, y0 = self:map_pos(from)
  local m = math.sqrt(ix * ix + iy * iy)
  local best, best_score
  for _, n in ipairs(self:visible_nodes()) do
    if n.id ~= from then
      local x1, y1 = self:map_pos(n.id)
      local dx, dy = x1 - x0, y1 - y0
      local d = math.sqrt(dx * dx + dy * dy)
      if d > 1e-6 then
        local cos = (ix * dx + iy * dy) / (d * m)
        if cos > 0.34 then
          local score = d * (1 + 2.5 * (1 - cos))
          if not best_score or score < best_score then best, best_score = n.id, score end
        end
      end
    end
  end
  return best
end

-- Éclaire un temple : le chat y saute (glissade courte), la carte s'y enregistre
function WorldMap:select_node(id)
  local w = self.walker
  if id == w.at then return end
  local fx, fy = w:position(function(n) return self:map_pos(n) end)
  if not session.profile:travel(id) then return end
  self.glide = { fx = fx, fy = fy, t = 0 }
  w.at, w.a, w.b, w.pts, w.cands = id, nil, nil, nil, nil
  self.light_t = 0
  sfx.play("menu_select")
  local x1 = self:map_pos(id)
  if math.abs(x1 - fx) > 1 then self.cat:update_facing(x1 > fx and 1 or -1, 0) end
end

-- Temple visible sous le point (x, y) de l'écran-- Temple visible sous le point (x, y) de l'écran : son image d'entrée, sinon un rond autour du point
function WorldMap:node_at(x, y)
  local best, best_d
  for _, n in ipairs(self:visible_nodes()) do
    local def = world_map.node_def(n.id)
    local nx, ny = self:node_pos(def)
    local r = display.mm(7)
    local sx, sy, _, sw, sh = self:temple_sprite(def)
    local inside
    if sx then inside = x >= sx and x <= sx + sw and y >= sy and y <= sy + sh end
    local d = (x - nx) ^ 2 + (y - ny) ^ 2
    if (inside or d <= r * r) and (not best_d or d < best_d) then best, best_d = n.id, d end
  end
  return best
end
function WorldMap:pointer_moved(id, x, y)
  widgets.dispatch(self.buttons, "pointer_moved", id, x, y)
  self.controls:pointer_moved(id, x, y)
end
function WorldMap:pointer_released(id, x, y)
  widgets.dispatch(self.buttons, "pointer_released", id, x, y)
  self.controls:pointer_released(id, x, y)
end
function WorldMap:pointer_cancel_all()
  widgets.cancel_all(self.buttons)
  self.controls:cancel_all()
end

-- Dessin -----------------------------------------------------------------------------

function WorldMap:draw_background()
  local lg = love.graphics
  local r = self.map_rect
  if self.image then
    local w, h = lg.getDimensions()
    lg.clear(0.05, 0.07, 0.04, 1)
    if self.background then
      local bw, bh = self.background:getDimensions()
      local bs = math.max(w / bw, h / bh)
      lg.setColor(1, 1, 1, 1)
      lg.draw(self.background, (w - bw * bs) / 2, (h - bh * bs) / 2, 0, bs, bs)
    end
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.image, r.x, r.y, 0, r.s, r.s)
    return
  end
  -- Fond provisoire : jungle vue de haut (en attendant l'illustration du développeur)
  local w, h = lg.getDimensions()
  lg.clear(0.20, 0.40, 0.18, 1)
  local seed = 7
  for i = 1, 160 do
    seed = (seed * 1103515245 + 12345) % 2147483648
    local x = (seed % 10007) / 10007 * w
    seed = (seed * 1103515245 + 12345) % 2147483648
    local y = (seed % 10009) / 10009 * h
    local k = 0.30 + (i % 5) * 0.05
    lg.setColor(0.10 + (i % 3) * 0.03, k, 0.10, 0.9)
    lg.circle("fill", x, y, display.mm(4) + (i % 7) * display.mm(1.2))
  end
  -- rivière provisoire
  lg.setColor(0.30, 0.62, 0.80, 0.9)
  lg.setLineWidth(display.mm(2.5))
  local pts = {}
  for i = 0, 20 do
    local t = i / 20
    pts[#pts + 1] = r.x + (0.05 + 0.9 * t) * r.w
    pts[#pts + 1] = r.y + (0.95 - 0.25 * t + math.sin(t * 9) * 0.05) * r.h
  end
  lg.line(pts)
  lg.setLineWidth(1)
end

function WorldMap:draw_paths()
  local lg = love.graphics
  local dot = math.max(2, math.floor(display.mm(0.9)))
  for _, p in ipairs(world_map.world_paths(self.world, self.world_def.id)) do
    if world_map.node_def(p[1]) and world_map.node_def(p[2]) then
      local at, len = self:screen_route(p[1], p[2])
      local n = math.max(2, math.floor(len / display.mm(3)))
      local grow = math.min(1, (self.reveal_at[p[2]] or REVEAL_TIME) / REVEAL_TIME)
      for i = 1, n - 1 do
        local t = i / n
        if t <= grow then
          local x, y = at(t)
          lg.setColor(0.12, 0.08, 0.04, 0.7)
          lg.rectangle("fill", x - dot / 2 + 1, y - dot / 2 + 1, dot, dot)
          lg.setColor(0.98, 0.86, 0.55, 1)
          lg.rectangle("fill", x - dot / 2, y - dot / 2, dot, dot)
        end
      end
    end
  end
end

function WorldMap:draw_fog()
  local lg = love.graphics
  local w, h = lg.getDimensions()
  if not self.fog or self.fog:getWidth() ~= w or self.fog:getHeight() ~= h then
    self.fog = lg.newCanvas(w, h)
  end
  lg.push("all")
  lg.setCanvas(self.fog)
  lg.clear(0.02, 0.035, 0.02, FOG_ALPHA)
  -- trous : le brouillard (couleur et opacité) est multiplié par l'image inverse du halo
  lg.setBlendMode("multiply", "premultiplied")
  lg.setColor(1, 1, 1, 1)
  local function hole(x, y, radius)
    local s = radius * 2 / self.hole:getWidth()
    lg.draw(self.hole, x - radius, y - radius, 0, s, s)
  end
  local base = display.mm(20)
  for _, n in ipairs(self.world.nodes) do
    if n.state ~= "hidden" and n.world == self.world_def.id then
      local def = world_map.node_def(n.id)
      local x, y = self:node_pos(def)
      local t = self.reveal_at[n.id]
      local grow = t and math.max(0, math.min(1, t / REVEAL_TIME)) or 1
      hole(x, y, base * (0.3 + 0.7 * grow))
      hole(x, y, base * 1.6 * grow)
    end
  end
  -- panneau du monde suivant annoncé
  local nxt = world_map.next_world(self.world_def.id)
  if nxt and nxt.locked and self.world.announced[nxt.id] then
    local x, y = self:sign_pos()
    hole(x, y, base)
  end
  for _, p in ipairs(world_map.world_paths(self.world, self.world_def.id)) do
    local at, len = self:screen_route(p[1], p[2])
    local n = math.max(4, math.floor(len / display.mm(5)))
    local grow = math.min(1, (self.reveal_at[p[2]] or REVEAL_TIME) / REVEAL_TIME)
    for i = 1, n - 1 do
      local t = i / n
      if t <= grow then
        local x, y = at(t)
        hole(x, y, display.mm(9))
      end
    end
  end
  lg.pop()
  lg.setColor(1, 1, 1, 1)
  lg.draw(self.fog, 0, 0)
end

-- Lumière du temple choisi : halo chaud qui pulse doucement, plus un faisceau venu d'en haut ; le reste
-- de la carte est légèrement assombri autour (projecteur)
function WorldMap:draw_light()
  local id = self.walker.at
  if not id then return end
  local def = world_map.node_def(id)
  if not def then return end
  local lg = love.graphics
  local x, y = self:node_pos(def)
  local sx, sy, _, sw, sh = self:temple_sprite(def)
  if sx then x, y = sx + sw / 2, sy + sh * 0.62 end
  local r = math.max(sw or 0, display.mm(14)) * 0.75
  local t = self.light_t or 1
  local grow = math.min(1, t / 0.18) -- la lumière s'ouvre en arrivant
  local pulse = 0.9 + 0.1 * math.sin(self.time * 3)
  lg.push("all")
  -- projecteur : voile sombre percé d'un trou dégradé autour du temple
  local W, H = lg.getDimensions()
  if not self.spot_mesh then
    local verts = { { 0, 0, 0.5, 0.5, 1, 1, 1, 0 } }
    for i = 0, 48 do
      local a = i / 48 * math.pi * 2
      verts[#verts + 1] = { math.cos(a), math.sin(a), 0, 0, 1, 1, 1, 1 }
    end
    self.spot_mesh = lg.newMesh(verts, "fan")
  end
  local R = r * 1.6 * grow
  lg.stencil(function() lg.circle("fill", x, y, R) end, "replace", 1)
  lg.setStencilTest("equal", 0)
  lg.setColor(0, 0, 0, 0.42)
  lg.rectangle("fill", 0, 0, W, H)
  lg.setStencilTest()
  lg.setColor(0, 0, 0, 0.42) -- bord dégradé du trou
  lg.draw(self.spot_mesh, x, y, 0, R, R)
  -- halo chaud additif
  lg.setBlendMode("add")
  for i = 1, 4 do
    lg.setColor(1, 0.78, 0.35, 0.11 * pulse * grow)
    lg.circle("fill", x, y, r * (0.45 + i * 0.22) * grow)
  end
  -- anneau lumineux au sol
  lg.setColor(1, 0.9, 0.5, 0.55 * pulse * grow)
  lg.setLineWidth(math.max(2, display.mm(0.6)))
  lg.ellipse("line", x, y + r * 0.35, r * 0.75 * grow, r * 0.25 * grow)
  lg.pop()
end

function WorldMap:draw_nodes()
  local lg = love.graphics
  local k = self.icon_k
  local font = text.get("small")
  lg.setFont(font)
  -- Parchemins des noms : jamais l'un sur l'autre (le suivant descend sous celui qu'il toucherait)
  local placed, label_top = {}, {}
  do
    local p, _, pk = self:scroll_assets()
    local lh = p and p.h * pk or 20
    for _, n in ipairs(self:visible_nodes()) do
      local def = world_map.node_def(n.id)
      local x, y = self:node_pos(def)
      local w = self:scroll_width(def.name)
      local top = y + 3 * k
      local _, sy, _, _, sh = self:temple_sprite(def)
      if sy then top = sy + sh * 0.92 end -- sous l'entrée de temple, en mordant un peu sur son parvis
      local moved = true
      while moved do
        moved = false
        for _, r in ipairs(placed) do
          if x - w / 2 < r[1] + r[3] and x + w / 2 > r[1] and top < r[2] + r[4] and top + lh > r[2] then
            top = r[2] + r[4] + math.max(1, pk or 1)
            moved = true
          end
        end
      end
      placed[#placed + 1] = { x - w / 2, top, w, lh }
      label_top[n.id] = top
    end
  end
  for _, n in ipairs(self:visible_nodes()) do
    local def = world_map.node_def(n.id)
    local x, y = self:node_pos(def)
    local t = self.reveal_at[n.id]
    local alpha = t and math.max(0, math.min(1, (t - 0.3) / 0.8)) or 1
    local icon = n.id == self.world_def.hidden.id and 3 or (n.state == "done" and 2 or 1)
    -- sélection : halo doré qui pulse
    if n.id == self.selected then
      local pulse = 0.5 + 0.5 * math.sin(self.time * 4)
      lg.setColor(1, 0.85, 0.35, 0.35 + 0.3 * pulse)
      local s = 34 * k / self.glow:getWidth()
      lg.draw(self.glow, x - 17 * k, y - 15 * k, 0, s, s)
    end
    local bob = (t and t < REVEAL_TIME) and math.floor(math.sin(t * 10) * k) or 0
    local closed = n.state == "closed" -- labyrinthe bonus écroulé : grisé (17/12/2026)
    local gate = world_map.gate_def(n.id)
    local tsx, tsy, tss = self:temple_sprite(def)
    if tsx then -- entrée de temple (Souterrain, 17/12/2026), sous le repère
      lg.setColor(1, 1, 1, alpha)
      lg.draw(self.temple_img, math.floor(tsx), math.floor(tsy + bob), 0, tss, tss)
    end
    if gate then
      -- passage vers un autre monde : panneau de bois (17/12/2026)
      lg.setColor(1, 1, 1, alpha)
      lg.draw(self.icons, self.icon_quads[4], math.floor(x - 12 * k), math.floor(y - 20 * k + bob), 0, k, k)
    elseif closed then
      -- tas de gravats gris à la place du temple, anneau gris
      lg.setColor(0.18, 0.18, 0.18, 0.55 * alpha)
      lg.ellipse("fill", x, y, 9 * k, 4 * k)
      lg.setColor(0.55, 0.55, 0.55, alpha)
      for i, r in ipairs({ { -5, -2, 3 }, { 1, -4, 3.5 }, { 5, -1, 2.5 }, { -1, 0, 2.5 }, { 3, 1, 2 } }) do
        local g = 0.42 + 0.06 * (i % 3)
        lg.setColor(g, g, g, alpha)
        lg.circle("fill", x + r[1] * k, y + r[2] * k, r[3] * k)
      end
      lg.setLineWidth(math.max(2, k))
      lg.setColor(0.45, 0.45, 0.45, alpha)
      lg.ellipse("line", x, y, 7 * k, 3 * k)
      lg.setLineWidth(1)
    elseif def.pyramid and self.pyramid_img then
      -- Cœur de la Pyramide : pyramide dorée, halo doré qui pulse et rayons (23/12/2026)
      local pulse = 0.5 + 0.5 * math.sin(self.time * 2.5)
      lg.setBlendMode("add")
      lg.setColor(1, 0.8, 0.3, (0.35 + 0.3 * pulse) * alpha)
      local gs = 56 * k / self.glow:getWidth()
      lg.draw(self.glow, x - 28 * k, y - 38 * k, 0, gs, gs)
      lg.setBlendMode("alpha")
      lg.setColor(1, 1, 1, alpha)
      local pw, ph = self.pyramid_img:getDimensions()
      local pk = k * 1.5
      lg.draw(self.pyramid_img, math.floor(x - pw / 2 * pk), math.floor(y - (ph - 3) * pk + bob), 0, pk, pk)
      for i = 1, 5 do
        local a = self.time * 0.9 + i * 2 * math.pi / 5
        local tw = math.max(0, math.sin(self.time * 4 + i * 1.3))
        local sx, sy = x + math.cos(a) * 18 * k, y - 12 * k + math.sin(a) * 11 * k
        lg.setColor(1, 0.92, 0.55, tw * alpha)
        lg.rectangle("fill", math.floor(sx - k / 2), math.floor(sy - 1.5 * k), k, 3 * k)
        lg.rectangle("fill", math.floor(sx - 1.5 * k), math.floor(sy - k / 2), 3 * k, k)
      end
    elseif self.image and n.id == self.world_def.hidden.id then
      -- Temple caché (labyrinthe bonus) : l'illustration ne le dessine pas. 23/12/2026 : il n'était qu'un
      -- petit anneau violet, presque invisible dans les coins sombres ; maintenant halo violet qui pulse,
      -- petite pyramide violette et étincelles, pour qu'on le voie dès qu'il apparaît.
      local pulse = 0.5 + 0.5 * math.sin(self.time * 3)
      lg.setBlendMode("add")
      lg.setColor(0.65, 0.4, 1, (0.35 + 0.25 * pulse) * alpha)
      local gs = 46 * k / self.glow:getWidth()
      lg.draw(self.glow, x - 23 * k, y - 32 * k, 0, gs, gs)
      lg.setBlendMode("alpha")
      lg.setColor(1, 1, 1, alpha)
      lg.draw(self.icons, self.icon_quads[3], math.floor(x - 12 * k), math.floor(y - 20 * k + bob), 0, k, k)
      for i = 1, 4 do -- étincelles qui scintillent autour
        local a = self.time * 1.3 + i * math.pi / 2
        local tw = math.max(0, math.sin(self.time * 5 + i * 1.7))
        local sx, sy = x + math.cos(a) * 14 * k, y - 10 * k + math.sin(a) * 9 * k
        lg.setColor(0.9, 0.8, 1, tw * alpha)
        lg.rectangle("fill", math.floor(sx - k / 2), math.floor(sy - 1.5 * k), k, 3 * k)
        lg.rectangle("fill", math.floor(sx - 1.5 * k), math.floor(sy - k / 2), 3 * k, k)
      end
    elseif self.image then
      -- l'illustration dessine déjà le temple : repère au sol (anneau doré) et fanion s'il est réussi
      lg.setLineWidth(math.max(2, k))
      lg.setColor(0.10, 0.07, 0.03, 0.7 * alpha)
      lg.ellipse("line", x, y + k, 7 * k, 3 * k)
      lg.setColor(n.id == self.world_def.hidden.id and 0.75 or 1, n.id == self.world_def.hidden.id and 0.6 or 0.85,
        n.id == self.world_def.hidden.id and 1 or 0.4, alpha)
      lg.ellipse("line", x, y, 7 * k, 3 * k)
      lg.setLineWidth(1)
      if n.state == "done" then
        lg.setColor(0.25, 0.16, 0.08, alpha)
        lg.rectangle("fill", x - 8 * k, y - 14 * k + bob, k, 14 * k)
        lg.setColor(0.86, 0.18, 0.14, alpha)
        lg.polygon("fill", x - 7 * k, y - 14 * k + bob, x - 1 * k, y - 11.5 * k + bob, x - 7 * k, y - 9 * k + bob)
      end
    else
      lg.setColor(1, 1, 1, alpha)
      lg.draw(self.icons, self.icon_quads[icon], math.floor(x - 12 * k), math.floor(y - 20 * k + bob), 0, k, k)
    end
    -- nom sous le temple, sur un parchemin, en lettrage BD (15/12/2026)
    self:draw_scroll(def.name, x, label_top[n.id] or (y + 3 * k), alpha, closed)
    lg.setFont(font)
  end
  -- Monde suivant annoncé : panneau au bord droit
  do
    local w = world_map.next_world(self.world_def.id) -- monde suivant de cette carte, encore verrouillé
    if w and w.locked and self.world.announced[w.id] then
      local x, y = self:sign_pos()
      lg.setColor(1, 1, 1, 1)
      lg.draw(self.icons, self.icon_quads[4], math.floor(x - 12 * k), math.floor(y - 20 * k), 0, k, k)
      local label = w.name .. " (à venir)"
      local sw = self:scroll_width(label)
      self:draw_scroll(label, x - sw / 2 + 4 * k, y + 3 * k, 1)
      lg.setFont(font)
    end
  end
  -- Le chat, en entier, comme dans les temples : sur le chemin ou devant le temple
  if self.sprite then
    local mx, my = self.walker:position(function(id) return self:map_pos(id) end)
    local g = self.glide
    if g and g.t < 0.22 then -- petit saut vers le temple éclairé
      local e = g.t / 0.22
      mx, my = g.fx + (mx - g.fx) * e, g.fy + (my - g.fy) * e - math.sin(e * math.pi) * 40
    end
    local r = self.map_rect
    local x, y = r.x + mx * r.s, r.y + my * r.s
    if self.walker.at then x, y = x + 13 * k, y + 2 * k end -- arrêté : à côté de l'entrée du temple
    self.sprite:draw(x, y, self.cat, self.time, k)
    self.cat_head = { x + 4 * k, y - 34 * k }
  end
end

-- Panneau du haut : monde, fragments, vies, badge, tenues (réduit sur téléphone, 20/12/2026 ; laisse
-- la place du bouton pause tactile à droite)
local function umm(v) return display.mm(v) * display.ui_scale() end
function WorldMap:draw_status()
  local lg = love.graphics
  local safe, mm = display.safe, umm
  local font = text.scaled("normal", display.ui_scale())
  lg.setFont(font)
  local prog = self.progression
  local world_id = self.world_def.id
  local lives = session.profile:lives(world_id, dcfg.health.lives_per_world)
  local badge = (prog.badges and prog.badges[world_id]) and "gagné"
    or (prog.badges_lost and prog.badges_lost[world_id]) and "perdu" or "en jeu"
  local outfits = #(prog.outfits or {})
  local line = string.format("%s   Pièces : %d   Fragments : %d/%d   Vies : %d   Badge 9 vies : %s   Tenues : %d/%d",
    self.world_def.name, require("src.progression.market").purse(prog), world_map.fragments(prog, world_id), self.world_def.hidden.fragments or 5,
    lives, badge, outfits, #world_map.outfits)
  local lw = font:getWidth(line)
  local x, y = math.floor(safe.x + mm(3)), math.floor(safe.y + mm(3))
  local k = self.icon_k
  if self.hud.gold_frame then
    lg.setColor(1, 1, 1, 1)
    self.hud:draw_frame(x, y, lw + mm(6), font:getHeight() + mm(4), math.max(1, math.floor(k / 2)))
  end
  lg.setColor(1, 0.92, 0.65, 1)
  lg.print(line, x + mm(3), y + mm(2))
  self.status_bottom = y + font:getHeight() + mm(4)
end

-- Fiche du temple sélectionné
function WorldMap:draw_panel()
  local lg = love.graphics
  local safe, mm = display.safe, umm
  local node = world_map.find_node(self.world, self.selected)
  if not node or node.state == "hidden" then return end
  local def = world_map.node_def(node.id)
  local entry = session.profile:find_temple_entry(node.temple_key)
  local lines = {}
  if def.to then -- passage vers un autre monde (17/12/2026)
    lines[#lines + 1] = "Passage vers " .. world_map.world_def(def.to).name:gsub("^L", "l")
  else
    lines[#lines + 1] = def.bonus and "Labyrinthe bonus : 2 minutes pour ramasser l'or" or ("Difficulté " .. def.difficulty .. "/5")
  end
  if def.to then
    lines[#lines + 1] = "Action : y aller"
  elseif node.state == "closed" then
    lines[#lines + 1] = node.won and "Écroulé après mon passage : trésor récupéré" or "Écroulé : plus accessible"
  elseif def.bonus then
    lines[#lines + 1] = "Une seule tentative : il s'écroule ensuite"
  elseif def.pyramid then
    lines[#lines + 1] = "Le sceptre patte de chat m'attend…"
  elseif node.state == "done" then
    local res = entry and entry.results
    if res and res.best_score then
      lines[#lines + 1] = string.format("Réussi — record %d pts%s", res.best_score,
        res.best_medal and (", médaille " .. (MEDALS[res.best_medal] or res.best_medal)) or "")
    else
      lines[#lines + 1] = "Réussi"
    end
  elseif entry then
    lines[#lines + 1] = "Commencé : idole pas encore rapportée"
  else
    lines[#lines + 1] = "Jamais exploré"
  end
  if entry and not def.bonus then
    local p = entry.progress or {}
    lines[#lines + 1] = string.format("Sorties trouvées : %d   Fragment : %s   Relique : %s",
      #(p.exits_discovered or {}), p.fragment_taken and "oui" or "non",
      (#(p.relics_taken or {}) > 0) and "oui" or "non")
  end
  local _, bd = self:scroll_assets()
  local title_font, font = bd, text.scaled("small", display.ui_scale()) -- nom en lettrage BD (15/12/2026)
  if display.ui_scale() < 1 then title_font = self:panel_title_font() end
  local w = 0
  for _, l in ipairs(lines) do w = math.max(w, font:getWidth(l)) end
  w = math.max(w, title_font:getWidth(def.name)) + mm(8)
  local h = title_font:getHeight() + #lines * (font:getHeight() + mm(0.5)) + mm(6)
  local x = math.floor(safe.x + mm(3))
  local y = math.floor(self.status_bottom or (safe.y + mm(16))) + mm(2) -- sous la barre d'état (le bas est aux commandes)
  if self.hud.gold_frame then
    lg.setColor(1, 1, 1, 1)
    self.hud:draw_frame(x, y, w, h, math.max(1, math.floor(self.icon_k / 2)))
  end
  lg.setFont(title_font)
  lg.setColor(1, 0.86, 0.4, 1)
  lg.print(def.name, x + mm(4), y + mm(3))
  lg.setFont(font)
  lg.setColor(1, 0.97, 0.88, 1)
  for i, l in ipairs(lines) do
    lg.print(l, x + mm(4), y + mm(3) + title_font:getHeight() + (i - 1) * (font:getHeight() + mm(0.5)))
  end
end

-- Parchemin des noms (assets/gfx/parchment.png, 15/12/2026) : rouleaux aux deux bouts, papier étiré à la
-- longueur du nom, lettrage BD (Bangers, comme l'écran titre) brun foncé. cx : centre, top : haut.
local PARCH_CAP_L, PARCH_CAP_R = 9, 9

-- Lettrage BD de la fiche du temple, à l'échelle des petits écrans (20/12/2026)
function WorldMap:panel_title_font()
  local _, bd = self:scroll_assets()
  local size = math.max(14, math.floor(text.scaled("small", display.ui_scale()):getHeight() * 1.5))
  self.panel_fonts = self.panel_fonts or {}
  if not self.panel_fonts[size] then
    local path = "assets/fonts/Bangers-Regular.ttf"
    self.panel_fonts[size] = love.filesystem.getInfo(path, "file") and love.graphics.newFont(path, size) or bd
  end
  return self.panel_fonts[size]
end

function WorldMap:scroll_assets()
  if self.parch == nil then
    self.parch = false
    if love.filesystem.getInfo("assets/gfx/parchment.png", "file") then
      local img = love.graphics.newImage("assets/gfx/parchment.png")
      img:setFilter("nearest", "nearest")
      local w, h = img:getDimensions()
      self.parch = { img = img, w = w, h = h,
        l = love.graphics.newQuad(0, 0, PARCH_CAP_L, h, w, h),
        m = love.graphics.newQuad(PARCH_CAP_L, 0, w - PARCH_CAP_L - PARCH_CAP_R, h, w, h),
        r = love.graphics.newQuad(w - PARCH_CAP_R, 0, PARCH_CAP_R, h, w, h) }
    end
  end
  local size = math.floor(math.max(18, display.mm(3.6) * display.ui_scale(), display.units_h * 0.03) + 0.5)
  self.scroll_fonts = self.scroll_fonts or {}
  if not self.scroll_fonts[size] then
    local path = "assets/fonts/Bangers-Regular.ttf"
    self.scroll_fonts[size] = love.filesystem.getInfo(path, "file") and love.graphics.newFont(path, size)
      or love.graphics.newFont(size)
  end
  local font = self.scroll_fonts[size]
  local k = self.parch and math.max(1, math.ceil(font:getHeight() * 1.45 / self.parch.h)) or 1
  return self.parch, font, k
end

function WorldMap:scroll_width(label)
  local p, font, k = self:scroll_assets()
  if not p then return font:getWidth(label) end
  return font:getWidth(label) + (PARCH_CAP_L + PARCH_CAP_R + 4) * k
end

-- grey : parchemin grisé (labyrinthe bonus écroulé, 17/12/2026)
function WorldMap:draw_scroll(label, cx, top, alpha, grey)
  local lg = love.graphics
  local p, font, k = self:scroll_assets()
  local tw = font:getWidth(label)
  if not p then
    lg.setFont(font)
    lg.setColor(0, 0, 0, 0.55 * alpha)
    lg.rectangle("fill", cx - tw / 2 - display.mm(1), top, tw + display.mm(2), font:getHeight(), display.mm(0.8))
    lg.setColor(1, 0.95, 0.8, alpha)
    lg.print(label, math.floor(cx - tw / 2), math.floor(top))
    return
  end
  local mid_w = tw + 4 * k
  local total = (PARCH_CAP_L + PARCH_CAP_R) * k + mid_w
  -- toujours entier à l'écran (temple au bord de la carte, 17/12/2026)
  local safe = display.safe
  cx = math.max(safe.x + total / 2, math.min(safe.x + safe.w - total / 2, cx))
  local x = math.floor(cx - total / 2)
  top = math.floor(top)
  lg.setColor(0, 0, 0, 0.3 * alpha) -- ombre portée sur la carte
  lg.rectangle("fill", x + 2 * k, top + 3 * k, total - k, (p.h - 1) * k, 2 * k)
  if grey then lg.setColor(0.55, 0.55, 0.55, alpha * 0.85) else lg.setColor(1, 1, 1, alpha) end
  lg.draw(p.img, p.l, x, top, 0, k, k)
  lg.draw(p.img, p.m, x + PARCH_CAP_L * k, top, 0, mid_w / (p.w - PARCH_CAP_L - PARCH_CAP_R), k)
  lg.draw(p.img, p.r, x + PARCH_CAP_L * k + mid_w, top, 0, k, k)
  lg.setFont(font)
  local ty = math.floor(top + (p.h * k - font:getHeight()) / 2 + k * 0.5)
  lg.setColor(0.36, 0.22, 0.10, 0.35 * alpha) -- encre un peu « bue » par le papier
  lg.print(label, math.floor(cx - tw / 2) + 1, ty + 1)
  if grey then lg.setColor(0.2, 0.2, 0.2, alpha) else lg.setColor(0.24, 0.12, 0.04, alpha) end
  lg.print(label, math.floor(cx - tw / 2), ty)
end

-- Invite d'action : le chat est arrêté sur un temple
function WorldMap:draw_hint()
  if not self.walker.at then return end
  local def = world_map.node_def(self.walker.at)
  if not def then return end
  local lg = love.graphics
  local safe, mm = display.safe, umm
  local font = text.scaled("normal", display.ui_scale())
  lg.setFont(font)
  -- « Le Machu Miaou » → « entrer dans le Machu Miaou », « Les Ruines… » → « dans les Ruines… »
  local name = def.name
  local art, rest = name:match("^(L[ea]s?) (.+)$")
  if art then name = art:lower() .. " " .. rest
  elseif name:match("^L'") then name = "l'" .. name:sub(3)
  else name = "le " .. name end
  local hint = "Action : entrer dans " .. name
  if def.to then hint = "Action : prendre la " .. def.name:gsub("^B", "b") end -- « prendre la barque vers… »
  local node = world_map.find_node(self.world, self.walker.at)
  if node and node.state == "closed" then hint = "Ce labyrinthe s'est écroulé" end
  local hw = font:getWidth(hint)
  local x = math.floor(safe.x + (safe.w - hw) / 2)
  local y = math.floor(safe.y + safe.h - font:getHeight() - mm(6))
  local pulse = 0.75 + 0.25 * math.sin(self.time * 4)
  lg.setColor(0, 0, 0, 0.6)
  lg.rectangle("fill", x - mm(3), y - mm(1.5), hw + mm(6), font:getHeight() + mm(3), mm(1.5))
  lg.setColor(1, 0.9, 0.5, pulse)
  lg.print(hint, x, y)
end

function WorldMap:draw_message()
  local lg = love.graphics
  local safe, mm = display.safe, umm
  if self.bubble.image and self.cat_head then
    local top = math.floor(math.max(safe.y + mm(2), (self.status_bottom or safe.y) + mm(2)))
    self.bubble:draw(self.cat_head[1], self.cat_head[2],
      { x = safe.x + mm(2), y = top, w = safe.w - mm(4), h = safe.y + safe.h - top - mm(2) })
    return
  end
  local m = self.messages[1]
  if not m then return end
  local font = text.get("normal")
  lg.setFont(font)
  local mw = font:getWidth(m)
  local x = math.floor(safe.x + (safe.w - mw) / 2)
  local y = math.floor(safe.y + mm(16))
  if self.status_bottom then y = math.max(y, math.floor(self.status_bottom + mm(2))) end
  local a = math.min(1, self.message_t * 3)
  lg.setColor(0, 0, 0, 0.6 * a)
  lg.rectangle("fill", x - mm(3), y - mm(1.5), mw + mm(6), font:getHeight() + mm(3), mm(1.5))
  lg.setColor(1, 0.9, 0.55, a)
  lg.print(m, x, y)
end

-- Zoom d'entrée : la carte (fond, brouillard, lumière, temples) est dessinée dans une image à la taille
-- de l'écran, sans haute densité, puis agrandie en pixels nets (« nearest ») autour du temple choisi,
-- qui glisse vers le centre ; éclair blanc final. Les panneaux et les commandes disparaissent.
function WorldMap:draw_enter_zoom()
  local lg = love.graphics
  local W, H = lg.getDimensions()
  local cv = self.zoom_canvas
  if not cv or cv:getWidth() ~= W or cv:getHeight() ~= H then
    cv = lg.newCanvas(W, H, { dpiscale = 1 })
    cv:setFilter("nearest", "nearest")
    self.zoom_canvas = cv
  end
  lg.push("all")
  lg.setCanvas({ cv, stencil = true })
  lg.origin()
  lg.clear(0, 0, 0, 1)
  self:draw_background()
  self:draw_fog()
  self:draw_light()
  self:draw_nodes()
  lg.setCanvas()
  lg.pop()

  local z = self.enter_zoom
  local zf = self:enter_zoom_factor()
  local c = (zf - 1) / (ENTER_ZOOM.max - 1)
  local def = world_map.node_def(z.id)
  local tx, ty = self:node_pos(def)
  local ax, ay = tx + (W / 2 - tx) * c, ty + (H / 2 - ty) * c
  lg.push("all")
  lg.origin()
  lg.clear(0, 0, 0, 1)
  lg.setColor(1, 1, 1, 1)
  lg.translate(math.floor(ax), math.floor(ay))
  lg.scale(zf, zf)
  lg.draw(cv, -tx, -ty)
  lg.origin()
  local left = ENTER_ZOOM.duration - z.t
  if left < ENTER_ZOOM.flash then -- éclair blanc final
    lg.setColor(1, 1, 1, 1 - math.max(0, left) / ENTER_ZOOM.flash)
    lg.rectangle("fill", 0, 0, W, H)
  end
  lg.pop()
end

function WorldMap:draw()
  local lg = love.graphics
  if self.enter_zoom then self:draw_enter_zoom() return end
  lg.push("all")
  lg.origin()
  self:draw_background()
  self:draw_fog()
  self:draw_light() -- lumière sur le temple choisi (les chemins ne sont plus dessinés, 20/12/2026)
  self:draw_nodes()
  self:draw_status()
  self:draw_panel()
  self:draw_message()
  self:draw_hint()
  local bf = text.get("normal")
  for _, b in ipairs(self.buttons) do
    if not (self.button_k and StoneButton.draw(b, self.button_k)) then b:draw(bf) end
  end
  lg.pop()
  self.controls:draw(nil)
end

return WorldMap
