-- Affiche une review (fichier JSON) comme diagnostics dans le code, et permet de la trier.
--
-- Format : { "version": 1, "findings": [ { "id", "file" (absolu), "line", "col", "anchor" (contenu de la
-- ligne, sert à la retrouver si le code bouge), "category", "text", "status" (open|accepted|rejected|applied|done),
-- "note" (ta réponse), "reply" (réponse de Claude), "needs_review" (optionnel) } ] }
--
-- <leader>vn s'arrête sur les remarques à trier (ni statut, ni note) et sur celles marquées "needs_review"
-- (à relire). Une remarque "done" n'est plus affichée et <leader>vn ne s'y arrête plus.
--
-- Raccourcis : <leader>vv menu, <leader>vn / <leader>vN remarque à trier suivante / précédente
-- Commandes : :Review [fichier] (va à la première remarque à trier)  :ReviewMenu  :ReviewNext  :ReviewPrev
--             :ReviewAccept  :ReviewReject  :ReviewDone  :ReviewNote  :ReviewPending  :ReviewToggle  :ReviewClear
local M = {}

local ns = vim.api.nvim_create_namespace("claude_review")
-- Les remarques appliquées ("applied") ne sont pas des diagnostics : aucun niveau de diagnostic n'est vert,
-- et changer leurs couleurs toucherait aussi le LSP. Elles sont dessinées à part, en DiagnosticOk.
local ns_ok = vim.api.nvim_create_namespace("claude_review_applied")
local S = vim.diagnostic.severity
local state = { path = nil, data = nil, lines_mode = true, width = 100 }

local ICONS = { open = "", accepted = "✓ ", rejected = "✗ ", done = "✔ ", applied = "⚙ " }

-- Remarque où <leader>vn s'arrête : pas encore répondue (ni statut, ni note), ou à relire ("needs_review").
local function unanswered(f)
  if f.status == "done" then return false end
  return f.needs_review == true or (f.status == "open" and (f.note == nil or f.note == ""))
end

local function severity(f)
  if not unanswered(f) then return S.HINT end -- déjà traitée
  if f.category:find("obsol") then return S.WARN end
  return S.INFO
end

-- Contenu actuel du fichier : celui du buffer s'il est chargé, sinon celui du disque.
local function file_lines(file)
  local buf = vim.fn.bufnr(file)
  if buf > 0 and vim.api.nvim_buf_is_loaded(buf) then
    return vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  end
  return vim.fn.filereadable(file) == 1 and vim.fn.readfile(file) or {}
end

-- Recale f.line sur la ligne la plus proche dont le contenu correspond à l'ancre.
local function reanchor(f, lines)
  if not f.anchor or f.anchor == "" or vim.trim(lines[f.line] or "") == f.anchor then return end
  local best
  for i, l in ipairs(lines) do
    if vim.trim(l) == f.anchor and (not best or math.abs(i - f.line) < math.abs(best - f.line)) then
      best = i
    end
  end
  if best then f.line = best end
end

local function save()
  local text = vim.json.encode(state.data, { indent = "  " })
  vim.fn.writefile(vim.split(text, "\n"), state.path)
end

-- Coupe chaque ligne de text à state.width caractères, entre deux mots.
local function wrap(text)
  local out = {}
  for _, para in ipairs(vim.split(text, "\n", { plain = true })) do
    local line = ""
    for word in para:gmatch("%S+") do
      if line ~= "" and vim.fn.strdisplaywidth(line .. " " .. word) > state.width then
        table.insert(out, line)
        line = "   " .. word
      else
        line = line == "" and word or line .. " " .. word
      end
    end
    table.insert(out, line)
  end
  return table.concat(out, "\n")
end

local function message(f)
  local parts = { ("%s[%s] %s"):format(ICONS[f.status] or "", f.category, f.text) }
  if f.note ~= nil and f.note ~= "" then table.insert(parts, "💬 " .. f.note) end
  if f.reply ~= nil and f.reply ~= "" then table.insert(parts, "🤖 " .. f.reply) end
  return wrap(table.concat(parts, "\n"))
end

-- À appliquer avant tout vim.diagnostic.set : sinon les options globales (virtual_text) s'appliquent aussi.
local function apply_config()
  vim.diagnostic.config({
    virtual_lines = state.lines_mode,
    virtual_text = not state.lines_mode and { prefix = "●", spacing = 4 } or false,
    signs = true, underline = false, severity_sort = true,
  }, ns)
