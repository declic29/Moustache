-- src/scenes/world_map.lua — Scène de la carte du monde (Mission 09, GDD §2 bis).
-- Brouillard : seuls les temples découverts (et les chemins tracés par les sorties) sont visibles.
-- Toucher un temple le sélectionne, « Entrer » y fait entrer le chat ; voyage libre (D12).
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

local WorldMap = {}
WorldMap.__index = WorldMap

local REVEAL_TIME = 1.6   -- s : ouverture du brouillard sur un temple découvert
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
      self.messages[#self.messages + 1] = "Nouveau temple découvert : " .. d.name
    end
    if out.hidden then
      self.reveal_at[out.hidden] = 0.4
      self.messages[#self.messages + 1] = "Les 5 fragments réunis ! Un temple caché apparaît : "
        .. world_map.node_def(out.hidden).name
    end
    if out.next_world then
      self.messages[#self.messages + 1] = out.next_world.name .. " : un nouveau monde t'attend… (à venir)"
    end
    if out.badge then
      self.messages[#self.messages + 1] = "Badge « 9 vies » gagné : la jungle sans perdre une seule vie !"
    end
    for _, o in ipairs(out.outfits or {}) do
      self.messages[#self.messages + 1] = "Nouvelle tenue gagnée : " .. o.name
    end
    if #self.messages == 0 and options.from and out.world_done then
      self.messages[#self.messages + 1] = "Tous les temples de la jungle sont réussis !"
    end
  else
    self.messages[1] = "Choisis un temple et entre !"
  end
  self.message_t = 0
  self.selected = self.world.current_node
  local first_new = out and (out.revealed and out.revealed[1] or out.hidden)
  if first_new then self.selected = first_new end
  self.buttons = {
    widgets.button({ label = "Entrer", on_press = function() self:enter_selected() end }),
    widgets.button({ label = "Titre", on_press = function()
      scenes.switch(require("src.scenes.title").new())
    end }),
  }
  self:layout()
  return self
end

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
  -- Image de la carte : couvre l'écran (proportions conservées), centrée
  local iw, ih = 1920, 1080
  if self.image then iw, ih = self.image:getDimensions() end
  local s = math.max(w / iw, h / ih)
  self.map_rect = { x = (w - iw * s) / 2, y = (h - ih * s) / 2, w = iw * s, h = ih * s, s = s }
  self.icon_k = math.max(2, math.floor(mm(9) / 24))
  local bw, bh, gap = math.floor(mm(30)), math.floor(mm(10)), math.floor(mm(3))
  local bx = math.floor(safe.x + safe.w - bw - mm(4))
  local by = math.floor(safe.y + safe.h - bh - mm(4))
  self.buttons[1]:set_rect(bx, by - bh - gap, bw, bh)
  self.buttons[2]:set_rect(bx, by, bw, bh)
end

function WorldMap:display_changed() self:layout() end

-- Panneau « monde suivant » : au bord droit de la carte, dans l'écran
function WorldMap:sign_pos()
  local x = self.map_rect.x + 0.95 * self.map_rect.w
  local y = self.map_rect.y + 0.18 * self.map_rect.h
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

function WorldMap:enter_selected()
  local node = world_map.find_node(self.world, self.selected)
  if not node or node.state == "hidden" then return end
  WorldMap.enter_temple(node.id, nil)
end

function WorldMap:update(dt)
  self.time = self.time + dt
  for id, t in pairs(self.reveal_at) do self.reveal_at[id] = t + dt end -- avance : ordre sans effet
  if #self.messages > 0 then
    self.message_t = self.message_t + dt
    if self.message_t > MESSAGE_TIME and #self.messages > 1 then
      table.remove(self.messages, 1)
      self.message_t = 0
    end
  end
  local node = world_map.find_node(self.world, self.selected)
  self.buttons[1].enabled = node ~= nil and node.state ~= "hidden"
end

function WorldMap:select_step(step)
  local list = self:visible_nodes()
  if #list == 0 then return end
  local idx = 1
  for i, n in ipairs(list) do if n.id == self.selected then idx = i end end
  self.selected = list[(idx - 1 + step) % #list + 1].id
end

function WorldMap:keypressed(key)
  if key == "right" or key == "down" or key == "d" or key == "s" then self:select_step(1)
  elseif key == "left" or key == "up" or key == "a" or key == "w" or key == "q" or key == "z" then self:select_step(-1)
  elseif key == "return" or key == "kpenter" or key == "e" or key == "space" then self:enter_selected()
  elseif key == "escape" then scenes.switch(require("src.scenes.title").new()) end
end

function WorldMap:pointer_pressed(id, x, y)
  if widgets.dispatch(self.buttons, "pointer_pressed", id, x, y) then return end
  -- Toucher un temple : sélection (deuxième toucher : entrer). « enter » est réservé au gestionnaire de scènes.
  local r = 12 * self.icon_k
  for _, n in ipairs(self:visible_nodes()) do
    local def = world_map.node_def(n.id)
    local nx, ny = self:node_pos(def)
    if (x - nx) ^ 2 + (y - ny) ^ 2 <= r * r then
      if self.selected == n.id then self:enter_selected() else self.selected = n.id end
      return
    end
  end
end
function WorldMap:pointer_moved(id, x, y) widgets.dispatch(self.buttons, "pointer_moved", id, x, y) end
function WorldMap:pointer_released(id, x, y) widgets.dispatch(self.buttons, "pointer_released", id, x, y) end
function WorldMap:pointer_cancel_all() widgets.cancel_all(self.buttons) end

-- Dessin -----------------------------------------------------------------------------

function WorldMap:draw_background()
  local lg = love.graphics
  local r = self.map_rect
  if self.image then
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
    local a, b = world_map.node_def(p[1]), world_map.node_def(p[2])
    if a and b then
      local ax, ay = self:node_pos(a)
      local bx, by = self:node_pos(b)
      local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
      local n = math.max(2, math.floor(len / display.mm(3)))
      local grow = math.min(1, (self.reveal_at[p[2]] or REVEAL_TIME) / REVEAL_TIME)
      for i = 1, n - 1 do
        local t = i / n
        if t <= grow then
          lg.setColor(0.12, 0.08, 0.04, 0.7)
          lg.rectangle("fill", ax + (bx - ax) * t - dot / 2 + 1, ay + (by - ay) * t - dot / 2 + 1, dot, dot)
          lg.setColor(0.98, 0.86, 0.55, 1)
          lg.rectangle("fill", ax + (bx - ax) * t - dot / 2, ay + (by - ay) * t - dot / 2, dot, dot)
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
  lg.clear(0.02, 0.035, 0.02, 0.93)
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
    local a, b = world_map.node_def(p[1]), world_map.node_def(p[2])
    local ax, ay = self:node_pos(a)
    local bx, by = self:node_pos(b)
    local n = 12
    local grow = math.min(1, (self.reveal_at[p[2]] or REVEAL_TIME) / REVEAL_TIME)
    for i = 1, n - 1 do
      local t = i / n
      if t <= grow then hole(ax + (bx - ax) * t, ay + (by - ay) * t, display.mm(9)) end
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
    lg.setColor(1, 1, 1, alpha)
    local bob = (t and t < REVEAL_TIME) and math.floor(math.sin(t * 10) * k) or 0
    lg.draw(self.icons, self.icon_quads[icon], math.floor(x - 12 * k), math.floor(y - 20 * k + bob), 0, k, k)
    -- nom sous le temple
    local name = def.name
    local nw = font:getWidth(name)
    lg.setColor(0, 0, 0, 0.55 * alpha)
    lg.rectangle("fill", x - nw / 2 - display.mm(1), y + 4 * k, nw + display.mm(2), font:getHeight() + display.mm(0.6), display.mm(0.8))
    lg.setColor(1, 0.95, 0.8, alpha)
    lg.print(name, math.floor(x - nw / 2), math.floor(y + 4 * k + display.mm(0.3)))
  end
  -- Monde suivant annoncé : panneau au bord droit
  for _, w in ipairs(world_map.data.worlds) do
    if self.world.announced[w.id] then
      local x, y = self:sign_pos()
      lg.setColor(1, 1, 1, 1)
      lg.draw(self.icons, self.icon_quads[4], math.floor(x - 12 * k), math.floor(y - 20 * k), 0, k, k)
      local label = w.name .. " (à venir)"
      local lw = font:getWidth(label)
      lg.setColor(0, 0, 0, 0.6)
      lg.rectangle("fill", x - lw - display.mm(1), y + 4 * k, lw + display.mm(2), font:getHeight() + display.mm(0.6), display.mm(0.8))
      lg.setColor(0.85, 0.85, 1, 1)
      lg.print(label, math.floor(x - lw), math.floor(y + 4 * k + display.mm(0.3)))
    end
  end
  -- Le chat sur le temple où il se trouve
  local cur = world_map.node_def(self.world.current_node)
  if cur and self.hud.portraits then
    local x, y = self:node_pos(cur)
    local pk = math.max(1, math.floor(k / 2))
    local q = self.hud.portrait_quads.neutral or select(2, next(self.hud.portrait_quads))
    if q then
      local hop = math.floor(math.abs(math.sin(self.time * 3)) * 2 * pk)
      lg.setColor(1, 1, 1, 1)
      lg.draw(self.hud.portraits, q, math.floor(x + 6 * k), math.floor(y - 26 * k - hop), 0, pk, pk)
    end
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
  local title_font, font = text.get("normal"), text.get("small")
  local w = 0
  for _, l in ipairs(lines) do w = math.max(w, font:getWidth(l)) end
  w = math.max(w, title_font:getWidth(def.name)) + mm(8)
  local h = title_font:getHeight() + #lines * (font:getHeight() + mm(0.5)) + mm(6)
  local x = math.floor(safe.x + mm(3))
  local y = math.floor(safe.y + safe.h - h - mm(3))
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

function WorldMap:draw_message()
  local m = self.messages[1]
  if not m then return end
  local lg = love.graphics
  local safe, mm = display.safe, display.mm
  local font = text.get("normal")
  lg.setFont(font)
  local mw = font:getWidth(m)
  local x = math.floor(safe.x + (safe.w - mw) / 2)
  local y = math.floor(safe.y + mm(16))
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
  local bf = text.get("normal")
  for _, b in ipairs(self.buttons) do b:draw(bf) end
  lg.pop()
end

return WorldMap
