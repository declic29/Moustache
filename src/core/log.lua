-- src/core/log.lua — Journal minimal : console + tampon circulaire consultable en jeu.
local log = {
  lines = {},
  max_lines = 200,
}

local function now()
  if love and love.timer then
    return love.timer.getTime()
  end
  return os.clock()
end

local function write(level, fmt, ...)
  local message
  if select("#", ...) > 0 then
    message = string.format(fmt, ...)
  else
    message = tostring(fmt)
  end
  local line = string.format("[%9.3f] %-5s %s", now(), level, message)
  print(line)

  local lines = log.lines
  lines[#lines + 1] = line
  if #lines > log.max_lines then
    table.remove(lines, 1)
  end
end

function log.info(fmt, ...) write("INFO", fmt, ...) end
function log.warn(fmt, ...) write("WARN", fmt, ...) end
function log.error(fmt, ...) write("ERROR", fmt, ...) end

return log
