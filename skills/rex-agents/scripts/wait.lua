-- Wait for agents in Rex panes to stop working, without printing anything until then.
--
--   rex do wait.lua blocks=ID[,ID...] [all=true] [fresh=true] [timeout=300]
--
-- Returns once any pane (every pane with all=true) has settled: idle, done,
-- blocked, error, or gone. Prints one line per pane, "<block> <state> [kind] [- msg]",
-- and exits 0. On timeout it prints the same lines and exits 124.
--
-- fresh=true ignores the state each pane is in when the wait starts, for example
-- to wait past a dialog the user is answering.
--
-- Agents report their state to Rex themselves (the Program Status Protocol), so a
-- pane with no status yet is still starting.

local TERMINAL = "com.superlogical.terminal"
local SETTLED = { idle = true, done = true, blocked = true, error = true, gone = true }

local blocks = {}
for id in tostring(rex.args.blocks or rex.args.block or ""):gmatch("[^,%s]+") do
  blocks[#blocks + 1] = id
end
if #blocks == 0 then error("pass blocks=ID[,ID...]", 0) end

local want_all = rex.args.all == true or rex.args.all == "true"
local fresh = rex.args.fresh == true or rex.args.fresh == "true"
local timeout = tonumber(rex.args.timeout) or 300

-- The record without an id is the program's own state. Child records (an agent's
-- workers) only count when the program reports nothing else.
local function current(block)
  local res, err = rex.block.call(TERMINAL, "program_status", { block_id = block })
  if res == nil then return { state = "gone", msg = tostring(err) } end
  local newest
  for _, record in ipairs(res.records or {}) do
    if record.id == nil then return record end
    if newest == nil or (record.updated_at or "") > (newest.updated_at or "") then newest = record end
  end
  return newest or { state = "starting" }
end

local function line(block, record)
  local out = block .. " " .. record.state
  if record.kind then out = out .. " " .. record.kind end
  if record.msg then out = out .. " - " .. record.msg end
  return out
end

local initial = {}
if fresh then
  for i, block in ipairs(blocks) do initial[i] = current(block).updated_at end
end

local deadline = os.time() + timeout
while true do
  local records, settled = {}, 0
  for i, block in ipairs(blocks) do
    records[i] = current(block)
    local stale = fresh and records[i].state ~= "gone" and records[i].updated_at == initial[i]
    if SETTLED[records[i].state] and not stale then settled = settled + 1 end
  end

  local finished
  if want_all then finished = settled == #blocks else finished = settled > 0 end

  if finished or os.time() >= deadline then
    for i, block in ipairs(blocks) do print(line(block, records[i])) end
    if not finished then
      print(("timed out after %ds: a working agent is fine, wait again; one still starting has reported no status, so read its screen"):format(timeout))
      rex.stop(124)
    end
    return
  end
  rex.sleep(1)
end
