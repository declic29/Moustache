-- src/progression/market.lua — Marché de la carte du monde (23/12/2026). Lua pur, testé.
-- Sauvegarde (progression de la partie) :
--   progression.spent  : pièces déjà dépensées ; la bourse = gold_total - spent (gold_total reste l'or
--                        ramassé depuis le début, affiché dans les tableaux de fin) ;
--   progression.market : { bought = { id = nombre d'achats }, bag = { id = true } } : objets achetés,
--                        en attente du prochain labyrinthe (un de chaque au plus).
local cfg = require("data.market")

local market = {}

market.items = cfg.items
local BY_ID = {}
for _, it in ipairs(cfg.items) do BY_ID[it.id] = it end
market.by_id = BY_ID

local function state(prog)
  prog.market = prog.market or {}
  prog.market.bought = prog.market.bought or {}
  prog.market.bag = prog.market.bag or {}
  return prog.market
end

function market.purse(prog)
  return math.max(0, (prog.gold_total or 0) - (prog.spent or 0))
end

function market.price(prog, id)
  local it = BY_ID[id]
  return it.price + it.step * (state(prog).bought[id] or 0)
end

function market.has(prog, id) return state(prog).bag[id] == true end

-- ctx : { world, max_lives } (pour la vie). Retourne true, ou false et la raison :
-- "owned" (déjà dans le sac), "full" (9 vies), "poor" (pas assez de pièces)
function market.can_buy(prog, id, ctx)
  local it = BY_ID[id]
  if not it then return false, "unknown" end
  if id == "life" then
    local lives = prog.lives and prog.lives[ctx.world]
    if lives == nil or lives >= ctx.max_lives then return false, "full" end
  elseif state(prog).bag[id] then
    return false, "owned"
  end
  if market.purse(prog) < market.price(prog, id) then return false, "poor" end
  return true
end

-- Achat : paie, fait monter le prix, range l'objet dans le sac (la vie est ajoutée tout de suite).
function market.buy(prog, id, ctx)
  local ok, why = market.can_buy(prog, id, ctx)
  if not ok then return false, why end
  local price = market.price(prog, id)
  local st = state(prog)
  prog.spent = (prog.spent or 0) + price
  st.bought[id] = (st.bought[id] or 0) + 1
  if id == "life" then
    prog.lives[ctx.world] = prog.lives[ctx.world] + 1
  else
    st.bag[id] = true
  end
  return true, price
end

-- Entrée dans un labyrinthe : vide le sac et retourne ce qu'il contenait
-- { antidote = 1, seconds = 30, compass = true, map_time = 120 } (champs absents si non achetés).
-- keep (facultatif) : objets laissés dans le sac (la boussole dans un labyrinthe bonus, sans artefact).
function market.take(prog, keep)
  local st = state(prog)
  keep = keep or {}
  local out, any = {}, false
  local function grab(id) if st.bag[id] and not keep[id] then st.bag[id] = nil; return true end end
  if grab("antidote") then out.antidote = 1; any = true end
  if grab("hourglass") then out.seconds = BY_ID.hourglass.seconds; any = true end
  if grab("compass") then out.compass = true; any = true end
  if grab("map") then out.map_time = BY_ID.map.duration; any = true end
  return any and out or nil
end

return market
