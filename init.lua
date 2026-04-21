-- ============================================================================
-- Minimal Neovim config — Python-first, no Mason, nvim 0.11+ native LSP.
-- ============================================================================

vim.g.mapleader = " "
vim.g.maplocalleader = ","
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- ---- Options --------------------------------------------------------------
local o = vim.opt
o.number = true
o.relativenumber = true
o.tabstop = 4
o.shiftwidth = 4
o.expandtab = true
o.smartindent = true
o.signcolumn = "yes"
o.termguicolors = true
o.clipboard = "unnamedplus"
o.undofile = true
o.ignorecase = true
o.smartcase = true
o.scrolloff = 8
o.splitright = true
o.splitbelow = true
o.wrap = false
o.mouse = "a"
o.updatetime = 250
o.completeopt = { "menu", "menuone", "noselect" }

-- ---- Workspace + Python path detection ------------------------------------
local function find_workspace_root()
  local dir = vim.fn.getcwd()
  local uv_workspace_root, last_pyproject, nearest_venv
  while dir ~= "/" do
    if not nearest_venv and vim.fn.executable(dir .. "/.venv/bin/python") == 1 then
      nearest_venv = dir
    end
    local pyproject = dir .. "/pyproject.toml"
    if vim.fn.filereadable(pyproject) == 1 then
      last_pyproject = last_pyproject or dir
      for _, line in ipairs(vim.fn.readfile(pyproject)) do
        if line:match("^%[tool%.uv%.workspace%]") then
          uv_workspace_root = dir
          break
        end
      end
      if uv_workspace_root then break end
    end
    dir = vim.fn.fnamemodify(dir, ":h")
  end
  return uv_workspace_root or nearest_venv or last_pyproject or vim.fn.getcwd()
end

local project_dir = vim.fn.getcwd()
local workspace_root = find_workspace_root()
local python_path = workspace_root .. "/.venv/bin/python"
if vim.fn.executable(python_path) ~= 1 then python_path = nil end
if python_path then vim.g.python3_host_prog = python_path end

-- ---- Bootstrap lazy.nvim --------------------------------------------------
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  vim.fn.system({
    "git", "clone", "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git", "--branch=stable", lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

-- ---- Plugins --------------------------------------------------------------
require("lazy").setup({
  {
    "catppuccin/nvim",
    name = "catppuccin",
    priority = 1000,
    config = function()
      require("catppuccin").setup({ flavour = "mocha" })
      vim.cmd.colorscheme("catppuccin")
    end,
  },

  {
    "nvim-treesitter/nvim-treesitter",
    branch = "master",
    build = ":TSUpdate",
    config = function()
      require("nvim-treesitter.configs").setup({
        ensure_installed = {
          "python", "lua", "vim", "vimdoc", "bash",
          "json", "yaml", "toml", "markdown", "markdown_inline",
        },
        highlight = { enable = true },
        indent = { enable = true },
      })
    end,
  },

  { "nvim-lua/plenary.nvim", lazy = true },

  {
    "nvim-telescope/telescope.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    cmd = "Telescope",
    keys = {
      { "<leader>ff", function() require("telescope.builtin").find_files() end, desc = "Find files" },
      { "<leader>fg", function() require("telescope.builtin").live_grep() end, desc = "Live grep" },
      { "<leader>fb", function() require("telescope.builtin").buffers() end, desc = "Buffers" },
      { "<leader>fh", function() require("telescope.builtin").help_tags() end, desc = "Help" },
      { "<leader>fs", function() require("telescope.builtin").lsp_document_symbols() end, desc = "Symbols" },
      { "<leader>fd", function() require("telescope.builtin").diagnostics() end, desc = "Diagnostics" },
    },
    opts = {
      defaults = {
        file_ignore_patterns = { "%.git/", "__pycache__/", "%.venv/", "node_modules/" },
      },
    },
  },

  {
    "stevearc/oil.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    lazy = false,
    opts = {
      default_file_explorer = false,
      view_options = { show_hidden = true },
    },
    keys = { { "-", "<cmd>Oil<cr>", desc = "Open parent dir" } },
  },

  { "nvim-tree/nvim-web-devicons", lazy = true },

  {
    "akinsho/bufferline.nvim",
    version = "*",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    event = "VeryLazy",
    opts = {
      options = {
        diagnostics = "nvim_lsp",
        offsets = {
          { filetype = "NvimTree", text = "Files", highlight = "Directory", separator = true },
        },
        show_buffer_close_icons = false,
        show_close_icon = false,
        separator_style = "thin",
      },
    },
    keys = {
      { "]b", "<cmd>BufferLineCycleNext<cr>", desc = "Next buffer" },
      { "[b", "<cmd>BufferLineCyclePrev<cr>", desc = "Prev buffer" },
      { "<leader>bd", "<cmd>bdelete<cr>",     desc = "Delete buffer" },
    },
  },

  {
    "nvim-tree/nvim-tree.lua",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    keys = { { "<leader>e", "<cmd>NvimTreeToggle<cr>", desc = "Toggle file tree" } },
    opts = {
      filters = { dotfiles = false },
      renderer = { group_empty = true },
    },
  },

  {
    "saghen/blink.cmp",
    version = "*",
    opts = {
      keymap = { preset = "default" },
      completion = {
        accept = { auto_brackets = { enabled = true } },
        documentation = { auto_show = true, auto_show_delay_ms = 200 },
      },
      sources = { default = { "lsp", "path", "buffer" } },
      signature = { enabled = true },
    },
  },

  {
    "neovim/nvim-lspconfig",
    dependencies = { "saghen/blink.cmp" },
    config = function()
      local caps = require("blink.cmp").get_lsp_capabilities()

      vim.lsp.config("*", { capabilities = caps })

      vim.lsp.config("basedpyright", {
        settings = {
          basedpyright = {
            analysis = {
              autoSearchPaths = true,
              useLibraryCodeForTypes = true,
              diagnosticMode = "openFilesOnly",
            },
          },
          python = python_path and { pythonPath = python_path } or nil,
        },
      })

      local servers = { "basedpyright", "ruff" }
      if vim.fn.executable("lua-language-server") == 1 then
        vim.lsp.config("lua_ls", {
          settings = { Lua = {
            runtime = { version = "LuaJIT" },
            diagnostics = { globals = { "vim" } },
            workspace = { library = vim.api.nvim_get_runtime_file("", true), checkThirdParty = false },
            telemetry = { enable = false },
          } },
        })
        table.insert(servers, "lua_ls")
      end
      vim.lsp.enable(servers)
    end,
  },
})

-- ---- Diagnostics ----------------------------------------------------------
vim.diagnostic.config({
  virtual_text = { prefix = "●", spacing = 2, source = "if_many" },
  underline = true,
  severity_sort = true,
  update_in_insert = false,
  float = { border = "rounded", source = true },
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = "E",
      [vim.diagnostic.severity.WARN]  = "W",
      [vim.diagnostic.severity.INFO]  = "I",
      [vim.diagnostic.severity.HINT]  = "H",
    },
  },
})

