local h = require("tests.helpers")
local codec = require("src.save.codec")

local function deep_equal(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, v in pairs(a) do if not deep_equal(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

return {
  { name = "aller-retour exact (types, imbrication, caractères spéciaux)", fn = function()
    local data = {
      format = 1, name = "L'Aventurier \"test\" \\ é à ç\n\t", ok = true, no = false,
      big = 4294967295, neg = -12, float = 0.1, tiny = 1e-300,
      list = { 1, 2, { a = "x" }, "y" }, ["clé spéciale"] = 3, [10] = "dix",
      bin = string.char(0, 1, 2, 255, 34, 92),
    }
    local text = codec.encode(data)
    local back, err = codec.decode(text)
    h.is_true(back ~= nil, "décodage : " .. tostring(err))
    h.is_true(deep_equal(data, back), "données différentes après aller-retour")
  end },
  { name = "sortie déterministe (clés triées)", fn = function()
    h.is_true(codec.encode({ b = 1, a = 2, c = { z = 1, y = 2 } }) == "{a=2,b=1,c={y=2,z=1}}", codec.encode({ b = 1, a = 2, c = { z = 1, y = 2 } }))
  end },
  { name = "refuse le code et les textes invalides", fn = function()
    for _, bad in ipairs({ "os.exit()", "{a=os.exit()}", "{a=1", '{"a"}x', "{a=1,a=2}", "{a=nil}", "", "{a=1}}", '"abc' }) do
      local v = codec.decode(bad)
      h.is_true(v == nil, "accepté à tort : " .. bad)
    end
  end },
  { name = "refuse les nombres non finis à l'écriture", fn = function()
    h.is_true(not pcall(codec.encode, { x = 0 / 0 }), "NaN accepté")
    h.is_true(not pcall(codec.encode, { x = math.huge }), "infini accepté")
  end },
  { name = "texte tronqué → erreur, jamais de plantage", fn = function()
    local text = codec.encode({ a = { 1, 2, 3 }, b = "texte", c = { d = { e = true } } })
    for cut = 1, #text - 1 do
      local v = codec.decode(text:sub(1, cut))
      h.is_true(v == nil, "texte tronqué accepté à " .. cut)
    end
  end },
}
