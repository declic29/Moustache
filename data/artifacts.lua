-- data/artifacts.lua — Artefacts des temples (16/12/2026) : un par labyrinthe, dans l'ordre de visite
-- (le 1er labyrinthe visité a le 1er artefact, le 2e le 2e…, quel que soit le chemin pris). Le choix est
-- fait à la 1re visite et gardé dans la progression du temple (progress.artifact). Au-delà de la liste,
-- on repart du début. Images : _sources/artifacts/make_artifacts.py.
--   float : l'artefact flotte doucement au-dessus de son ombre.
return {
  { id = "socks", name = "Chaussettes en or massif", image = "assets/gfx/artifact_socks.png", float = true },
  { id = "golden_short", name = "Short en or massif", image = "assets/gfx/artifact_golden_short.png", float = true },
}
