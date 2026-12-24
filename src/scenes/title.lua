-- src/scenes/title.lua — Écran titre : Continuer, Nouvelle partie, Outils de mise au point.
local display = require("src.platform.display")
local scenes = require("src.core.scene_manager")
local text = require("src.ui.text")
local StoneButton = require("src.ui.stone_button")
local widgets = require("src.ui.widgets")
local session = require("src.progression.session")
local log = require("src.core.log")
local sfx = require("src.audio.sfx")
local music = require("src.audio.music")

local Title = {}
Title.__index = Title

-- Reprise d'un temple interrompu, sinon la carte du monde (Mission 09)
function Title.enter_current_temple(resume)
  local WorldMap = require("src.scenes.world_map")
  if resume then
    local node_id = session.profile.data.world.current_node
    WorldMap.enter_temple(node_id, resume)
  else
    scenes.switch(WorldMap.new())
  end
end

function Title.new()
  local self = setmetatable({}, Title)
  self.confirm_new = false
  self.pad_menu = true -- menus à la manette / au clavier (16/12/2026)
  self:build_buttons()
  return self
end

function Title:build_buttons()
  local profile = session.profile
  self.buttons = {}
  local function add(label, fn) -- son de validation sur chaque option (14/12/2026)
    self.buttons[#self.buttons + 1] = widgets.button({ label = label,
      on_press = function(...) sfx.play("menu_select"); return fn(...) end })
  end
  if profile:has_game() then
    add(profile:pending_suspend() and "Reprendre le temple" or "Continuer", function()
      local resume = profile:consume_suspend()
      Title.enter_current_temple(resume)
    end)
  end
  if self.confirm_new then
    add("Confirmer : nouvelle partie", function()
      profile:new_game(love.math.random(0, 2147483646)) -- choix de la graine du monde : aléatoire
      Title.enter_current_temple(nil)
    end)
    add("Annuler", function() self.confirm_new = false; self:build_buttons() end)
  else
    add("Nouvelle partie", function()
      if profile:has_game() then
        self.confirm_new = true -- l'ancienne partie reste disponible en sauvegarde de secours
        self:build_buttons()
      else
        profile:new_game(love.math.random(0, 2147483646))
        Title.enter_current_temple(nil)
      end
    end)
  end
  -- 16/12/2026 : « Temples (outil) » et « Test appareil » retirés de l'écran (outils de développement,
  -- encore accessibles au clavier : F9 et F10) ; réglage des boutons de la manette
  -- 24/12/2026 : « Options manette » devient « Commandes » (touches du clavier et boutons de la manette)
  add("Commandes", function() scenes.switch(require("src.scenes.pad_options").new()) end)
  self:layout()
  require("src.ui.menu_nav").init(self, true)
end

function Title:layout()
  local safe = display.safe
  local w = math.floor(display.mm(52))
  local h = math.floor(display.mm(10))
  local gap = math.floor(display.mm(3))
  -- Boutons « pierre orange » du menu pause (14/12/2026) : hauteur = image × facteur entier
  if StoneButton.image() then
    local k = StoneButton.scale_for(math.max(display.mm(11), safe.h * 0.085))
    self.button_k = k
    local bh, bw = StoneButton.size(k)
    h = bh
    w = math.max(bw, math.floor(display.mm(52)))
    for _, b in ipairs(self.buttons) do w = math.max(w, math.ceil(StoneButton.width_for(b.label, k))) end
    gap = math.floor(math.max(display.mm(1.5), k * 3))
  end
  local total = #self.buttons * h + (#self.buttons - 1) * gap
  local x = math.floor(safe.x + safe.w - w - display.mm(8))
  local y = math.floor(safe.y + (safe.h - total) / 2)
  for i, b in ipairs(self.buttons) do b:set_rect(x, y + (i - 1) * (h + gap), w, h) end
end

function Title:display_changed() self:layout() end

-- Musique de l'écran titre (21/12/2026, morceau du développeur) : demandée à chaque image, en boucle ;
-- fondu de sortie en quittant l'écran titre (src/audio/music.lua)
function Title:update(dt)
  music.want("title")
end

function Title:pointer_pressed(id, x, y) widgets.dispatch(self.buttons, "pointer_pressed", id, x, y) end
function Title:pointer_moved(id, x, y) widgets.dispatch(self.buttons, "pointer_moved", id, x, y) end
function Title:pointer_released(id, x, y) widgets.dispatch(self.buttons, "pointer_released", id, x, y) end
function Title:pointer_cancel_all() widgets.cancel_all(self.buttons) end

function Title:keypressed(key)
  -- outils de développement, hors de l'écran depuis le 16/12/2026
  if key == "f9" then scenes.switch(require("src.scenes.temple_viewer").new()) return end
  if key == "f10" then scenes.switch(require("src.scenes.device_test").new()) return end
  if (key == "return" or key == "kpenter") and self.buttons[1] then self.buttons[1].on_press() end
