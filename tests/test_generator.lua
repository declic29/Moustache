local h = require("tests.helpers")
local generator = require("src.gen.generator")
local grid = require("src.gen.grid")

-- Empreintes de référence (GENERATOR_VERSION = 5, depuis le 06/12/2026 : serpents garantis). Si l'une change sans que GENERATOR_VERSION
-- ait été incrémenté, la génération n'est plus reproductible : c'est une régression.
local REFERENCE = {
  { seed = 1, difficulty = 1, fingerprint = 3249726449 },
  { seed = 12345, difficulty = 3, fingerprint = 3270949154 },
  { seed = 987654321, difficulty = 5, fingerprint = 2407824109 },
  { seed = 42, difficulty = 2, fingerprint = 704597771 },
  { seed = 2026, difficulty = 4, fingerprint = 2257809195 },
}

return {
  { name = "empreintes de référence (reproductibilité)", fn = function()
    h.is_true(generator.GENERATOR_VERSION == 5, "GENERATOR_VERSION a changé : mettre à jour les références")
    for _, ref in ipairs(REFERENCE) do
      local t = generator.generate(ref.seed, ref.difficulty)
      local fp = generator.fingerprint(t)
      h.is_true(fp == ref.fingerprint, string.format("seed %d : empreinte %d au lieu de %d", ref.seed, fp, ref.fingerprint))
    end
  end },
  { name = "deux générations identiques à la suite", fn = function()
    local a = generator.generate(777, 3)
    local b = generator.generate(777, 3)
    h.is_true(generator.fingerprint(a) == generator.fingerprint(b), "résultats différents")
  end },
  { name = "100 % de temples valides sur 300 seeds × 5 difficultés", fn = function()
    for d = 1, 5 do
      for seed = 1, 300 do
        local t, why = generator.generate(seed * 104729, d)
        h.is_true(t ~= nil, string.format("seed %d, difficulté %d : %s", seed, d, why and why[#why] or "?"))
      end
    end
  end },
  { name = "structure : bords fermés sauf entrée/sorties, 1 à 3 sorties", fn = function()
    for seed = 1, 50 do
      local t = generator.generate(seed, 3)
      h.is_true(#t.exits >= 1 and #t.exits <= 3, "nombre de sorties")
      local s = t.size
      for i = 0, s - 1 do
        for _, xy in ipairs({ { i, 0 }, { i, s - 1 }, { 0, i }, { s - 1, i } }) do
          local code = t.tiles[xy[2] * s + xy[1] + 1]
          h.is_true(code == grid.WALL or code == grid.EXIT or code == grid.ENTRANCE,
            string.format("bord ouvert en (%d,%d)", xy[1], xy[2]))
        end
      end
    end
  end },
  { name = "aucune dépendance à LÖVE dans la génération", fn = function()
    h.is_true(love == nil, "les tests tournent sans LÖVE : la génération n'a pas besoin de love.*")
  end },
}
