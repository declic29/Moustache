local h = require("tests.helpers")
local actions = require("src.input.actions")

return {
  { name = "un appui est consommé une seule fois", fn = function()
    actions.reset()
    actions.press("interact")
    h.is_true(actions.consume("interact"), "première lecture")
    h.is_true(not actions.consume("interact"), "deuxième lecture")
    h.is_true(actions.is_down("interact"), "toujours maintenu")
    actions.release("interact")
    h.is_true(not actions.is_down("interact"), "relâché")
  end },
  { name = "deux sources maintenant le même bouton", fn = function()
    actions.reset()
    actions.press("item_1"); actions.press("item_1")
    actions.release("item_1")
    h.is_true(actions.is_down("item_1"), "encore tenu par l'autre source")
  end },
  { name = "sources de déplacement combinées et bornées", fn = function()
    actions.reset()
    actions.set_move_source("keyboard", 1, 0)
    actions.set_move_source("stick", 0, 1)
    actions.update()
    local x, y = actions.move_x(), actions.move_y()
    h.near(math.sqrt(x * x + y * y), 1, 1e-9, "norme bornée à 1")
  end },
  { name = "reset relâche tout", fn = function()
    actions.press("item_2"); actions.set_move_source("stick", 1, 0); actions.reset(); actions.update()
    h.is_true(not actions.is_down("item_2") and actions.move_x() == 0, "tout relâché")
  end },
}
