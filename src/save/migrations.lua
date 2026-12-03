-- src/save/migrations.lua — Chaîne de migrations du format de sauvegarde (SAVE_SYSTEM.md §7).
-- migrations[n] transforme une sauvegarde au format n en format n + 1.
-- Chaque migration doit avoir un test avec un fichier d'exemple de l'ancien format.
local migrations = {
  CURRENT = 1, -- SAVE_FORMAT_VERSION
  steps = {
    -- [1] = function(data) ... data.format = 2; return data end,
  },
}

-- Applique les migrations nécessaires. Retourne data, nil ou nil, message.
-- steps / current : remplaçables pour les tests.
function migrations.apply(data, steps, current)
  steps = steps or migrations.steps
  current = current or migrations.CURRENT
  local format = data.format
  if type(format) ~= "number" then return nil, "format absent" end
  if format > current then return nil, "sauvegarde d'une version plus récente du jeu" end
  while format < current do
    local step = steps[format]
    if not step then return nil, "migration manquante depuis le format " .. format end
    local ok, result = pcall(step, data)
    if not ok or type(result) ~= "table" then return nil, "échec de la migration " .. format end
    data = result
    format = format + 1
    data.format = format
  end
  return data
end

return migrations
