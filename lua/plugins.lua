return {
  {
    "morhetz/gruvbox",
    priority = 1000,
    lazy = false,
    config = function()
      vim.cmd.colorscheme("gruvbox")
    end,
  },

  {
    "hrsh7th/nvim-cmp",
    event = "InsertEnter",
    dependencies = {
      "hrsh7th/cmp-nvim-lsp",
      "hrsh7th/cmp-buffer",
      "hrsh7th/cmp-path",
    },
    config = function()
      require("completion")
    end,
  },
  { "hrsh7th/cmp-nvim-lsp" },
  { "hrsh7th/cmp-buffer" },
  { "hrsh7th/cmp-path" },
  {
    "mg979/vim-visual-multi",
    branch = "master",
    keys = { "<C-n>", "<C-Down>", "<C-Up>" },
  },

  {
    "preservim/nerdtree",
    cmd = "NERDTreeToggle",
    keys = {
      { "<leader>n", "<cmd>NERDTreeFocus<CR>", desc = "NERDTree Focus" },
      { "<C-t>", "<cmd>NERDTreeToggle<CR>", desc = "Toggle NERDTree" },
    },
  },

  {
    "mfussenegger/nvim-dap",
    dependencies = { "nvim-neotest/nvim-nio" },
    config = function()
      require("dap")
    end,
  },
  {
    "rcarriga/nvim-dap-ui",
    dependencies = { "mfussenegger/nvim-dap" },
    config = true,
  },

  {
    "nvim-telescope/telescope.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
      { "<leader>ff", "<cmd>Telescope find_files<CR>", desc = "Find files" },
      { "<leader>fg", "<cmd>Telescope live_grep<CR>", desc = "Live grep" },
      { "<leader>fb", "<cmd>Telescope buffers<CR>", desc = "Buffers" },
      { "<leader>fh", "<cmd>Telescope help_tags<CR>", desc = "Help tags" },
    },
  },

  {
    "nvim-treesitter/nvim-treesitter",
    build = ":TSUpdate",
    config = function()
      require("nvim-treesitter").setup({
        ensure_installed = { "c", "cpp", "c_sharp", "lua", "vim", "vimdoc" },
        auto_install = true,
        highlight = { enable = true },
        indent = { enable = true },
      })
    end,
  },

  {
    "olimorris/codecompanion.nvim",
    dependencies = {
      "nvim-lua/plenary.nvim",
      "nvim-treesitter/nvim-treesitter",
    },
    cmd = "CodeCompanionChat",
    keys = {
      { "<leader>aa", "<cmd>CodeCompanionChat Toggle<CR>", desc = "AI Chat" },
      { "<leader>ai", "<cmd>CodeCompanion /inline<CR>", mode = "v", desc = "Inline AI" },
    },
    opts = {
      adapters = {
        acp = {
          opencode = function()
            return require("codecompanion.adapters").extend("opencode", {
              commands = {
                default = { "C:/msys64/ucrt64/lib/node_modules/opencode-ai/bin/opencode.exe", "acp" },
              },
            })
          end,
        },
      },
      strategies = {
        chat = { adapter = "opencode" },
        inline = { adapter = "opencode" },
      },
    },
  },

}
