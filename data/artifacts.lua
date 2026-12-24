-- data/artifacts.lua — Artefacts des temples (16/12/2026) : un par labyrinthe, dans l'ordre de visite
-- de chaque monde (18/12/2026 : le 1er labyrinthe visité de la jungle a le 1er artefact de la jungle, le
-- 1er donjon visité du Souterrain le 1er artefact du Souterrain…, quel que soit le chemin pris ; le
-- labyrinthe bonus n'en a pas). world : monde de l'artefact. Au-delà de la liste d'un monde, on repart
-- de son début (en attendant les artefacts suivants). Le rang de visite décide
-- toujours (src/progression/artifact_shelf.lua) : changer cette liste change aussi les temples déjà
-- visités. Images : _sources/artifacts/make_artifacts.py.
--   float : l'artefact flotte doucement au-dessus de son ombre.
-- 17/12/2026 (demande du développeur) : pelote de laine en or (1er) et gamelle de poissons en or (2e)
-- remplacent les chaussettes et le short en or massif (images gardées dans assets/gfx) ; collier en or (3e), souris mécanique en or (4e), arbre à chat en or (5e).
return {
  { id = "golden_yarn", world = "jungle", name = "Pelote de laine en or", image = "assets/gfx/artifact_golden_yarn.png", float = true },
  { id = "golden_bowl", world = "jungle", name = "Gamelle de poissons en or", image = "assets/gfx/artifact_golden_bowl.png", float = true },
  { id = "golden_collar", world = "jungle", name = "Collier en or", image = "assets/gfx/artifact_golden_collar.png", float = true }, -- 3e (17/12/2026)
  { id = "golden_mouse", world = "jungle", name = "Souris mécanique en or", image = "assets/gfx/artifact_golden_mouse.png", float = true }, -- 4e (17/12/2026)
  { id = "golden_cat_tree", world = "jungle", name = "Arbre à chat en or", image = "assets/gfx/artifact_golden_cat_tree.png", float = true }, -- 5e (17/12/2026)
  -- Souterrain (18/12/2026)
  { id = "silver_maneki", world = "souterrain", name = "Maneki-neko d'argent",
    image = "assets/gfx/artifact_silver_maneki.png", float = true }, -- 1er donjon visité
  { id = "silver_egypt_cat", world = "souterrain", name = "Chat égyptien d'argent",
    image = "assets/gfx/artifact_silver_egypt_cat.png", float = true }, -- 2e donjon visité
  { id = "silver_sleeping_cat", world = "souterrain", name = "Chat d'argent endormi",
    image = "assets/gfx/artifact_silver_sleeping_cat.png", float = true }, -- 3e donjon visité
  { id = "silver_scholar_cat", world = "souterrain", name = "Chat érudit d'argent",
    image = "assets/gfx/artifact_silver_scholar_cat.png", float = true }, -- 4e donjon visité
  { id = "silver_surfer_cat", world = "souterrain", name = "Chat surfeur d'argent",
    image = "assets/gfx/artifact_silver_surfer_cat.png", float = true }, -- 5e donjon visité
  -- Égypte (21/12/2026, planches du développeur) : un artefact par temple visité, les 5 au complet ;
  -- avant, les temples d'Égypte reprenaient les artefacts de la jungle.
  { id = "royal_cushion", world = "egypte", name = "Coussin royal du pharaon",
    image = "assets/gfx/artifact_royal_cushion.png", float = true }, -- 1er temple visité
  { id = "crystal_fish", world = "egypte", name = "Poisson de cristal",
    image = "assets/gfx/artifact_crystal_fish.png", float = true }, -- 2e temple visité
  { id = "crystal_egypt_cat", world = "egypte", name = "Chat égyptien de cristal",
    image = "assets/gfx/artifact_crystal_egypt_cat.png", float = true }, -- 3e temple visité
  { id = "crystal_mouse", world = "egypte", name = "Souris mécanique de cristal",
    image = "assets/gfx/artifact_crystal_mouse.png", float = true }, -- 4e temple visité
  { id = "crystal_bowl", world = "egypte", name = "Gamelle de cristal",
    image = "assets/gfx/artifact_crystal_bowl.png", float = true }, -- 5e temple visité
}
