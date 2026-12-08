-- Tells the desktop island about this Neovim's diagnostics: error and warning counts, and the
-- first few, so the island can show a badge and jump to them. Loaded by a lazy.nvim spec:
--   { dir = "<where you cloned islet>/nvim", name = "islet", event = "VeryLazy",
--     config = function() require("islet").setup() end }
local M = {}

-- This repository, wherever it is: three folders above this file (nvim/lua/islet/init.lua)
local SHELL = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h:h:h")
local MAX_ITEMS = 6
local sev = vim.diagnostic.severity

local last = ""
local pids = nil
local timer = nil

local function send(obj, wait)
  local ok, job = pcall(vim.system, { "qs", "ipc", "-p", SHELL, "call", "nvim", "event", vim.json.encode(obj) },
    { text = true })
  if ok and wait then pcall(job.wait, job, 1000) end
end

-- This Neovim's ancestors: the island focuses the terminal window that runs one of them
local function ancestors()
  local out, pid = {}, vim.fn.getpid()
  for _ = 1, 12 do
    local f = io.open("/proc/" .. pid .. "/stat")
    if not f then break end
    local stat = f:read "*a"
    f:close()
    local ppid = tonumber(stat:match "%)%s+%S+%s+(%d+)")
    if not ppid or ppid <= 1 then break end
    table.insert(out, ppid)
    pid = ppid
  end
  return out
end

local function collect()
  local cur = vim.api.nvim_get_current_buf()
  local errors, warnings, items = 0, 0, {}
  for _, d in ipairs(vim.diagnostic.get(nil, { severity = { min = sev.WARN } })) do
    -- Only files you have open: language servers also report on files they merely scanned
    -- (a library, the rest of the workspace), which sit in hidden, unlisted buffers
    local name = vim.api.nvim_buf_is_valid(d.bufnr) and vim.bo[d.bufnr].buflisted
        and vim.api.nvim_buf_get_name(d.bufnr) or ""
    if name ~= "" then
      if d.severity == sev.ERROR then errors = errors + 1 else warnings = warnings + 1 end
      table.insert(items, {
        file = name, rel = vim.fn.fnamemodify(name, ":~:."), line = d.lnum + 1, col = d.col + 1,
        sev = d.severity == sev.ERROR and "error" or "warn",
        msg = (d.message:gsub("\n.*", "")):sub(1, 200), cur = d.bufnr == cur,
      })
    end
  end
  -- Errors first, then this buffer's, then by place
  table.sort(items, function(a, b)
    if a.sev ~= b.sev then return a.sev == "error" end
    if a.cur ~= b.cur then return a.cur end
    if a.file ~= b.file then return a.file < b.file end
    return a.line < b.line
  end)
  local top = {}
  for i = 1, math.min(MAX_ITEMS, #items) do top[i] = items[i] end
  local bufname = vim.api.nvim_buf_get_name(cur)
  return {
    event = "diag", server = vim.v.servername, project = vim.fn.fnamemodify(vim.fn.getcwd(), ":t"),
    file = bufname ~= "" and vim.fn.fnamemodify(bufname, ":t") or "", errors = errors, warnings = warnings,
    items = top,
  }
end

local function push(force)
  local info = collect()
  local key = vim.json.encode(info)
  if key == last and not force then return end
  last = key
  pids = pids or ancestors()
  info.pids = pids
  info.zellij = vim.env.ZELLIJ_SESSION_NAME or ""
  info.pane = vim.env.ZELLIJ_PANE_ID or ""
  send(info)
end

-- Diagnostics change in bursts while typing: send once things settle
local function schedule()
  timer:stop()
  timer:start(400, 0, vim.schedule_wrap(function() push(false) end))
end

function M.setup()
  if vim.fn.executable "qs" == 0 or vim.v.servername == "" then return end
  timer = vim.uv.new_timer()
  local group = vim.api.nvim_create_augroup("islet", { clear = true })
  vim.api.nvim_create_autocmd({ "DiagnosticChanged", "BufEnter", "BufDelete" }, { group = group, callback = schedule })
  -- The island follows the Neovim you're in, and hides this one while its terminal shows
  -- another zellij tab or pane (it asks zellij which pane is focused)
  vim.api.nvim_create_autocmd("FocusGained", { group = group, callback = function() push(true) end })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function() send({ event = "leave", server = vim.v.servername }, true) end,
  })
  push(true)
end

return M
