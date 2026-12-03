-- src/save/backend_memory.lua — Faux disque en mémoire pour les tests (Lua pur).
-- L'empreinte n'est pas un SHA-256 mais un hachage stable suffisant pour détecter une altération.
local rng = require("src.core.rng")

local Memory = {}
Memory.__index = Memory

function Memory.new()
  return setmetatable({ files = {}, clock = 1000000, fail_writes = false }, Memory)
end

function Memory:read(path) return self.files[path] end

function Memory:write(path, content)
  if self.fail_writes then return false, "écriture impossible (simulée)" end
  self.files[path] = content
  return true
end

function Memory:remove(path) self.files[path] = nil; return true end

function Memory:list(dir)
  local items = {}
  local prefix = dir .. "/"
  for path in pairs(self.files) do
    if path:sub(1, #prefix) == prefix and not path:sub(#prefix + 1):find("/") then
      items[#items + 1] = path:sub(#prefix + 1)
    end
  end
  table.sort(items)
  return items
end

function Memory:hash(content)
  local h = 0
  for i = 1, #content, 97 do h = rng.hash32(h, content:sub(i, i + 96)) end
  return string.format("%08x%08x", h, rng.hash32(h, #content))
end

function Memory:compress(content) return content end
function Memory:decompress(text) return text end
function Memory:time() self.clock = self.clock + 1; return self.clock end

-- Interface identique à backend_love (appel par « . »)
function Memory:as_backend()
  local m = self
  return {
    read = function(p) return m:read(p) end,
    write = function(p, c) return m:write(p, c) end,
    remove = function(p) return m:remove(p) end,
    list = function(d) return m:list(d) end,
    hash = function(c) return m:hash(c) end,
    compress = function(c) return m:compress(c) end,
    decompress = function(t) return m:decompress(t) end,
    time = function() return m:time() end,
  }
end

return Memory
