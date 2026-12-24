-- tests/run.lua — Lanceur de tests Lua pur (sans LÖVE).
-- Usage, depuis la racine du projet : luajit tests/run.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local suites = {
  "tests.test_rng",
  "tests.test_virtual_stick",
  "tests.test_collision",
  "tests.test_player",
  "tests.test_actions",
  "tests.test_generator",
  "tests.test_codec",
  "tests.test_store",
  "tests.test_profile",
  "tests.test_temple_state",
  "tests.test_world_map",
  "tests.test_dangers",
  "tests.test_escape",
  "tests.test_squirrel",
  "tests.test_runaway_chest",
  "tests.test_sarcophagus",
  "tests.test_pyramid",
  "tests.test_market",
}

local passed, failed = 0, 0
for _, name in ipairs(suites) do
  local suite = require(name)
  for _, case in ipairs(suite) do
    local ok, err = pcall(case.fn)
    if ok then
      passed = passed + 1
    else
      failed = failed + 1
      print(string.format("ÉCHEC  %s : %s\n        %s", name, case.name, tostring(err)))
    end
  end
end
print(string.format("%d tests réussis, %d échecs", passed, failed))
os.exit(failed == 0 and 0 or 1)
