-- Migrated from ~/.config/zellij/config.kdl. Numbers in comments are its lines.
-- zellij's normal mode is Rex with no mode active.

-- Actions ---------------------------------------------------------------------

rex.action{
  name  = "then_normal",
  title = "Run an action and return to normal mode",
  args  = { action = "string", args = "object?" },
  run   = function(ctx, args)
    rex.client.queue(args.action, args.args or {})
    rex.client.queue("client.mode.exit_all")
  end,
}

-- Rex stacks modes, zellij replaces them: leave the current one before entering.
rex.action{
  name  = "switch_mode",
  title = "Switch from one mode to another",
  args  = { name = "string" },
  run   = function(ctx, args)
    rex.client.queue("client.mode.exit_all")
    rex.client.queue("client.mode.enter", { name = args.name })
  end,
}

-- Modes -----------------------------------------------------------------------

local modes = { "pane", "tab", "resize", "move", "scroll", "session", "tmux" }

for _, mode in ipairs(modes) do
  rex.mode(mode, { exclusive = true })
end

-- Binds a key in every mode above except the ones listed.
local function bind_except(except, key, action, args)
  local skip = {}
  for _, mode in ipairs(except) do skip[mode] = true end
  for _, mode in ipairs(modes) do
    if not skip[mode] then rex.bind(mode .. "/" .. key, action, args) end
  end
end

-- Normal mode and the other modes ---------------------------------------------

local focus_keys = { -- 160-167, and 91-99 in scroll
  ["alt+left"]  = "left",  ["alt+h"] = "left",
  ["alt+down"]  = "down",  ["alt+j"] = "down",
  ["alt+up"]    = "up",    ["alt+k"] = "up",
  ["alt+right"] = "right", ["alt+l"] = "right",
}
for key, direction in pairs(focus_keys) do
  local args = { direction = direction, wrap = false }
  rex.bind(key, "pane.focus", args)
  bind_except({ "scroll" }, key, "pane.focus", args)
  rex.bind("scroll/" .. key, "then_normal", { action = "pane.focus", args = args })
end

local shared_keys = {
  { "alt+i", "client.tab.move", { direction = "backward" } }, -- 148
  { "alt+n", "pane.split", { direction = "auto" } },          -- 149
  { "alt+o", "client.tab.move", { direction = "forward" } },  -- 150
}
for _, b in ipairs(shared_keys) do
  rex.bind(b[1], b[2], b[3])
  bind_except({}, b[1], b[2], b[3])
end

local mode_keys = {
  { "ctrl+g", "locked", {} },                     -- 147
  { "ctrl+e", "move", { "move" } },               -- 154
  { "ctrl+o", "session", { "session" } },         -- 157
  { "ctrl+b", "tmux", { "scroll", "tmux" } },     -- 170
  { "ctrl+s", "scroll", { "scroll" } },           -- 173
  { "ctrl+t", "tab", { "tab" } },                 -- 176
  { "ctrl+p", "pane", { "pane" } },               -- 179
  { "ctrl+r", "resize", { "resize" } },           -- 182
}
for _, b in ipairs(mode_keys) do
  rex.bind(b[1], "client.mode.enter", { name = b[2] })
  bind_except(b[3], b[1], "switch_mode", { name = b[2] })
end

bind_except({}, "enter", "client.mode.exit_all") -- 185
bind_except({}, "esc", "client.mode.exit_all")   -- 188

-- locked ----------------------------------------------------------------------
-- Not exclusive, because typing must reach the terminal. The keys bound in
-- normal mode are sent to the terminal instead, and so is escape, which would
-- otherwise leave the mode.

rex.bind("locked/ctrl+g", "client.mode.exit_all") -- 7
rex.bind("locked/esc", "pane.send_key", { key = "esc" })
for key in pairs(focus_keys) do
  rex.bind("locked/" .. key, "pane.send_key", { key = key })
end
for _, b in ipairs(shared_keys) do
  rex.bind("locked/" .. b[1], "pane.send_key", { key = b[1] })