end

function Title:status_text()
  local profile = session.profile
  local info = session.load_info or {}
  local lines = {}
  if profile:has_game() then
    -- 20/12/2026 (demande du développeur) : plus de numéro du monde, d'or ni de reliques ; le cadre ne
    -- s'affiche que pour un avertissement utile
    if profile:pending_suspend() then lines[#lines + 1] = "Un temple en cours peut être repris." end
    if info.restored then lines[#lines + 1] = "Partie restaurée depuis une sauvegarde de secours." end
  elseif info.future then
    lines[#lines + 1] = "Sauvegarde créée par une version plus récente du jeu : elle n'a pas été modifiée."
  elseif info.reason and not info.empty then
    lines[#lines + 1] = "Sauvegarde illisible (mise de côté) : " .. info.reason
  end
  if self.confirm_new then
    lines[#lines + 1] = "Nouvelle partie : la partie actuelle sera remplacée (une copie de secours est conservée)."
  end
  return table.concat(lines, "\n")
end

function Title:draw()
  local lg = love.graphics
  lg.push("all")
  lg.origin()
  lg.clear(0.06, 0.09, 0.05, 1)
  local safe = display.safe
  -- Fond (14/12/2026) : illustration du développeur, qui couvre tout l'écran (recadrée si besoin)
  if self.background == nil then
    local path = "assets/gfx/title_background.jpg"
    self.background = love.filesystem.getInfo(path, "file") and love.graphics.newImage(path) or false
  end
  if self.background then
    local iw, ih = self.background:getDimensions()
    local sw, sh = display.units_w, display.units_h
    local s = math.max(sw / iw, sh / ih)
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.background, math.floor((sw - iw * s) / 2), math.floor((sh - ih * s) / 2), 0, s, s)
    -- voile sombre léger en haut à gauche, sous le logo et le texte d'état
    local vw, vh = sw * 0.45, safe.y + safe.h * 0.45
    for i = 0, 15 do
      lg.setColor(0, 0, 0, 0.022)
      lg.rectangle("fill", 0, 0, vw * (1 - i / 22), vh * (1 - i / 22))
    end
  end
  local left = math.floor(safe.x + display.mm(8))
  -- Logo du titre (illustration du développeur, 15/12/2026) en haut à gauche, sur les éboulis du fond,
  -- avec une ombre portée douce et un très léger balancement ; à défaut, le titre en lettrage BD
  if self.logo == nil then
    local path = "assets/gfx/title_logo.png"
    self.logo = love.filesystem.getInfo(path, "file") and love.graphics.newImage(path) or false
  end
  local ty
  if self.logo then
    local iw, ih = self.logo:getDimensions()
    local max_w = math.min(display.units_w * 0.37, self.buttons[1].x - left - display.mm(6))
    local sc = max_w / iw
    local lw, lh = iw * sc, ih * sc
    local t = love.timer.getTime()
    local bob = math.sin(t * 1.1) * lh * 0.012
    local rot = math.sin(t * 0.7) * 0.008
    local lx, ly = left - display.mm(1), math.floor(safe.y + display.mm(2))
    local cx, cy = lx + lw / 2, ly + lh / 2
    lg.setColor(0, 0, 0, 0.45) -- ombre portée
    lg.draw(self.logo, cx + lh * 0.03, cy + lh * 0.05 + bob, rot, sc, sc, iw / 2, ih / 2)
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.logo, cx, cy + bob, rot, sc, sc, iw / 2, ih / 2)
    ty = ly + lh
  else
    local big = love.graphics.newFont(math.floor(math.max(48, safe.h * 0.15)))
    lg.setFont(big)
    lg.setColor(0.98, 0.78, 0.30, 1)
    lg.print("Moustache et la patte du destin", left, safe.y + safe.h * 0.14)
    ty = safe.y + safe.h * 0.14 + big:getHeight()
  end
  local font = text.get("small")
  lg.setFont(font)
  local status = self:status_text()
  if status ~= "" then
  local width = math.floor(math.min(self.buttons[1].x - left - display.mm(6), display.units_w * 0.42))
  local sw_, lines = font:getWrap(status, width)
  local sy = math.floor(ty + display.mm(4))
  lg.setColor(0, 0, 0, 0.55) -- cartouche sombre : texte lisible sur l'illustration
  lg.rectangle("fill", left - display.mm(1.5), sy - display.mm(1), sw_ + display.mm(3),
    #lines * font:getHeight() + display.mm(2), display.mm(1))
  lg.setColor(0.92, 0.90, 0.84, 1)
  lg.printf(status, left, sy, width)
  end
  local bf = text.get("normal")
  for _, b in ipairs(self.buttons) do
    if not (self.button_k and StoneButton.draw(b, self.button_k)) then b:draw(bf) end
  end
  lg.pop()
end

return Title
