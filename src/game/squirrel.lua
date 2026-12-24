-- src/game/squirrel.lua — L'écureuil qui danse (22/12/2026, demande du développeur). Lua pur.
-- Un seul écureuil, dans le 3e labyrinthe de la jungle (squirrel.here), dans la 1re salle au trésor (celle qui s'ouvre avec une dalle au
-- sol, pleine de pièces). Simple décor animé : il ne bloque pas le passage et ne fait aucun mal ; le
-- chat le salue la première fois qu'il s'en approche (src/scenes/movement_test.lua).
-- Sa case est choisie à l'entrée dans le temple (pas à la génération) : les temples déjà enregistrés
-- dans une partie en ont un aussi. Case libre la plus proche du milieu de la salle (ni pièce, ni coffre,
-- ni dalle, ni piège), toujours la même pour un temple donné.
local squirrel = {}

-- 23/12/2026 (demande du développeur) : l'écureuil n'est plus que dans le 3e labyrinthe visité de la
-- jungle (world_rank : rang de visite dans le monde, 0 pour le 1er).
function squirrel.here(world_id, world_rank)
  return world_id == "jungle" and world_rank == 2
end

function squirrel.place(temple, map)
  if temple.bonus then return nil end
  local v = temple.vaults and temple.vaults[1]
  local room = v and temple.rooms and temple.rooms[v.room]
  if not room then return nil end
  local taken = {}
  local function take(x, y) taken[y * 100000 + x] = true end
  for _, list in ipairs({ temple.gold, temple.chests, temple.plates, temple.traps, temple.relics, temple.creatures }) do
    for _, o in ipairs(list or {}) do
      if o.tx and o.ty then take(o.tx, o.ty) end
    end
  end
  local cx, cy = room.x + (room.w - 1) / 2, room.y + (room.h - 1) / 2
  local function search(free_only)
    local best, best_d
    for y = room.y, room.y + room.h - 1 do
      for x = room.x, room.x + room.w - 1 do
        if not (free_only and taken[y * 100000 + x]) and not (map and map:is_solid(x, y)) then
          local d = (x - cx) ^ 2 + (y - cy) ^ 2
          if not best_d or d < best_d - 1e-9 then best, best_d = { tx = x, ty = y, vault = 1 }, d end
        end
      end
    end
    return best
  end
  return search(true) or search(false) -- salle pleine : sur une pièce, tant pis
end

return squirrel
