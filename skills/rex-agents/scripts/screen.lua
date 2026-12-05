-- Print the last lines of a pane's screen, skipping blank ones.
--
--   rex do screen.lua block=ID [lines=30]
--
-- Reads only the end of the scrollback, so a long-running agent's history costs
-- nothing. Use it to see why an agent is blocked or has no report.

local TERMINAL = "com.superlogical.terminal"
local TAIL_BYTES = 16384

local block = rex.args.block
if block == nil then error("pass block=ID", 0) end
local want = tonumber(rex.args.lines) or 30

local function call(method, args)
  args.block_id = block
  local res, err = rex.block.call(TERMINAL, method, args)
  if res == nil then error(tostring(err), 0) end
  return res
end

-- A reply that doesn't fit in max_bytes comes back with a handle. Offsets count raw
-- bytes but max_bytes counts JSON-encoded ones, so read the tail until eof.
local head = call("format", { trim = true, unwrap = true, max_bytes = TAIL_BYTES })
local text, offset = head.content, 0
if head.id then
  offset = math.max(0, head.total - TAIL_BYTES)
  local parts, at = {}, offset
  repeat
    local chunk = call("blob_read", { id = head.id, offset = at })
    parts[#parts + 1] = chunk.data
    at = at + #chunk.data
  until chunk.eof or #chunk.data == 0
  text = table.concat(parts)
end
local partial = offset > 0

local lines = {}
for line in (text .. "\n"):gmatch("([^\n]*)\n") do
  if line:match("%S") then lines[#lines + 1] = line end
end
-- Reading from an offset can start mid-line.
if partial then table.remove(lines, 1) end

for i = math.max(1, #lines - want + 1), #lines do print(lines[i]) end
