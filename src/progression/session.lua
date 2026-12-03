-- src/progression/session.lua — Partie et réglages du joueur pour toute l'application.
-- Initialisé au démarrage (app.lua) avec le backend LÖVE.
local Profile = require("src.progression.profile")
local Settings = require("src.progression.settings")
local log = require("src.core.log")

local session = {}

function session.init(game_version)
  local backend = require("src.save.backend_love")
  session.profile = Profile.new(backend, game_version)
  local ok, info = session.profile:load()
  session.load_info = info or {}
  if ok then
    log.info("Partie chargée (%s, séquence %d)", info.source or "?", info.seq or 0)
  elseif info and not info.empty then
    log.warn("Partie non chargée : %s", info.reason or "?")
  end
  for _, line in ipairs(session.profile.store.log) do log.warn("%s", line) end
  session.settings = Settings.new(backend)
  session.settings:load()
end

return session
