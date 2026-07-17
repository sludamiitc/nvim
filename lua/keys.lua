local map = vim.keymap.set
local opts = { noremap = true, silent = true }

vim.api.nvim_create_autocmd("BufReadPost", {
  callback = function()
    local line = vim.fn.line("'\"")
    if line > 1 and line <= vim.fn.line("$") then
      vim.api.nvim_feedkeys("g'\"", "n", false)
    end
  end,
})

map("n", "<leader>conf", "<cmd>edit $MYVIMRC<CR>", { desc = "Edit config" })

map({ "n", "v", "o" }, ";", ":", { desc = "Semicolon as colon" })

map({ "n", "v", "o" }, "s", "<Nop>", { desc = "Disable s" })

map("n", "RR", "<cmd>write<CR><cmd>source $MYVIMRC<CR>", { desc = "Reload config" })

map("n", "sl", "<cmd>set splitright<CR><cmd>vsplit<CR>", { desc = "Split right" })
map("n", "sh", "<cmd>set nosplitright<CR><cmd>vsplit<CR>", { desc = "Split left" })
map("n", "sk", "<cmd>set nosplitbelow<CR><cmd>split<CR>", { desc = "Split up" })
map("n", "sj", "<cmd>set splitbelow<CR><cmd>split<CR>", { desc = "Split down" })

map("n", "<C-r><up>", "<cmd>res +5<CR>", { desc = "Increase height" })
map("n", "<C-r><down>", "<cmd>res -5<CR>", { desc = "Decrease height" })
map("n", "<C-r><left>", "<cmd>vertical resize -5<CR>", { desc = "Decrease width" })
map("n", "<C-r><right>", "<cmd>vertical resize +5<CR>", { desc = "Increase width" })

map("n", "tb", "<cmd>tabe<CR>", { desc = "New tab" })
map("n", "t[", "<cmd>-tabnext<CR>", { desc = "Previous tab" })
map("n", "t]", "<cmd>+tabnext<CR>", { desc = "Next tab" })

--map("n", "J", "10j", { desc = "Scroll down 10" })
--map("n", "K", "10k", { desc = "Scroll up 10" })

map("n", "n", "n:set hlsearch<CR>:nohlsearch<CR>", { desc = "Next search" })
map("n", "N", "N:set hlsearch<CR>:nohlsearch<CR>", { desc = "Previous search" })


vim.api.nvim_create_autocmd("FileType", {
  pattern = "cpp",
  callback = function()
    map("n", "<leader>cc", "<cmd>w<CR><cmd>!g++ -std=c++17 -Wall -Wextra \"%\" -o \"%:r\".exe && \"%:r\".exe<CR>", { buffer = true, desc = "Compile & run C++" })
  end,
})
vim.api.nvim_create_autocmd("FileType", {
  pattern = "c",
  callback = function()
    map("n", "<leader>cc", "<cmd>w<CR><cmd>!gcc -std=c11 -Wall -Wextra \"%\" -o \"%:r\".exe && \"%:r\".exe<CR>", { buffer = true, desc = "Compile & run C" })
  end,
})

vim.api.nvim_create_user_command("Format", function()
  vim.lsp.buf.format()
end, {})

vim.api.nvim_create_user_command("OR", function()
  vim.lsp.buf.code_action({ context = { only = { "source.organizeImports" } } })
end, {})

map("n", "<F5>", function() require("dap").continue() end, { desc = "DAP: Continue" })
map("n", "<F10>", function() require("dap").step_over() end, { desc = "DAP: Step over" })
map("n", "<F11>", function() require("dap").step_into() end, { desc = "DAP: Step into" })
map("n", "<F12>", function() require("dap").step_out() end, { desc = "DAP: Step out" })
map("n", "<leader>db", function() require("dap").toggle_breakpoint() end, { desc = "DAP: Toggle breakpoint" })
map("n", "<leader>dB", function()
  require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: "))
end, { desc = "DAP: Conditional breakpoint" })
