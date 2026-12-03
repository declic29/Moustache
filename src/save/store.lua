-- src/save/store.lua — Stockage robuste en double emplacement A/B (SAVE_SYSTEM.md §3).
-- Chaque fichier : une ligne d'entête (codec) + le corps (codec). L'entête porte un numéro de
-- séquence et l'empreinte SHA-256 du corps. On écrit toujours dans l'emplacement le plus ancien :
-- une écriture interrompue ne touche jamais la dernière sauvegarde valide. Pas de renommage
-- (love.filesystem n'en propose pas et os.rename n'est pas portable).
local codec = require("src.save.codec")
local migrations = require("src.save.migrations")

local MAGIC = "AVTR"

local Store = {}
Store.__index = Store

-- options : backend, name ("profile"), dir ("save"), validate(data) → ok, message,
--           migrate (true/false), steps/current (tests), max_backups, max_quarantine, game_version
function Store.new(options)
  local self = setmetatable({}, Store)
  self.backend = options.backend
  self.name = options.name or "profile"
  self.dir = options.dir or "save"
  self.validate = options.validate or function() return true end
  self.migrate = options.migrate ~= false
  self.steps, self.current = options.steps, options.current
  self.max_backups = options.max_backups or 3
  self.max_quarantine = options.max_quarantine or 5
  self.game_version = options.game_version or "?"
  self.last_seq = 0
  self.last_slot = nil
  self.log = {}
  return self
end

