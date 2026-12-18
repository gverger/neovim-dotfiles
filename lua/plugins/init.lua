return {
  "folke/lazy.nvim",
  'tpope/vim-rhubarb',
  {
    'shumphrey/fugitive-gitlab.vim',
    lazy = false,
    dependencies = {
      'tpope/vim-fugitive',
    },
    keys = {
      { "<leader>gs", "<cmd>Git<CR>" },
    },
    config = function()
      vim.g.fugitive_gitlab_domains = { "https://gitlab.artelys.lan/" }
    end
  },
  'tpope/vim-eunuch',
  'tpope/vim-projectionist',
  'bronson/vim-trailing-whitespace',
  'tmhedberg/matchit',
  'tpope/vim-dispatch',
  'christoomey/vim-tmux-navigator',
  {
    'janko-m/vim-test',
    keys = {
      { "<leader>sf", ":TestFile<CR>" },
      { "<leader>ss", ":TestNearest<CR>" },
      { "<leader>sl", ":TestLast<CR>" },
      { "<leader>sg", ":TestVisit<CR>" },
    },
    config = function()
      vim.g["test#strategy"] = "dispatch"
      vim.g["test#preserve_screen"] = 1
    end,
  },
  {
    "rcasia/neotest-java",
    ft = "java",
    dependencies = {
      "mfussenegger/nvim-jdtls",
      "mfussenegger/nvim-dap",
      "rcarriga/nvim-dap-ui",
      "theHamsta/nvim-dap-virtual-text",
    },
  },
  { 'nvim-neotest/neotest-vim-test' },
  { "fredrikaverpil/neotest-golang", version = "*", ft = "go" },
  {
    'nvim-neotest/neotest',
    dependencies = {
      "nvim-neotest/nvim-nio",
      "nvim-lua/plenary.nvim",
      "nvim-treesitter/nvim-treesitter",
    },
    opts = {
      adapters = {
        ["neotest-golang"] = { runner = "gotestsum" },
        ["neotest-vim-test"] = { ignore_file_types = { "cs", "java", "go" } },
        ["neotest-java"] = {},
      },
    },
    keys = {
      { "<leader>dt",
        function()
          vim.keymap.set({ "n" }, "<leader>dt", function()
            local l, c = unpack(vim.api.nvim_win_get_cursor(0))
            vim.api.nvim_buf_set_mark(0, "T", l, c, {})
            require 'neotest'.run.run()
          end)
        end
      },

    },
    config = function(_, opts)
      local neotest_ns = vim.api.nvim_create_namespace("neotest")
      vim.diagnostic.config({
        virtual_text = {
          format = function(diagnostic)
            -- Replace newline and tab characters with space for more compact diagnostics
            local message = diagnostic.message:gsub("\n", " "):gsub("\t", " "):gsub("%s+", " "):gsub("^%s+", "")
            return message
          end,
        },
      }, neotest_ns)

      if opts.adapters then
        local adapters = {}
        for name, config in pairs(opts.adapters or {}) do
          if type(name) == "number" then
            if type(config) == "string" then
              config = require(config)
            end
            adapters[#adapters + 1] = config
          elseif config ~= false then
            local adapter = require(name)
            if type(config) == "table" and not vim.tbl_isempty(config) then
              local meta = getmetatable(adapter)
              if adapter.setup then
                adapter.setup(config)
              elseif adapter.adapter then
                adapter.adapter(config)
                adapter = adapter.adapter
              elseif meta and meta.__call then
                adapter = adapter(config)
              else
                error("Adapter " .. name .. " does not support setup")
              end
            end
            adapters[#adapters + 1] = adapter
          end
        end
        opts.adapters = adapters
      end

      require("neotest").setup(opts)
    end,
  },
  'tpope/vim-surround',
  'tpope/vim-repeat',
  'AndrewRadev/splitjoin.vim',
  'junegunn/fzf',
  {
    'junegunn/fzf.vim',
    build = function()
      vim.cmd("call fzf#install()")
    end,
  },
  {
    'lewis6991/gitsigns.nvim',
    event = "BufWinEnter",
    keys = {
      { "<leader>hi", ":Gitsigns preview_hunk<CR>", desc = "Preview Git Hunk" },
      { "<leader>hu", ":Gitsigns reset_hunk<CR>",   desc = "Reset Hunk" },
      { "<leader>hn", ":Gitsigns next_hunk<CR>",    desc = "Go to next hunk" },
      { "<leader>hN", ":Gitsigns prev_hunk<CR>",    desc = "Go to prev hunk" },
      { "<leader>hs", ":Gitsigns stage_hunk<CR>",   desc = "Stage hunk" },
      { "<leader>hb", ":Gitsigns blame_line<CR>",   desc = "Blame line" },
    },
    config = function()
      require('gitsigns').setup({
        signs = {
          add          = { text = '│', },
          change       = { text = '│', },
          delete       = { text = '_', },
          topdelete    = { text = '‾', },
          changedelete = { text = '~', },
        },
        numhl = true,
      }
      )
    end
  },
  'stevearc/dressing.nvim',
  'nvim-tree/nvim-web-devicons',
  {
    'mileszs/ack.vim',
    keys = {
      { "<leader>a", ":Ack! ", desc = "Ack" },
    },
  },
  -- 'christoomey/vim-system-copy',
  'qpkorr/vim-bufkill',
  {
    "folke/lazydev.nvim",
    ft = "lua", -- only load on lua files
    opts = {
      library = {
        -- See the configuration section for more details
        -- Load luvit types when the `vim.uv` word is found
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
      },
    },
  },
  -- 'alok/notational-fzf-vim',
  'sindrets/diffview.nvim',
  {
    'ellisonleao/carbon-now.nvim',
    lazy = true,
    config = function()
      local carbon = require('carbon-now')
      carbon.setup({
        use_reg = "+",
        -- open_cmd="",
        open_cmd = "/mnt/c/Program Files/Google/Chrome/Application/chrome.exe",
        options = {
          theme = "material",
          -- font_size = "14px",
          font_family = "",
          font_size = "",
          bg = "white",
          titlebar = "",
          drop_shadow = true,
          window_theme = "",
          line_numbers = false,
          line_height = "",
          watermark = false,
          width = "",
        }
      })
    end
  },
  {
    'itchyny/lightline.vim',
    dependencies = {
      'tpope/vim-fugitive',
    },
    config = function()
      vim.cmd([[
    let g:lightline = {
          \ 'colorscheme': "zenbones",
          \ 'component': {
          \   'lineinfo': "\ %3l\xee\xaa\x9d\xee\xaa\x9f%-2v%<",
          \ },
          \ 'active': {
          \   'left': [ [ 'mode', 'paste' ],
          \             [ 'currentfunction', 'lsp_diagnostic_hints', 'readonly', 'is_modified', 'filename' ] ],
          \   'right': [ [ 'lineinfo' ],
          \              [ 'filetype' ],
          \              [ 'fugitive' ],
          \              [ 'macro' ] ]
          \ },
          \ 'component_function': {
          \   'readonly': 'LightlineReadonly',
          \   'is_modified': 'LightlineModified',
          \   'fugitive': 'LightlineFugitive',
          \   'currentfunction': 'CocCurrentFunction',
          \   'lsp_diagnostic_hints': 'LspHints',
          \   'filename': 'Filename',
          \   'macro': 'Macro'
          \ },
          \ 'subseparator': { 'left': "\xee\x82\xb9", 'right': "\xee\x82\xbb" },
          \ 'separator' : { 'left': "\xee\x82\xb8", 'right': "\xee\x82\xba" },
          \ }

    function! Macro()
      " if ! luaeval("require('noice').api.statusline.mode.has()")
      "   return ""
      " endif
      " return luaeval("require('noice').api.statusline.mode.get()")
      return ""
    endfunction

    function! LightlineModified()
      return &modified ? "\xee\x89\x80" : ''
    endfunction

    function! LightlineReadonly()
      return &readonly ? '' : ''
    endfunction

    function! LightlineFugitive()
      if ! FugitiveIsGitDir()
        return 'not in git'
      endif
      let branch = FugitiveHead()
      return branch !=# '' ? ' '.branch : FugitiveStatusline()
    endfunction

    function! Filename()
      let file = expand("%:f")
      if file[0:5] == "jdt://"
        return split(file, "?")[0]
      endif
      return file
    endfunction

    set noshowmode " don't show mode at the bottom as it is displayed in lightline
    ]])
    end
  },

  {
    'jpalardy/vim-slime',
    lazy = true,
    keys = {
      { "<leader>cc", "<Plug>SlimeParagraphSend" },
    },
    config = function()
      vim.cmd([[
      let g:slime_target="tmux"
      let g:slime_default_config = {"socket_name": split($TMUX, ",")[0], "target_pane": ":.2"}
      ]])
    end,
  },
  {
    'sbdchd/neoformat',
    config = function()
      vim.g.neoformat_enabled_python = { "black", "isort" }
      vim.g.neoformat_enabled_json = { "prettier" }
      vim.g.neoformat_enabled_csharp = { "csharpier" }
      vim.g.neoformat_enabled_ruby = { "rufo" }
      vim.g.neoformat_run_all_formatters = 1
    end,
  },
  {
    "mireq/large_file",
    config = function()
      require("large_file").setup()
      -- :DoMatchParen/:NoMatchParen font un `windo` puis reviennent à la fenêtre
      -- par son numéro : depuis une fenêtre flottante (Telescope), le focus
      -- atterrit ailleurs. On ne bascule matchparen que depuis une fenêtre normale.
      vim.api.nvim_clear_autocmds({ group = "LargeFileAutocmds", event = "BufEnter" })
      vim.api.nvim_create_autocmd("BufEnter", {
        group = "LargeFileAutocmds",
        callback = function(ev)
          if vim.api.nvim_win_get_config(0).relative ~= "" then
            return
          end
          if vim.b[ev.buf].is_large_file then
            if vim.g.loaded_matchparen then
              vim.cmd("NoMatchParen")
            end
          elseif not vim.g.loaded_matchparen then
            vim.cmd("DoMatchParen")
          end
        end,
      })
    end
  }, }