end
for _, b in ipairs(mode_keys) do
  if b[2] ~= "locked" then
    rex.bind("locked/" .. b[1], "pane.send_key", { key = b[1] })
  end
end

-- pane ------------------------------------------------------------------------

rex.bind("pane/left", "pane.focus", { direction = "left", wrap = false })   -- 10
rex.bind("pane/down", "pane.focus", { direction = "down", wrap = false })   -- 11
rex.bind("pane/up", "pane.focus", { direction = "up", wrap = false })       -- 12
rex.bind("pane/right", "pane.focus", { direction = "right", wrap = false }) -- 13
rex.bind("pane/c", "then_normal", { action = "pane.rename" })               -- 14
rex.bind("pane/d", "then_normal", { action = "pane.split", args = { direction = "down" } }) -- 15
rex.bind("pane/f", "then_normal", { action = "pane.zoom" })                 -- 17
rex.bind("pane/h", "pane.focus", { direction = "left", wrap = false })      -- 18
rex.bind("pane/j", "pane.focus", { direction = "down", wrap = false })      -- 20
rex.bind("pane/k", "pane.focus", { direction = "up", wrap = false })        -- 21
rex.bind("pane/l", "pane.focus", { direction = "right", wrap = false })     -- 22
rex.bind("pane/n", "then_normal", { action = "pane.split", args = { direction = "auto" } }) -- 23
rex.bind("pane/p", "pane.focus_next")                                       -- 24
rex.bind("pane/ctrl+p", "client.mode.exit_all")                             -- 25
rex.bind("pane/r", "then_normal", { action = "pane.split", args = { direction = "right" } }) -- 26
rex.bind("pane/x", "then_normal", { action = "pane.close" })                -- 191

-- tab -------------------------------------------------------------------------

rex.bind("tab/left", "client.tab.previous") -- 31
rex.bind("tab/down", "client.tab.next")     -- 32
rex.bind("tab/up", "client.tab.previous")   -- 33
rex.bind("tab/right", "client.tab.next")    -- 34
for i = 1, 9 do                             -- 35-43
  rex.bind("tab/" .. i, "then_normal", { action = "client.tab.goto", args = { index = i } })
end
rex.bind("tab/b", "then_normal", { action = "pane.move_to_new_tab" }) -- 46
rex.bind("tab/h", "client.tab.previous")    -- 47
rex.bind("tab/j", "client.tab.next")        -- 48
rex.bind("tab/k", "client.tab.previous")    -- 49
rex.bind("tab/l", "client.tab.next")        -- 50
rex.bind("tab/n", "then_normal", { action = "client.tab.new" })    -- 51
rex.bind("tab/r", "then_normal", { action = "client.tab.rename" }) -- 52
rex.bind("tab/ctrl+t", "client.mode.exit_all")                     -- 54
rex.bind("tab/x", "then_normal", { action = "client.tab.close" })  -- 55

-- resize ----------------------------------------------------------------------

rex.bind("resize/left", "pane.resize", { direction = "left" })   -- 59
rex.bind("resize/down", "pane.resize", { direction = "down" })   -- 60
rex.bind("resize/up", "pane.resize", { direction = "up" })       -- 61
rex.bind("resize/right", "pane.resize", { direction = "right" }) -- 62
rex.bind("resize/h", "pane.resize", { direction = "left" })      -- 70
rex.bind("resize/j", "pane.resize", { direction = "down" })      -- 71
rex.bind("resize/k", "pane.resize", { direction = "up" })        -- 72
rex.bind("resize/l", "pane.resize", { direction = "right" })     -- 73
rex.bind("resize/ctrl+r", "client.mode.exit_all")                -- 74

-- move ------------------------------------------------------------------------

