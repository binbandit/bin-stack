-- Send a message to an agent in a Rex pane, as if the user pasted it and pressed Enter.
--
--   rex do send.lua block=ID text='MESSAGE' [force=true] [ack=15]
--
-- The text is pasted, so newlines stay inside the message and Codex doesn't mistake
-- fast typing for a paste and drop the Enter. Then it waits for the agent to start
-- working, so a wait.lua that follows can't return on the previous turn's "done".
-- Prints "<block> <state>" and exits 0.
--
-- Refuses when the agent is blocked: typing into a permission or trust dialog would
-- pick an option. Pass force=true only to answer it deliberately.

local TERMINAL = "com.superlogical.terminal"

local block, text = rex.args.block, rex.args.text
if block == nil or text == nil then error("pass block=ID text=MESSAGE", 0) end
if block == rex.block_id then error("refusing to type into your own pane", 0) end
local force = rex.args.force == true or rex.args.force == "true"
local ack = tonumber(rex.args.ack) or 15

local function current()
  local res, err = rex.block.call(TERMINAL, "program_status", { block_id = block })
  if res == nil then error(tostring(err), 0) end
  for _, record in ipairs(res.records or {}) do
    if record.id == nil then return record end
  end
end

local before = current()
if before and before.state == "blocked" and not force then
  error(("agent is blocked (%s%s): read its screen and ask the user; nothing was sent")
    :format(before.kind or "unknown", before.msg and ": " .. before.msg or ""), 0)
end

local function input(event)
  local _, err = rex.call("block.event", { session_id = rex.session_id, block_id = block, event = event })
  if err then error(tostring(err), 0) end
end
input({ type = "paste", payload = { text = tostring(text) } })
input({ type = "key", payload = { key = "enter" } })

-- A busy agent queues the message (Claude Code) or folds it into the running turn (Codex).
if before and before.state == "working" then
  print(block .. " working (busy: message queued)")
  return
end

-- Typing alone can flip a record to idle, so only a working state, or a turn that already
-- finished after the send, proves the message was submitted.
local deadline = os.time() + ack
repeat
  rex.sleep(0.5)
  local now = current()
  local changed = now and (before == nil or now.updated_at ~= before.updated_at)
  if now and (now.state == "working" or changed and now.state ~= "idle") then
    print(block .. " " .. now.state)
    return
  end
until os.time() >= deadline

error(("no reaction within %ds: the message may still be in its input box; read its screen"):format(ack), 0)