-- ---- LSP keymaps on attach ------------------------------------------------
vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    local buf = args.buf
    local function map(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc, silent = true })
    end
    map("gd", vim.lsp.buf.definition, "Go to definition")
    map("gD", vim.lsp.buf.declaration, "Go to declaration")
    map("gr", vim.lsp.buf.references, "References")
    map("gi", vim.lsp.buf.implementation, "Implementation")
    map("gy", vim.lsp.buf.type_definition, "Type definition")
    map("K", vim.lsp.buf.hover, "Hover")
    map("<leader>rn", vim.lsp.buf.rename, "Rename")
    map("<leader>ca", vim.lsp.buf.code_action, "Code action")
    map("<leader>f", function() vim.lsp.buf.format({ async = false }) end, "Format")
    map("[d", function() vim.diagnostic.jump({ count = -1, float = true }) end, "Prev diagnostic")
    map("]d", function() vim.diagnostic.jump({ count = 1, float = true }) end, "Next diagnostic")
    map("<leader>D", vim.diagnostic.open_float, "Line diagnostics")
  end,
})

-- ---- Format on save for Python --------------------------------------------
vim.api.nvim_create_autocmd("BufWritePre", {
  pattern = { "*.py" },
  callback = function() vim.lsp.buf.format({ async = false, timeout_ms = 2000 }) end,
})

-- ---- Misc keymaps ---------------------------------------------------------
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<cr>", { desc = "Clear search highlight" })
vim.keymap.set("n", "<leader>w", "<cmd>w<cr>", { desc = "Save" })
vim.keymap.set("n", "<leader>q", "<cmd>q<cr>", { desc = "Quit" })
vim.keymap.set("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })
vim.keymap.set("n", "<C-Up>",    "<cmd>resize +2<cr>",          { desc = "Increase height" })
vim.keymap.set("n", "<C-Down>",  "<cmd>resize -2<cr>",          { desc = "Decrease height" })
vim.keymap.set("n", "<C-Left>",  "<cmd>vertical resize -2<cr>", { desc = "Decrease width" })
vim.keymap.set("n", "<C-Right>", "<cmd>vertical resize +2<cr>", { desc = "Increase width" })

-- ---- 4-pane dev layout ----------------------------------------------------
-- Layout:
--   +------------+------------------+
--   |   code     |  ruff check -w   |
--   +------------+------------------+
--   |  terminal  |  ty check -w     |
--   +------------+------------------+
local function open_term(cmd)
  vim.cmd("noautocmd enew")
  vim.fn.termopen(cmd, { cwd = workspace_root })
  vim.bo.bufhidden = "wipe"
end

local function dev_layout()
  local code_win = vim.api.nvim_get_current_win()

  vim.cmd("botright vsplit")
  open_term({ "uv", "run", "ruff", "check", "--watch", project_dir })
  local ruff_win = vim.api.nvim_get_current_win()

  vim.cmd("belowright split")
  open_term({ "uv", "run", "ty", "check", "--watch", project_dir })

  vim.api.nvim_set_current_win(code_win)
  vim.cmd("belowright split")
  open_term({ vim.o.shell })

  vim.api.nvim_set_current_win(code_win)
  require("oil").open(project_dir)

  -- rebalance: equal widths, then shrink bottom rows
  vim.cmd("wincmd =")
end

vim.api.nvim_create_user_command("Dev", dev_layout, { desc = "Open 4-pane dev layout" })

-- Auto-open on launch in a Python project (file, dir, or no arg)
local function in_python_project()
  return workspace_root
    and (vim.fn.filereadable(workspace_root .. "/pyproject.toml") == 1
      or vim.fn.isdirectory(workspace_root .. "/.venv") == 1)
end

vim.api.nvim_create_autocmd("VimEnter", {
  callback = function()
    local argc = vim.fn.argc()
    if argc > 1 then return end
    if argc == 1 then
      local arg = vim.fn.argv(0)
      local is_py = vim.fn.filereadable(arg) == 1 and arg:match("%.py$")
      local is_dir = vim.fn.isdirectory(arg) == 1
      if not (is_py or is_dir) then return end
    end
    if not in_python_project() then return end
    vim.schedule(dev_layout)
  end,
})
