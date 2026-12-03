-- tests/helpers.lua — Assertions minimales.
local h = {}
function h.near(a, b, eps, msg)
  eps = eps or 1e-6
  if math.abs(a - b) > eps then
    error(string.format("%s : attendu %.6f, obtenu %.6f", msg or "valeur", b, a), 2)
  end
end
function h.is_true(v, msg)
  if not v then error(msg or "attendu vrai", 2) end
end
return h
