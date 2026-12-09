local out = { sessions = {} }

local clients = rex.call("client.list")
for _, c in ipairs((clients and clients.clients) or {}) do
  if c.info and c.info.kind == "app" and c.info.platform == "macos" and c.connection_state == "connected" then
    out.client_id = c.client_id
    out.client_pid = c.principal and c.principal.pid
  end
end

local list = rex.call("session.list")
for _, s in ipairs((list and list.sessions) or {}) do
  -- session.view fails with 409 on a session this connection has not attached
  rex.call("session.attach", { session_id = s.session_id })
  local v = rex.call("session.view", { session_id = s.session_id })
  if v then
    local tabs = {}
    for _, w in ipairs(v.windows or {}) do
      local records = {}
      for _, l in ipairs(w.layers or {}) do
        for _, b in ipairs(l.blocks or {}) do
          local st = rex.call("block.method", { session_id = s.session_id, block_id = b.block_id, method = "program_status" })
          for _, r in ipairs((st and st.records) or {}) do
            r.block_id = b.block_id
            table.insert(records, r)
          end
        end
      end
      local t = w.focused_block_id and rex.call("block.method", { session_id = s.session_id, block_id = w.focused_block_id, method = "title" })
      table.insert(tabs, { window_id = w.window_id, label = w.label, title = t and t.title, focused_block_id = w.focused_block_id, records = records })
    end
    table.insert(out.sessions, { session_id = s.session_id, label = s.label, active_window_id = v.active_window_id, tabs = tabs })
  end
end

return out
