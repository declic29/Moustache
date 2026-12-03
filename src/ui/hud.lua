-- src/ui/hud.lua — Affichage tête haute de l'exploration (Mission 06) :
-- or, clés anciennes, messages courts, et libellé du bouton contextuel.
-- Placeholders vectoriels + police par défaut (police bitmap en Mission 11).
local display = require("src.platform.display")
local text = require("src.ui.text")
local cfg = require("data.interactions")

local Hud = {}
Hud.__index = Hud

function Hud.new()
  local self = setmetatable({}, Hud)
  self.messages = {}
  return self
end

function Hud:message(str)
  -- un même message répété remet simplement son minuteur à zéro
  for _, m in ipairs(self.messages) do
    if m.text == str then m.time = cfg.message_duration; return end
  end
  table.insert(self.messages, { text = str, time = cfg.message_duration })
  while #self.messages > 3 do table.remove(self.messages, 1) end
end

function Hud:update(dt)
  for i = #self.messages, 1, -1 do
    local m = self.messages[i]
    m.time = m.time - dt
    if m.time <= 0 then table.remove(self.messages, i) end
  end
end

local function shadowed(str, x, y)
  local lg = love.graphics
  local r, g, b, a = lg.getColor()
  lg.setColor(0, 0, 0, 0.8 * a)
  lg.print(str, x + 1, y + 1)
  lg.setColor(r, g, b, a)
  lg.print(str, x, y)
end

local function key_icon(x, y, s)
  local lg = love.graphics
  lg.setColor(1.0, 0.82, 0.30, 1)
  lg.setLineWidth(math.max(1, s * 0.18))
  lg.circle("line", x + s * 0.3, y + s * 0.5, s * 0.25)
  lg.rectangle("fill", x + s * 0.5, y + s * 0.42, s * 0.5, s * 0.16)
  lg.rectangle("fill", x + s * 0.82, y + s * 0.5, s * 0.12, s * 0.25)
end

-- info : { gold = n, keys = n, secrets = "a/b" ou nil, prompt = libellé ou nil, controls = TouchControls }
function Hud:draw(info)
  local lg = love.graphics
  local safe, mm = display.safe, display.mm
  local font = text.get("normal")
  lg.push("all")
  lg.origin()
  lg.setFont(font)
  local fh = font:getHeight()

  -- Or et clés : en haut, au centre
  local parts = string.format("%d", info.gold or 0)
  local icon_w = math.floor(fh * 0.9)
  local w = icon_w + font:getWidth(parts)
  local key_w = (info.keys or 0) > 0 and (fh * 1.2 * info.keys + mm(2)) or 0
  local total = w + key_w
  local x = math.floor(safe.x + (safe.w - total) / 2)
  local y = math.floor(safe.y + mm(2))
  lg.setColor(0, 0, 0, 0.45)
  lg.rectangle("fill", x - mm(1.5), y - mm(0.8), total + mm(3), fh + mm(1.6), mm(1))
  lg.setColor(1.0, 0.85, 0.35, 1)
  lg.circle("fill", x + fh * 0.35, y + fh * 0.5, fh * 0.3)
  lg.setColor(0.6, 0.4, 0.1, 1)
  lg.circle("line", x + fh * 0.35, y + fh * 0.5, fh * 0.3)
  lg.setColor(1, 1, 1, 1)
  shadowed(parts, x + icon_w, y)
  for k = 1, info.keys or 0 do
    key_icon(x + w + mm(2) + (k - 1) * fh * 1.2, y, fh)
  end

  -- Messages : sous l'or, au centre
  local my = y + fh + mm(3)
  for _, m in ipairs(self.messages) do
    local a = math.min(1, m.time / 0.3)
    local mw = font:getWidth(m.text)
    local mx = math.floor(safe.x + (safe.w - mw) / 2)
    lg.setColor(0, 0, 0, 0.5 * a)
    lg.rectangle("fill", mx - mm(1.5), my - mm(0.5), mw + mm(3), fh + mm(1), mm(1))
    lg.setColor(1, 0.95, 0.8, a)
    shadowed(m.text, mx, my)
    my = my + fh + mm(1.5)
  end

  -- Libellé du bouton contextuel : au-dessus du bouton tactile, ou en bas au centre au clavier
  if info.prompt then
    local controls = info.controls
    local b = controls and controls.visible and controls.interact
    local label = b and info.prompt or ("E : " .. info.prompt)
    local lw = font:getWidth(label)
    local lx, ly
    if b then
      lx = math.floor(b.x - lw / 2)
      ly = math.floor(b.y - b.radius - fh - mm(1.5))
      lx = math.min(lx, math.floor(safe.x + safe.w - lw - mm(1)))
    else
      lx = math.floor(safe.x + (safe.w - lw) / 2)
      ly = math.floor(safe.y + safe.h - fh - mm(4))
    end
    lg.setColor(0, 0, 0, 0.55)
    lg.rectangle("fill", lx - mm(1.2), ly - mm(0.5), lw + mm(2.4), fh + mm(1), mm(1))
    lg.setColor(1.0, 0.86, 0.40, 1)
    shadowed(label, lx, ly)
  end
  lg.pop()
end

return Hud