function Store:note(fmt, ...)
  self.log[#self.log + 1] = string.format(fmt, ...)
end

function Store:slot_path(slot)
  return string.format("%s/%s_%s.sav", self.dir, self.name, slot)
end

function Store:pack(data, seq)
  local body = codec.encode(data)
  local header = codec.encode({
    magic = MAGIC, format = data.format, game = self.game_version, seq = seq,
    time = self.backend.time(), size = #body, sha256 = self.backend.hash(body),
  })
  return header .. "\n" .. body
end

-- Décode et vérifie un fichier ; retourne header, data ou nil, raison
function Store:unpack(content)
  if not content or content == "" then return nil, "fichier vide ou absent" end
  local nl = content:find("\n", 1, true)
  if not nl then return nil, "entête absente" end
  local header = codec.decode(content:sub(1, nl - 1))
  if type(header) ~= "table" or header.magic ~= MAGIC then return nil, "entête invalide" end
  local body = content:sub(nl + 1)
  if #body ~= header.size then return nil, "taille incorrecte (fichier tronqué ?)" end
  if self.backend.hash(body) ~= header.sha256 then return nil, "empreinte incorrecte" end
  local data, err = codec.decode(body)
  if type(data) ~= "table" then return nil, "corps illisible : " .. tostring(err) end
  if type(header.seq) ~= "number" then return nil, "séquence absente" end
  return header, data
end

-- Lit, migre et valide un emplacement. Retourne seq, data ou nil, raison, future
function Store:read_slot(path)
  local content = self.backend.read(path)
  if content == nil then return nil, "absent" end
  local header, data = self:unpack(content)
  if not header then return nil, data, false, content end
  if self.migrate then
    local migrated, err = migrations.apply(data, self.steps, self.current)
    if not migrated then
      return nil, err, (data.format or 0) > (self.current or migrations.CURRENT), content
    end
    data = migrated
  end
  local ok, why = self.validate(data)
  if not ok then return nil, "validation : " .. tostring(why), false, content end
  return header.seq, data
end

function Store:quarantine(path, content)
  local qdir = self.dir .. "/corrupted"
  local stamp = self.backend.time()
  local base = path:match("([^/]+)$")
  self.backend.write(string.format("%s/%d_%s.bad", qdir, stamp, base), content)
  local items = self.backend.list(qdir)
  for i = 1, #items - self.max_quarantine do
    self.backend.remove(qdir .. "/" .. items[i])
  end
  self:note("Quarantaine : %s", path)
end

-- Charge la meilleure sauvegarde : emplacement valide de plus grande séquence, sinon secours.
-- Retourne data, info ({ slot, seq, source }) ou nil, info ({ reason, future })
function Store:load()
  local best_seq, best_data, best_slot = nil, nil, nil
  local future = false
  local reasons = {}
  for _, slot in ipairs({ "A", "B" }) do
    local path = self:slot_path(slot)
    local seq, data_or_reason, is_future, raw = self:read_slot(path)
    if seq then
      if not best_seq or seq > best_seq then best_seq, best_data, best_slot = seq, data_or_reason, slot end
    elseif data_or_reason ~= "absent" then
      reasons[#reasons + 1] = slot .. " : " .. data_or_reason
      if is_future then
        future = true
      elseif raw then
        self:quarantine(path, raw)
      end
    end
  end
  if future and not best_seq then
    -- Ne jamais écraser une sauvegarde d'une version plus récente du jeu
    self.read_only = true
    return nil, { reason = "sauvegarde d'une version plus récente du jeu", future = true }
  end
  if best_seq then
    self.last_seq, self.last_slot = best_seq, best_slot
    for _, r in ipairs(reasons) do self:note("Emplacement ignoré : %s", r) end
    return best_data, { slot = best_slot, seq = best_seq, source = "emplacement " .. best_slot }
  end

  -- Sauvegardes de secours, de la plus récente à la plus ancienne
  local bdir = self.dir .. "/backups"
  local items = self.backend.list(bdir)
  for i = #items, 1, -1 do
    if items[i]:sub(1, #self.name + 1) == self.name .. "_" then
      local seq, data = self:read_slot(bdir .. "/" .. items[i])
      if seq then
        self.last_seq = seq
        self:note("Restauration depuis la sauvegarde de secours %s", items[i])
        return data, { seq = seq, source = "secours " .. items[i], restored = true }
      end
    end
  end
  if #reasons > 0 then
    return nil, { reason = table.concat(reasons, " ; ") }
  end
  return nil, { reason = "aucune sauvegarde", empty = true }
end

-- Écrit dans l'emplacement le plus ancien, relit pour vérifier. Retourne true ou false, raison
function Store:save(data)
  if self.read_only then return false, "lecture seule (sauvegarde plus récente présente)" end
  local ok, why = self.validate(data)
  if not ok then return false, "données invalides : " .. tostring(why) end
  local seq = self.last_seq + 1
  local slot = (self.last_slot == "A") and "B" or "A"
  local path = self:slot_path(slot)
  local content = self:pack(data, seq)
  for attempt = 1, 2 do
    local written, err = self.backend.write(path, content)
    if written then
      local check_seq = self:read_slot(path)
      if check_seq == seq then
        self.last_seq, self.last_slot = seq, slot
        return true
      end
      err = "vérification après écriture échouée"
    end
    self:note("Écriture %s, essai %d : %s", path, attempt, tostring(err))
  end
  return false, "écriture impossible (l'autre emplacement reste valide)"
end

-- Copie de secours de la dernière sauvegarde valide ; rotation des plus anciennes
function Store:backup()
  if not self.last_slot then return false end
  local content = self.backend.read(self:slot_path(self.last_slot))
  if not content then return false end
  local bdir = self.dir .. "/backups"
  self.backend.write(string.format("%s/%s_%010d.sav", bdir, self.name, self.last_seq), content)
  local mine = {}
  for _, item in ipairs(self.backend.list(bdir)) do
    if item:sub(1, #self.name + 1) == self.name .. "_" then mine[#mine + 1] = item end
  end
  for i = 1, #mine - self.max_backups do
    self.backend.remove(bdir .. "/" .. mine[i])
  end
  return true
end

function Store:list_backups()
  local out = {}
  for _, item in ipairs(self.backend.list(self.dir .. "/backups")) do
    if item:sub(1, #self.name + 1) == self.name .. "_" then out[#out + 1] = item end
  end
  return out
end

return Store
