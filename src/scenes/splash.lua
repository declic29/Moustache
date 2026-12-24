-- src/scenes/splash.lua — Écran d'ouverture (24/12/2026, demande du développeur) : logo « Oxy Game »
-- au milieu sur fond noir, apparition en fondu (3 s), un instant affiché, puis disparition en fondu,
-- avant l'écran titre. Toucher l'écran / une touche : passe directement à l'écran titre.
local scenes = require("src.core.scene_manager")
local display = require("src.platform.display")

local Splash = {}
Splash.__index = Splash

local FADE_IN, HOLD, FADE_OUT = 3.0, 1.0, 1.5

function Splash.new()
  local self = setmetatable({}, Splash)
  self.pausable = false
  self.t = 0
  local path = "assets/gfx/splash_oxy_game.png"
  if love.filesystem.getInfo(path, "file") then
    self.logo = love.graphics.newImage(path)
    self.logo:setFilter("linear", "linear")
  end
  return self
end

function Splash:done()
  if self.left then return end
  self.left = true
  scenes.switch(require("src.scenes.title").new())
end

function Splash:update(dt)
  -- dt plafonné : le chargement de la première image ne doit pas « sauter » le fondu
  self.t = self.t + math.min(dt, 1 / 20)
  if not self.logo or self.t >= FADE_IN + HOLD + FADE_OUT then self:done() end
end

function Splash:pointer_pressed() self:done() end
function Splash:keypressed() self:done() end
function Splash:gamepadpressed() self:done() end

function Splash:draw()
  local lg = love.graphics
  lg.clear(0, 0, 0, 1)
  if not self.logo then return end
  local t = self.t
  local a
  if t < FADE_IN then a = t / FADE_IN
  elseif t < FADE_IN + HOLD then a = 1
  else a = math.max(0, 1 - (t - FADE_IN - HOLD) / FADE_OUT) end
  a = a * a * (3 - 2 * a) -- fondu doux
  local W, H = lg.getDimensions()
  local safe = display.safe
  local iw, ih = self.logo:getDimensions()
  local s = math.min(safe.w * 0.6 / iw, safe.h * 0.62 / ih)
  lg.setColor(1, 1, 1, a)
  lg.draw(self.logo, W / 2, H / 2, 0, s, s, iw / 2, ih / 2)
  lg.setColor(1, 1, 1, 1)
end

return Splash
