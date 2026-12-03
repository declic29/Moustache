-- src/core/rng.lua — Générateur pseudo-aléatoire déterministe en Lua pur (GAME_RULES.md §3).
-- Algorithme : xoshiro128** (32 bits). Initialisation : splitmix32 à partir d'une graine 32 bits.
-- Indépendant de LÖVE (love.math.random pourrait changer entre versions) et identique sur
-- toutes les plateformes : uniquement des opérations entières exactes sur des doubles (< 2^53)
-- et la bibliothèque `bit` de LuaJIT, dont les résultats signés sont ramenés dans [0, 2^32).
-- NE PAS MODIFIER sans incrémenter GENERATOR_VERSION (src/gen/generator.lua).
local bit = require("bit")
local bxor, band, bor, lshift, rshift = bit.bxor, bit.band, bit.bor, bit.lshift, bit.rshift

local TWO32 = 4294967296
local floor = math.floor

local rng = {}

-- Ramène un entier dans [0, 2^32)
local function u32(x)
  return x % TWO32
end

-- Multiplication modulo 2^32 sans perte de précision (découpage en moitiés de 16 bits)
local function mul32(a, b)
  local alo, ahi = a % 65536, floor(a / 65536)
  local blo, bhi = b % 65536, floor(b / 65536)
  return (alo * blo + ((ahi * blo + alo * bhi) % 65536) * 65536) % TWO32
end
rng.mul32 = mul32

local function rotl(x, k)
  return u32(bor(lshift(x, k), rshift(x, 32 - k)))
end

local function xor32(a, b) return u32(bxor(a, b)) end

-- Mélange final de MurmurHash3 (fmix32)
local function fmix32(h)
  h = xor32(h, u32(rshift(h, 16)))
  h = mul32(h, 0x85EBCA6B)
  h = xor32(h, u32(rshift(h, 13)))
  h = mul32(h, 0xC2B2AE35)
  h = xor32(h, u32(rshift(h, 16)))
  return h
end

-- hash32(...) : combine des entiers et des chaînes en un entier 32 bits stable.
-- Usage : temple_seed = rng.hash32(world_seed, node_id, "temple")
function rng.hash32(...)
  local h = 0x9E3779B9
  local n = select("#", ...)
  for i = 1, n do
    local v = select(i, ...)
    if type(v) == "string" then
      for c = 1, #v do
        h = fmix32(xor32(h, v:byte(c)) + c)
      end
    else
      h = fmix32(xor32(h, u32(floor(v))))
    end
    h = u32(h + i)
  end
  return fmix32(h)
end

local Rng = {}
Rng.__index = Rng

-- splitmix32 : remplit l'état à partir de la graine
local function splitmix32(state)
  state = u32(state + 0x9E3779B9)
  local z = state
  z = mul32(xor32(z, u32(rshift(z, 16))), 0x85EBCA6B)
  z = mul32(xor32(z, u32(rshift(z, 13))), 0xC2B2AE35)
  z = xor32(z, u32(rshift(z, 16)))
  return state, z
end

function rng.new(seed)
  local self = setmetatable({}, Rng)
  local st = u32(floor(seed or 0))
  local s = {}
  for i = 1, 4 do
    st, s[i] = splitmix32(st)
  end
  if s[1] == 0 and s[2] == 0 and s[3] == 0 and s[4] == 0 then
    s[1] = 1 -- l'état nul est interdit pour xoshiro
  end
  self.s = s
  return self
end

-- Entier uniforme dans [0, 2^32)
function Rng:next_u32()
  local s = self.s
  local result = mul32(rotl(mul32(s[2], 5), 7), 9)
  local t = u32(lshift(s[2], 9))
  s[3] = xor32(s[3], s[1])
  s[4] = xor32(s[4], s[2])
  s[2] = xor32(s[2], s[3])
  s[1] = xor32(s[1], s[4])
  s[3] = xor32(s[3], t)
  s[4] = rotl(s[4], 11)
  return result
end

-- Entier uniforme dans [a, b] (inclus), sans biais (rejet)
function Rng:int(a, b)
  assert(b >= a, "rng:int : intervalle vide")
  local range = b - a + 1
  if range == 1 then return a end
  local limit = TWO32 - (TWO32 % range)
  local x
  repeat
    x = self:next_u32()
  until x < limit
  return a + x % range
end

-- Réel dans [0, 1). À n'utiliser que pour des comparaisons de probabilité.
function Rng:float()
  return self:next_u32() / TWO32
end

-- Vrai avec une probabilité p exprimée en pour mille (entier) : évite les flottants dans les décisions.
function Rng:chance_permille(p)
  return self:int(0, 999) < p
end

function Rng:pick(list)
  return list[self:int(1, #list)]
end

-- Mélange de Fisher-Yates, en place
function Rng:shuffle(list)
  for i = #list, 2, -1 do
    local j = self:int(1, i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end

-- Sous-générateur indépendant (un par sous-système, GAME_RULES.md §3.2)
function Rng:derive(label)
  return rng.new(rng.hash32(self:next_u32(), label))
end

return rng
