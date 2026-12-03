-- src/save/codec.lua — Sérialisation texte sûre (SAVE_SYSTEM.md §4.1). Lua pur.
-- Types acceptés : booléens, nombres finis, chaînes, tables (tableaux et tables à clés chaînes/entières).
-- Le décodage est un analyseur dédié : AUCUNE exécution de code (jamais load/loadstring, CLAUDE.md §5).
-- Les clés sont écrites triées : même donnée ⇒ même texte (comparaisons, tests).
local codec = {}

local MAX_DEPTH = 32

local function is_array(t)
  local n = #t
  local count = 0
  for _ in pairs(t) do count = count + 1 end
  return count == n
end

local function encode_string(s)
  return '"' .. s:gsub('[%c"\\]', function(c)
    if c == '"' then return '\\"' elseif c == '\\' then return '\\\\'
    elseif c == '\n' then return '\\n' elseif c == '\t' then return '\\t' end
    return string.format('\\%03d', c:byte())
  end) .. '"'
end

local function encode_number(n)
  if n ~= n or n == math.huge or n == -math.huge then
    error("codec : nombre non fini")
  end
  if n == math.floor(n) and math.abs(n) < 2 ^ 53 then
    return string.format("%d", n)
  end
  return string.format("%.17g", n)
end

local function key_order(a, b)
  local ta, tb = type(a), type(b)
  if ta ~= tb then return ta == "number" end
  return a < b
end

local encode_value

local function encode_table(t, depth, out)
  if depth > MAX_DEPTH then error("codec : imbrication trop profonde") end
  out[#out + 1] = "{"
  if is_array(t) then
    for i = 1, #t do
      if i > 1 then out[#out + 1] = "," end
      encode_value(t[i], depth + 1, out)
    end
  else
    local keys = {}
    for k in pairs(t) do
      local tk = type(k)
      if tk ~= "string" and tk ~= "number" then error("codec : clé de type " .. tk) end
      keys[#keys + 1] = k
    end
    table.sort(keys, key_order)
    for i, k in ipairs(keys) do
      if i > 1 then out[#out + 1] = "," end
      if type(k) == "string" and k:match("^[%a_][%w_]*$") then
        out[#out + 1] = k
      else
        out[#out + 1] = "["
        out[#out + 1] = type(k) == "string" and encode_string(k) or encode_number(k)
        out[#out + 1] = "]"
      end
      out[#out + 1] = "="
      encode_value(t[k], depth + 1, out)
    end
  end
  out[#out + 1] = "}"
end

encode_value = function(v, depth, out)
  local tv = type(v)
  if tv == "table" then encode_table(v, depth, out)
  elseif tv == "string" then out[#out + 1] = encode_string(v)
  elseif tv == "number" then out[#out + 1] = encode_number(v)
  elseif tv == "boolean" then out[#out + 1] = v and "true" or "false"
  else error("codec : type non sérialisable " .. tv) end
end

function codec.encode(value)
  local out = {}
  encode_value(value, 0, out)
  return table.concat(out)
end

-- Décodage -------------------------------------------------------------------

function codec.decode(text)
  if type(text) ~= "string" then return nil, "texte attendu" end
  local pos, len = 1, #text

  local function fail(msg)
    error({ codec_error = string.format("%s (position %d)", msg, pos) }, 0)
  end
  local function skip()
    pos = text:find("[^ \t\r\n]", pos) or (len + 1)
  end

  local parse_value

  local function parse_string()
    pos = pos + 1 -- guillemet ouvrant
    local parts = {}
    while true do
      local c = text:sub(pos, pos)
      if c == "" then fail("chaîne non terminée") end
      if c == '"' then pos = pos + 1; break end
      if c == "\\" then
        local e = text:sub(pos + 1, pos + 1)
        if e == "n" then parts[#parts + 1] = "\n"; pos = pos + 2
        elseif e == "t" then parts[#parts + 1] = "\t"; pos = pos + 2
        elseif e == '"' or e == "\\" then parts[#parts + 1] = e; pos = pos + 2
        elseif e:match("%d") then
          local digits = text:match("^%d%d%d", pos + 1)
          if not digits or tonumber(digits) > 255 then fail("échappement invalide") end
          parts[#parts + 1] = string.char(tonumber(digits)); pos = pos + 4
        else fail("échappement invalide") end
      else
        local stop = text:find('["\\]', pos) or (len + 1)
        parts[#parts + 1] = text:sub(pos, stop - 1)
        pos = stop
      end
    end
    return table.concat(parts)
  end

  local function parse_number()
    local s = text:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
    if not s or s == "" or s == "-" then fail("nombre invalide") end
    local n = tonumber(s)
    if not n or n ~= n or n == math.huge or n == -math.huge then fail("nombre invalide") end
    pos = pos + #s
    return n
  end

  local function parse_table(depth)
    if depth > MAX_DEPTH then fail("imbrication trop profonde") end
    pos = pos + 1 -- accolade ouvrante
    local t, n = {}, 0
    skip()
    if text:sub(pos, pos) == "}" then pos = pos + 1; return t end
    while true do
      skip()
      local c = text:sub(pos, pos)
      local key
      if c == "[" then
        pos = pos + 1; skip()
        local kc = text:sub(pos, pos)
        if kc == '"' then key = parse_string() else key = parse_number() end
        skip()
        if text:sub(pos, pos) ~= "]" then fail("] attendu") end
        pos = pos + 1; skip()
        if text:sub(pos, pos) ~= "=" then fail("= attendu") end
        pos = pos + 1
      else
        local ident = text:match("^[%a_][%w_]*", pos)
        if ident and ident ~= "true" and ident ~= "false" then
          local after = text:find("[^ \t\r\n]", pos + #ident)
          if after and text:sub(after, after) == "=" then
            key = ident
            pos = after + 1
          end
        end
      end
      skip()
      local v = parse_value(depth + 1)
      if key == nil then
        n = n + 1
        t[n] = v
      else
        if t[key] ~= nil then fail("clé en double") end
        t[key] = v
      end
      skip()
      local sep = text:sub(pos, pos)
      if sep == "," then pos = pos + 1
      elseif sep == "}" then pos = pos + 1; return t
      else fail(", ou } attendu") end
    end
  end

  parse_value = function(depth)
    skip()
    local c = text:sub(pos, pos)
    if c == "{" then return parse_table(depth)
    elseif c == '"' then return parse_string()
    elseif c == "-" or c:match("%d") then return parse_number()
    elseif text:sub(pos, pos + 3) == "true" then pos = pos + 4; return true
    elseif text:sub(pos, pos + 4) == "false" then pos = pos + 5; return false
    end
    fail("valeur attendue")
  end

  local ok, result = pcall(function()
    local v = parse_value(0)
    skip()
    if pos <= len then fail("données en trop") end
    return v
  end)
  if ok then return result end
  if type(result) == "table" and result.codec_error then return nil, result.codec_error end
  return nil, tostring(result)
end

return codec