end

-- Remarques appliquées : lignes virtuelles (ou texte en fin de ligne) et signe, en vert.
local function draw_applied(buf, findings, nlines)
  for _, f in ipairs(findings) do
    local lnum = math.min(f.line, math.max(nlines, 1)) - 1
    local col = math.max((f.col or 1) - 1, 0)
    local msg_lines = vim.split(message(f), "\n", { plain = true })
    local mark = { sign_text = "✔", sign_hl_group = "DiagnosticSignOk" }
    if state.lines_mode then
      local indent = string.rep(" ", col)
      mark.virt_lines = {}
      for i, l in ipairs(msg_lines) do
        table.insert(mark.virt_lines, { { indent .. (i == 1 and "└ " or "  ") .. l, "DiagnosticOk" } })
      end
    else
      mark.virt_text = { { "● " .. table.concat(msg_lines, " "), "DiagnosticOk" } }
    end
    pcall(vim.api.nvim_buf_set_extmark, buf, ns_ok, lnum, 0, mark)
  end
end

-- Les diagnostics ne sont posés que sur les buffers chargés : les autres le seront par l'autocmd BufReadPost.
-- (Sur un buffer non chargé, Neovim différerait l'affichage avec des options figées.)
function M.render()
  apply_config()
  vim.diagnostic.reset(ns)
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) then vim.api.nvim_buf_clear_namespace(b, ns_ok, 0, -1) end
  end
  if not state.data then return end
  local by_file = {}
  for _, f in ipairs(state.data.findings) do
    if f.status ~= "done" then
      by_file[f.file] = by_file[f.file] or {}
      table.insert(by_file[f.file], f)
    end
  end
  for file, findings in pairs(by_file) do
    local lines = file_lines(file)
    local diags, applied = {}, {}
    for _, f in ipairs(findings) do
      reanchor(f, lines)
      if f.status == "applied" then table.insert(applied, f) else table.insert(diags, {
        lnum = math.min(f.line, math.max(#lines, 1)) - 1, col = math.max((f.col or 1) - 1, 0),
        message = message(f), severity = severity(f), source = "review", user_data = { id = f.id },
      }) end
    end
    local buf = vim.fn.bufnr(file)
    if buf > 0 and vim.api.nvim_buf_is_loaded(buf) then
      vim.diagnostic.set(ns, buf, diags)
      draw_applied(buf, applied, #lines)
    end
  end
end

function M.load(path)
  path = vim.fn.fnamemodify(path, ":p")
  state.path = path
  state.data = vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
  M.render()
  local open = 0
  for _, f in ipairs(state.data.findings) do if unanswered(f) then open = open + 1 end end
  vim.notify(("Review : %d remarques, %d à voir"):format(#state.data.findings, open))
  M.next(1, true)
end

local function jump(f)
  if vim.api.nvim_buf_get_name(0) ~= f.file then vim.cmd.edit(vim.fn.fnameescape(f.file)) end
  local line = math.min(f.line, vim.api.nvim_buf_line_count(0)) -- la ligne a pu disparaître
  vim.api.nvim_win_set_cursor(0, { line, math.max((f.col or 1) - 1, 0) })
  vim.cmd("normal! zz")
end

-- Remarque sans réponse suivante (dir = 1) ou précédente (dir = -1), dans l'ordre fichier puis ligne, en
-- bouclant. from_start : va à la première.
function M.next(dir, from_start)
  if not state.data then return end
  local open = vim.tbl_filter(unanswered, state.data.findings)
  if #open == 0 then return vim.notify("Review : plus rien à voir") end
  table.sort(open, function(a, b) return a.file < b.file or (a.file == b.file and a.line < b.line) end)
  if from_start then return jump(open[1]) end
  local file, line = vim.api.nvim_buf_get_name(0), vim.api.nvim_win_get_cursor(0)[1]
  local function after(f) return f.file > file or (f.file == file and f.line > line) end
  local function before(f) return f.file < file or (f.file == file and f.line < line) end
  if dir > 0 then
    for _, f in ipairs(open) do if after(f) then return jump(f) end end
    jump(open[1])
  else
    for i = #open, 1, -1 do if before(open[i]) then return jump(open[i]) end end
    jump(open[#open])
  end
end

local function findings_at_cursor()
  if not state.data then return {} end
  local file = vim.api.nvim_buf_get_name(0)
  local line = vim.api.nvim_win_get_cursor(0)[1]
  return vim.tbl_filter(function(f) return f.status ~= "done" and f.file == file and f.line == line end, state.data.findings)
end

-- Remarque(s) sur la ligne du curseur ; choix s'il y en a plusieurs.
local function with_finding_at_cursor(cb)
  if not state.data then return vim.notify("Aucune review chargée (:Review fichier.json)", vim.log.levels.WARN) end
  local here = findings_at_cursor()
  if #here == 0 then return vim.notify("Pas de remarque sur cette ligne", vim.log.levels.WARN) end
  if #here == 1 then return cb(here[1]) end
  vim.ui.select(here, { prompt = "Quelle remarque ?", format_item = function(f) return ("[%s] %s"):format(f.category, f.text) end },
    function(f) if f then cb(f) end end)
end

local function set_status(status)
  with_finding_at_cursor(function(f)
    f.status = status
    save(); M.render()
  end)
end

function M.note()
  with_finding_at_cursor(function(f)
    vim.ui.input({ prompt = "Note : ", default = f.note or "" }, function(input)
      if input == nil then return end -- annulé
      f.note = input
      save(); M.render()
    end)
  end)
end

function M.pending()
  if not state.data then return end
  local items = {}
  for _, f in ipairs(state.data.findings) do
    if unanswered(f) then
      table.insert(items, { filename = f.file, lnum = f.line, col = f.col, text = ("[%s] %s"):format(f.category, f.text) })
    end
  end
  vim.fn.setqflist({}, " ", { title = "Review : à voir", items = items })
  vim.cmd.copen()
end

-- Menu (Telescope via vim.ui.select) : actions sur la remarque du curseur s'il y en a une, puis navigation.
function M.menu()
  if not state.data then return vim.notify("Aucune review chargée (:Review fichier.json)", vim.log.levels.WARN) end
  local actions = {}
  if #findings_at_cursor() > 0 then
    vim.list_extend(actions, {
      { "✓ Accepter (Claude l'applique)", function() set_status("accepted") end },
      { "✗ Rejeter", function() set_status("rejected") end },
      { "✔ Fait (masquer)", function() set_status("done") end },
      { "💬 Note", M.note },
      { "↺ Remettre à trier", function() set_status("open") end },
    })
  end
  vim.list_extend(actions, {
    { "→ Remarque suivante", function() M.next(1) end },
    { "← Remarque précédente", function() M.next(-1) end },
    { "☰ Liste à voir (quickfix)", M.pending },
    { "⇅ Affichage : sous la ligne / fin de ligne", function() state.lines_mode = not state.lines_mode; M.render() end },
  })
  vim.ui.select(actions, { prompt = "Review", format_item = function(a) return a[1] end },
    function(a) if a then a[2]() end end)
end

function M.setup(opts)
  apply_config()
  opts = opts or {}
  state.width = opts.width or state.width
  local prefix = opts.prefix or "<leader>v"
  local cmd = vim.api.nvim_create_user_command
  cmd("Review", function(o)
    if o.args ~= "" then M.load(o.args) elseif state.path then M.load(state.path) end
  end, { nargs = "?", complete = "file" })
  cmd("ReviewAccept", function() set_status("accepted") end, {})
  cmd("ReviewReject", function() set_status("rejected") end, {})
  cmd("ReviewDone", function() set_status("done") end, {})
  cmd("ReviewNote", M.note, {})
  cmd("ReviewPending", M.pending, {})
  cmd("ReviewToggle", function() state.lines_mode = not state.lines_mode; M.render() end, {})
  cmd("ReviewClear", function() state.data, state.path = nil, nil; M.render() end, {})
  cmd("ReviewNext", function() M.next(1) end, {})
  cmd("ReviewPrev", function() M.next(-1) end, {})
  cmd("ReviewMenu", M.menu, {})

  local map = function(lhs, rhs, desc) vim.keymap.set("n", prefix .. lhs, rhs, { desc = "Review: " .. desc }) end
  map("v", M.menu, "menu")
  map("n", function() M.next(1) end, "suivante")
  map("N", function() M.next(-1) end, "précédente")

  -- recale les remarques quand un fichier est (re)lu ou sauvegardé
  vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost" }, {
    group = vim.api.nvim_create_augroup("claude_review", { clear = true }),
    callback = function() if state.data then M.render() end end,
  })
end

return M
