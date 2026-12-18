local M = {}

---@class CustomOptions
M.defaults = {
}

---@type CustomOptions
M.options = {
}

---@param options? CustomOptions
function M.setup(options)
  M.options = vim.tbl_deep_extend("force", {}, M.defaults, options or {})

  require('custom.claude_review').setup()
end

return M
