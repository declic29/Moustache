-- src/save/backend_love.lua — Accès disque et utilitaires de données via LÖVE (love.filesystem, love.data).
-- Le stockage (store.lua) ne dépend que de cette interface : les tests utilisent backend_memory.lua.
local backend = {}

function backend.read(path)
  if not love.filesystem.getInfo(path, "file") then return nil end
  local content = love.filesystem.read(path)
  return content
end

function backend.write(path, content)
  local dir = path:match("^(.*)/[^/]+$")
  if dir then love.filesystem.createDirectory(dir) end
  local ok, err = love.filesystem.write(path, content)
  return ok == true, err
end

function backend.remove(path)
  return love.filesystem.remove(path)
end

function backend.list(dir)
  if not love.filesystem.getInfo(dir, "directory") then return {} end
  local items = love.filesystem.getDirectoryItems(dir)
  table.sort(items)
  return items
end

-- Empreinte SHA-256 en hexadécimal (LÖVE 11.5 : love.data.hash(format, données))
function backend.hash(content)
  return love.data.encode("string", "hex", love.data.hash("sha256", content))
end

function backend.compress(content)
  return love.data.encode("string", "base64", love.data.compress("string", "zlib", content))
end

function backend.decompress(text)
  local ok, raw = pcall(function()
    return love.data.decompress("string", "zlib", love.data.decode("string", "base64", text))
  end)
  if ok then return raw end
  return nil
end

function backend.time()
  return os.time()
end

return backend