rex.bind("move/left", "pane.move", { direction = "left" })   -- 77
rex.bind("move/down", "pane.move", { direction = "down" })   -- 78
rex.bind("move/up", "pane.move", { direction = "up" })       -- 79
rex.bind("move/right", "pane.move", { direction = "right" }) -- 80
rex.bind("move/h", "pane.move", { direction = "left" })      -- 81
rex.bind("move/ctrl+e", "client.mode.exit_all")              -- 82
rex.bind("move/j", "pane.move", { direction = "down" })      -- 83
rex.bind("move/k", "pane.move", { direction = "up" })        -- 84
rex.bind("move/l", "pane.move", { direction = "right" })     -- 85

-- scroll ----------------------------------------------------------------------

rex.bind("scroll/pagedown", "client.scroll.page_down")          -- 194
rex.bind("scroll/pageup", "client.scroll.page_up")              -- 195
rex.bind("scroll/left", "client.scroll.page_up")                -- 196
rex.bind("scroll/down", "client.scroll.lines", { count = 1 })   -- 197
rex.bind("scroll/up", "client.scroll.lines", { count = -1 })    -- 198
rex.bind("scroll/right", "client.scroll.page_down")             -- 199
rex.bind("scroll/ctrl+b", "client.scroll.page_up")              -- 200
rex.bind("scroll/ctrl+c", "then_normal", { action = "client.scroll.bottom" }) -- 201
rex.bind("scroll/d", "client.scroll.pages", { count = 0.5 })    -- 202
rex.bind("scroll/ctrl+f", "client.scroll.page_down")            -- 203
rex.bind("scroll/h", "client.scroll.page_up")                   -- 204
rex.bind("scroll/j", "client.scroll.lines", { count = 1 })      -- 205
rex.bind("scroll/k", "client.scroll.lines", { count = -1 })     -- 206
rex.bind("scroll/l", "client.scroll.page_down")                 -- 207
rex.bind("scroll/ctrl+s", "client.mode.exit_all")               -- 208
rex.bind("scroll/u", "client.scroll.pages", { count = -0.5 })   -- 209

-- session ---------------------------------------------------------------------

rex.bind("session/ctrl+o", "client.mode.exit_all") -- 124

-- tmux ------------------------------------------------------------------------

rex.bind("tmux/x", "then_normal", { action = "pane.close" }) -- 191
rex.bind("tmux/left", "then_normal", { action = "pane.focus", args = { direction = "left", wrap = false } })   -- 229
rex.bind("tmux/down", "then_normal", { action = "pane.focus", args = { direction = "down", wrap = false } })   -- 230
rex.bind("tmux/up", "then_normal", { action = "pane.focus", args = { direction = "up", wrap = false } })       -- 231
rex.bind("tmux/right", "then_normal", { action = "pane.focus", args = { direction = "right", wrap = false } }) -- 232
rex.bind("tmux/shift+'", "then_normal", { action = "pane.split", args = { direction = "down" } })  -- 234
rex.bind("tmux/shift+5", "then_normal", { action = "pane.split", args = { direction = "right" } }) -- 235
rex.bind("tmux/,", "then_normal", { action = "client.tab.rename" })                       -- 236
rex.bind("tmux/[", "switch_mode", { name = "scroll" })                                    -- 237
rex.bind("tmux/ctrl+b", "then_normal", { action = "pane.send_key", args = { key = "ctrl+b" } }) -- 238
rex.bind("tmux/c", "then_normal", { action = "client.tab.new" })                          -- 239
rex.bind("tmux/h", "then_normal", { action = "pane.focus", args = { direction = "left", wrap = false } })  -- 240
rex.bind("tmux/j", "then_normal", { action = "pane.focus", args = { direction = "down", wrap = false } })  -- 241
rex.bind("tmux/k", "then_normal", { action = "pane.focus", args = { direction = "up", wrap = false } })    -- 242
rex.bind("tmux/l", "then_normal", { action = "pane.focus", args = { direction = "right", wrap = false } }) -- 243
rex.bind("tmux/n", "then_normal", { action = "client.tab.next" })     -- 244
rex.bind("tmux/o", "pane.focus_next")                                 -- 245
rex.bind("tmux/p", "then_normal", { action = "client.tab.previous" }) -- 246
rex.bind("tmux/z", "then_normal", { action = "pane.zoom" })           -- 247
