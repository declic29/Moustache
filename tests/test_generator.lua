local h = require("tests.helpers")
local generator = require("src.gen.generator")
local grid = require("src.gen.grid")

-- Empreintes de référence (GENERATOR_VERSION = 9, depuis le 06/12/2026 : créatures écartées des pièges). Si l'une change sans que GENERATOR_VERSION
-- ait été incrémenté, la génération n'est plus reproductible : c'est une régression.
local REFERENCE = {
  { seed = 1, difficulty = 1, fingerprint = 3483355729 },
  { seed = 12345, difficulty = 3, fingerprint = 1052582527 },
  { seed = 987654321, difficulty = 5, fingerprint = 478037002 },
  { seed = 42, difficulty = 2, fingerprint = 2297419213 },
  { seed = 2026, difficulty = 4, fingerprint = 2753512538 },
}

return {
  { name = "empreintes de référence (reproductibilité)", fn = function()
    h.is_true(generator.GENERATOR_VERSION == 9, "GENERATOR_VERSION a changé : mettre à jour les références")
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
  { name = "gouffres : pont franchissable, vide infranchissable, rien posé dessus", fn = function()
    local seen = 0
    for s = 1, 60 do
      local t = generator.generate(s * 31 + 5, 5)
      for _, c in ipairs(t.chasms) do
        seen = seen + 1
        local bridge, void = 0, 0
        for y = c.y, c.y + c.h - 1 do
          for x = c.x, c.x + c.w - 1 do
            local code = t.tiles[y * t.size + x + 1]
            if code == grid.BRIDGE then bridge = bridge + 1 elseif code == grid.CHASM then void = void + 1 end
            for _, list in ipairs({ t.gold, t.chests, t.traps, t.creatures, t.locks, t.plates }) do
              for _, e in ipairs(list) do
                h.is_true(not (e.tx == x and e.ty == y), "élément posé sur le gouffre")
              end
            end
          end
        end
        local b = c.bridge
        for x = b.tx - 1, b.tx + b.w do
          for _, y in ipairs({ b.ty - 1, b.ty + b.h }) do
            for _, list in ipairs({ t.gold, t.chests, t.traps, t.creatures, t.plates }) do
              for _, e in ipairs(list) do h.is_true(not (e.tx == x and e.ty == y), "élément au bout du pont") end
            end
          end
        end
        h.is_true(bridge == c.bridge.w * c.bridge.h, "pont incomplet")
        h.is_true(void == c.w * c.h - bridge, "vide incomplet")
      end
    end
    h.is_true(seen > 0, "aucun gouffre généré")
  end },
  { name = "rivières : eau franchissable du haut en bas de la salle, berges libres", fn = function()
    local seen = 0
    for s = 1, 60 do
      local t = generator.generate(s * 17 + 3, 3)
      for _, rv in ipairs(t.rivers) do
        seen = seen + 1
        for y = rv.y, rv.y + rv.h - 1 do
          for x = rv.x - 1, rv.x + rv.w do
            local water = x >= rv.x and x < rv.x + rv.w
            h.is_true(t.tiles[y * t.size + x + 1] == (water and grid.WATER or grid.FLOOR), "case de rivière")
            for _, list in ipairs({ t.gold, t.chests, t.traps, t.creatures, t.locks, t.plates }) do
              for _, e in ipairs(list) do h.is_true(not (e.tx == x and e.ty == y), "élément dans la rivière") end
            end
          end
        end
      end
    end
    h.is_true(seen > 0, "aucune rivière générée")
  end },
  { name = "aucune créature sur un piège ni juste à côté", fn = function()
    for d = 1, 5 do
      for s = 1, 60 do
        local t = generator.generate(s * 13 + d, d)
        for _, c in ipairs(t.creatures) do
          for _, tr in ipairs(t.traps) do
            h.is_true(math.abs(c.tx - tr.tx) > 1 or math.abs(c.ty - tr.ty) > 1, "créature collée à un piège")
          end
        end
      end
    end
  end },
}
