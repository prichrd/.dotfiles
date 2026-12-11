-- Rex keymap, mirroring ~/.tmux.conf (prefix C-a) and ~/.config/ghostty/config.
-- Theme, font and cursor live in Rex's app settings, not here; see themes/.

local P = "ctrl+a"

-- Prefix ---------------------------------------------------------------------
-- tmux: set -g prefix C-a / bind C-a send-prefix
rex.bind(P .. ">ctrl+a", "pane.send_key", { key = "ctrl+a" })

-- Splits ---------------------------------------------------------------------
-- tmux: bind '"' split-window   /   bind % split-window -h
rex.bind(P .. ">shift+'", "pane.split", { direction = "down" })
rex.bind(P .. ">shift+5", "pane.split", { direction = "right" })

-- Pane focus (tmux: bind -r h/j/k/l select-pane) -----------------------------
rex.bind(P .. ">h", "pane.focus", { direction = "left" })
rex.bind(P .. ">j", "pane.focus", { direction = "down" })
rex.bind(P .. ">k", "pane.focus", { direction = "up" })
rex.bind(P .. ">l", "pane.focus", { direction = "right" })

-- Pane resize (tmux: bind -r C-h/C-j/C-k/C-l resize-pane) --------------------
rex.bind(P .. ">ctrl+h", "pane.resize", { direction = "left" })
rex.bind(P .. ">ctrl+j", "pane.resize", { direction = "down" })
rex.bind(P .. ">ctrl+k", "pane.resize", { direction = "up" })
rex.bind(P .. ">ctrl+l", "pane.resize", { direction = "right" })

-- Repeat mode: Rex has no `bind -r` repeat timer, so prefix+space enters a
-- mode where h/j/k/l focus and ctrl+h/j/k/l resize until escape or enter.
rex.mode("repeat", { exclusive = true })
rex.bind(P .. ">space", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/h", "pane.focus", { direction = "left" })
rex.bind("repeat/j", "pane.focus", { direction = "down" })
rex.bind("repeat/k", "pane.focus", { direction = "up" })
rex.bind("repeat/l", "pane.focus", { direction = "right" })
rex.bind("repeat/ctrl+h", "pane.resize", { direction = "left" })
rex.bind("repeat/ctrl+j", "pane.resize", { direction = "down" })
rex.bind("repeat/ctrl+k", "pane.resize", { direction = "up" })
rex.bind("repeat/ctrl+l", "pane.resize", { direction = "right" })

-- Windows (Rex tabs) and sessions --------------------------------------------
-- tmux: bind c new-window / bind C new-session
rex.bind(P .. ">c", "client.tab.new")
rex.bind(P .. ">shift+c", "session.new")
-- tmux: bind r rename-window / bind R rename-session
rex.bind(P .. ">r", "client.tab.rename")
rex.bind(P .. ">shift+r", "session.rename")
-- tmux: bind w (fzf window picker) -> tab picker for this session (defined below)
rex.bind(P .. ">w", "tab_pick_in_session")

-- tmux defaults you get for free in tmux, so they feel the same here.
-- tmux next-window/previous-window stay inside the session; Rex's
-- client.tab.next walks tabs across all sessions, so use the session API.
-- The app keeps its own selected tab, so ask it (session.select) to show the
-- neighbouring window of the session instead of only moving server focus.
local function cycle_tab(ctx, step)
  local v = rex.session.view{ session_id = ctx.session_id }
  local n = #v.windows
  if n < 2 then return end
  local cur
  for i, w in ipairs(v.windows) do
    if w.focused_block_id == ctx.block_id then cur = i end
  end
  if not cur then
    for i, w in ipairs(v.windows) do
      if w.window_id == v.active_window_id then cur = i end
    end
  end
  cur = cur or 1
  local nxt = v.windows[((cur - 1 + step) % n) + 1]
  rex.client.queue("session.select", { session_id = v.session_id, window_id = nxt.window_id })
end
-- Rex.app shows friendly program names in its sidebar but doesn't expose them,
-- so mirror the ones we see here. Add more as they come up.
local program_names = {
  nvim = "Neovim",
}

-- Pick a tab in the current session (tmux: choose-window), by pane title.
rex.action{
  name  = "tab_pick_in_session",
  title = "Pick Tab in Session…",
  run   = function(ctx)
    local v = rex.session.view{ session_id = ctx.session_id }
    local items = {}
    for _, w in ipairs(v.windows) do
      local function call(method)
        return rex.call("block.method", {
          session_id = v.session_id, block_id = w.focused_block_id, method = method,
        })
      end
      -- A name given with rename wins; then the terminal title if the program
      -- sets one; then the foreground command (like tmux automatic-rename);
      -- then Rex's default "Window <id>" label.
      local renamed = w.label and not w.label:match("^Window %x+$")
      local title = renamed and w.label or nil
      if not title then
        local t = call("title")
        title = t and t.title ~= "" and t.title or nil
      end
      if not title then
        local p = call("process")
        local fg = p and p.foreground
        local cmd = fg and (fg.argv0 or fg.name):gsub("^%-", "")
        title = cmd and (program_names[cmd] or cmd) or w.label
      end
      items[#items + 1] = { id = w.window_id, title = title }
    end
    local id = rex.ui.pick{ title = "Tabs in " .. (v.label or "session"), items = items }
    if id then
      rex.client.queue("session.select", { session_id = v.session_id, window_id = id })
    end
  end,
}
rex.action{
  name  = "tab_next_in_session",
  title = "Next Tab in Session",
  run   = function(ctx) cycle_tab(ctx, 1) end,
}
rex.action{
  name  = "tab_previous_in_session",
  title = "Previous Tab in Session",
  run   = function(ctx) cycle_tab(ctx, -1) end,
}
rex.bind(P .. ">n", "tab_next_in_session")
rex.bind(P .. ">p", "tab_previous_in_session")
rex.bind(P .. ">shift+9", "session.previous") -- (
rex.bind(P .. ">shift+0", "session.next")     -- )
rex.bind(P .. ">s", "session.switch")
rex.bind(P .. ">z", "pane.zoom")
-- ] / [ walk every tab across all sessions (client.tab.next is cross-session).
rex.bind(P .. ">]", "client.tab.next")
rex.bind(P .. ">[", "client.tab.previous")
rex.bind(P .. ">x", "client.tab.close")
rex.bind(P .. ">shift+7", "pane.close") -- &
rex.bind(P .. ">v", "pane.copy_mode.enter")
rex.bind(P .. ">o", "pane.focus_next")
-- base-index 1: prefix+1..9 jumps to tab N
for i = 1, 9 do
  rex.bind(P .. ">" .. i, "client.tab.goto", { index = i })
end

-- Ghostty keybinds -----------------------------------------------------------
-- keybind = ctrl+v=paste_from_clipboard
rex.bind("ctrl+v", "pane.paste")
-- keybind = cmd+shift+r=reload_config
rex.bind("cmd+shift+r", "client.config.reload")
