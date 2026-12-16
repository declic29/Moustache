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
  scenes.switch(require("src.scenes.movement_test").new({
    temple = temple, entry = entry, resume = resume,
    exit_label = "Retour à la carte",
    on_exit = function(info) WorldMap.arrive(node_id, info) end,
  }))
end

-- Retour sur la carte depuis le temple du nœud ; info : { exit, escaped } (voir world_map.leave_temple)
function WorldMap.arrive(node_id, info)
  local out = session.profile:leave_temple(node_id, info or {})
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
  self.world_def = world_map.world_def("jungle")
  if self.world_def.image and love.filesystem.getInfo(self.world_def.image, "file") then
    self.image = love.graphics.newImage(self.world_def.image)
    self.image:setFilter("linear", "linear")
    if self.world_def.background and love.filesystem.getInfo(self.world_def.background, "file") then
      self.background = love.graphics.newImage(self.world_def.background)
      self.background:setFilter("linear", "linear")
    end
  end
  self.icons = love.graphics.newImage("assets/gfx/map_icons.png")
  self.icons:setFilter("nearest", "nearest")
  self.icon_quads = {}
  for i = 1, 4 do self.icon_quads[i] = love.graphics.newQuad((i - 1) * 24, 0, 24, 24, self.icons:getDimensions()) end
  self.glow = WorldMap.make_glow()
  self.hole = WorldMap.make_glow(true)
  -- Animation d'arrivée et messages
  self.reveal_at = {}
  self.messages = {}
  local out = options.arrival
  if out then
    for _, id in ipairs(out.revealed or {}) do
      self.reveal_at[id] = 0.4
      local d = world_map.node_def(id)
      self.messages[#self.messages + 1] = "Je vois un nouveau temple : " .. d.name .. " !"
    end
    if out.hidden then
      self.reveal_at[out.hidden] = 0.4
      self.messages[#self.messages + 1] = "J'ai les 5 fragments ! Un temple caché apparaît : "
        .. world_map.node_def(out.hidden).name .. " !"
    end
    if out.next_world then
      self.messages[#self.messages + 1] = out.next_world.name .. " : un nouveau monde m'attend… (à venir)"
    end
    if out.badge then
      self.messages[#self.messages + 1] = "Badge « 9 vies » ! J'ai traversé la jungle sans perdre une seule vie !"
    end
    for _, o in ipairs(out.outfits or {}) do
      self.messages[#self.messages + 1] = "J'ai gagné une nouvelle tenue : " .. o.name .. " !"
    end
    if #self.messages == 0 and options.from and out.world_done then
      self.messages[#self.messages + 1] = "J'ai réussi tous les temples de la jungle !"
    end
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
  if self.sprite then self.sprite:set_garments(self.progression.garments) end -- vêtements portés
  self.cat = Player.new(0, 0)
  self.cat.facing = 3
  self.controls = TouchControls.new({ items = false })
  self.buttons = {
    widgets.button({ label = "Titre", on_press = function()
      scenes.switch(require("src.scenes.title").new())
    end }),
  }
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
  self.controls:cancel_all()
  actions.reset()
end

function WorldMap:resume() actions.reset() end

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
  -- « Titre » en haut à droite (le bas droit est au bouton d'action)
  self.buttons[1]:set_rect(math.floor(safe.x + safe.w - bw - mm(4)), math.floor(safe.y + mm(4)), bw, bh)
  if self.controls then self.controls:layout() end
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
  WorldMap.enter_temple(node.id, nil)
end

function WorldMap:update(dt)
  self.time = self.time + dt
  self.bubble:update(dt)
  for id, t in pairs(self.reveal_at) do self.reveal_at[id] = t + dt end -- avance : ordre sans effet
  if #self.messages > 0 then
    self.message_t = self.message_t + dt
    if self.message_t > MESSAGE_TIME and #self.messages > 1 then
      table.remove(self.messages, 1)
      self.message_t = 0
    end
  end
  -- Marche sur les chemins balisés (joystick, flèches)
  local ix, iy = actions.move_x(), actions.move_y()
  local mdx, mdy, arrived = self.walker:update(dt, ix, iy, self.world.paths,
    function(a, b) return self:route(a, b) end, WALK_SPEED * self:walk_scale())
  local cat = self.cat
  if dt > 0 and (mdx ~= 0 or mdy ~= 0) then
    local k = self.map_rect.s * 1 / self.icon_k -- pixels de la carte → pixels du sprite
    cat.vx, cat.vy = mdx / dt * k, mdy / dt * k
    cat.distance = cat.distance + math.sqrt(mdx * mdx + mdy * mdy) * k
    local len = math.sqrt(mdx * mdx + mdy * mdy)
    cat:update_facing(mdx / len, mdy / len)
  else
    cat.vx, cat.vy = 0, 0
  end
  if arrived then
    session.profile:travel(arrived)
    self.message_t = math.max(self.message_t, MESSAGE_TIME) -- le message suivant peut passer
  end
  self.selected = self.walker:nearest()
  self:update_scroll(dt)
  if actions.consume("interact") then self:enter_selected() end
  if actions.consume("pause") then scenes.switch(require("src.scenes.title").new()) end
end

function WorldMap:keypressed(key)
  if key == "return" or key == "kpenter" or key == "space" then self:enter_selected()
  elseif key == "escape" then scenes.switch(require("src.scenes.title").new()) end
end

function WorldMap:pointer_pressed(id, x, y)
  if widgets.dispatch(self.buttons, "pointer_pressed", id, x, y) then return end
  self.controls:pointer_pressed(id, x, y)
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
  for _, p in ipairs(self.world.paths) do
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
  for _, wd in ipairs(world_map.data.worlds) do
    if self.world.announced[wd.id] then
      local x, y = self:sign_pos()
      hole(x, y, base)
    end
  end
  for _, p in ipairs(self.world.paths) do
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
    if self.image then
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
    self:draw_scroll(def.name, x, label_top[n.id] or (y + 3 * k), alpha)
    lg.setFont(font)
  end
  -- Monde suivant annoncé : panneau au bord droit
  for _, w in ipairs(world_map.data.worlds) do
    if self.world.announced[w.id] then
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
    local r = self.map_rect
    local x, y = r.x + mx * r.s, r.y + my * r.s
    if self.walker.at then x, y = x + 13 * k, y + 2 * k end -- arrêté : à côté de l'entrée du temple
    self.sprite:draw(x, y, self.cat, self.time, k)
    self.cat_head = { x + 4 * k, y - 34 * k }
  end
end

-- Panneau du haut : monde, fragments, vies, badge, tenues
function WorldMap:draw_status()
  local lg = love.graphics
  local safe, mm = display.safe, display.mm
  local font = text.get("normal")
  lg.setFont(font)
  local prog = self.progression
  local world_id = self.world_def.id
  local lives = session.profile:lives(world_id, dcfg.health.lives_per_world)
  local badge = (prog.badges and prog.badges[world_id]) and "gagné"
    or (prog.badges_lost and prog.badges_lost[world_id]) and "perdu" or "en jeu"
  local outfits = #(prog.outfits or {})
  local line = string.format("%s   Fragments : %d/%d   Vies : %d   Badge 9 vies : %s   Tenues : %d/%d",
    self.world_def.name, world_map.fragments(prog, world_id), self.world_def.hidden.fragments or 5,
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
  local safe, mm = display.safe, display.mm
  local node = world_map.find_node(self.world, self.selected)
  if not node or node.state == "hidden" then return end
  local def = world_map.node_def(node.id)
  local entry = session.profile:find_temple_entry(node.temple_key)
  local lines = {}
  lines[#lines + 1] = "Difficulté " .. def.difficulty .. "/5"
  if node.state == "done" then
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
  if entry then
    local p = entry.progress or {}
    lines[#lines + 1] = string.format("Sorties trouvées : %d   Fragment : %s   Relique : %s",
      #(p.exits_discovered or {}), p.fragment_taken and "oui" or "non",
      (#(p.relics_taken or {}) > 0) and "oui" or "non")
  end
  local _, bd = self:scroll_assets()
  local title_font, font = bd, text.get("small") -- nom du temple en lettrage BD (15/12/2026)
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
  local size = math.floor(math.max(18, display.mm(3.6), display.units_h * 0.03) + 0.5)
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

function WorldMap:draw_scroll(label, cx, top, alpha)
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
  local x = math.floor(cx - total / 2)
  top = math.floor(top)
  lg.setColor(0, 0, 0, 0.3 * alpha) -- ombre portée sur la carte
  lg.rectangle("fill", x + 2 * k, top + 3 * k, total - k, (p.h - 1) * k, 2 * k)
  lg.setColor(1, 1, 1, alpha)
  lg.draw(p.img, p.l, x, top, 0, k, k)
  lg.draw(p.img, p.m, x + PARCH_CAP_L * k, top, 0, mid_w / (p.w - PARCH_CAP_L - PARCH_CAP_R), k)
  lg.draw(p.img, p.r, x + PARCH_CAP_L * k + mid_w, top, 0, k, k)
  lg.setFont(font)
  local ty = math.floor(top + (p.h * k - font:getHeight()) / 2 + k * 0.5)
  lg.setColor(0.36, 0.22, 0.10, 0.35 * alpha) -- encre un peu « bue » par le papier
  lg.print(label, math.floor(cx - tw / 2) + 1, ty + 1)
  lg.setColor(0.24, 0.12, 0.04, alpha)
  lg.print(label, math.floor(cx - tw / 2), ty)
end

-- Invite d'action : le chat est arrêté sur un temple
function WorldMap:draw_hint()
  if not self.walker.at then return end
  local def = world_map.node_def(self.walker.at)
  if not def then return end
  local lg = love.graphics
  local safe, mm = display.safe, display.mm
  local font = text.get("normal")
  lg.setFont(font)
  -- « Le Machu Miaou » → « entrer dans le Machu Miaou », « Les Ruines… » → « dans les Ruines… »
  local name = def.name
  local art, rest = name:match("^(L[ea]s?) (.+)$")
  if art then name = art:lower() .. " " .. rest
  elseif name:match("^L'") then name = "l'" .. name:sub(3)
  else name = "le " .. name end
  local hint = "Action : entrer dans " .. name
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
  local safe, mm = display.safe, display.mm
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

function WorldMap:draw()
  local lg = love.graphics
  lg.push("all")
  lg.origin()
  self:draw_background()
  self:draw_fog()
  self:draw_paths()
  self:draw_nodes()
  self:draw_status()
  self:draw_panel()
  self:draw_message()
  self:draw_hint()
  local bf = text.get("normal")
  for _, b in ipairs(self.buttons) do b:draw(bf) end
  lg.pop()
  self.controls:draw(nil)
end

return WorldMap
