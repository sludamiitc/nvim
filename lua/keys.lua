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

--map("n", "<leader>conf", "<cmd>edit $MYVIMRC<CR>", { desc = "Edit config" })

map({ "n", "v", "o" }, ";", ":", { desc = "Semicolon as colon" })

map({ "n", "v", "o" }, "s", "<Nop>", { desc = "Disable s" })

map({ "n", "v", "o" }, "q", "<Nop>", { desc = "Disable the fucking macro. I hate it. You know I have a multicursor, Y should I use this thing." })
map({ "n", "v", "o" }, ".", "<Nop>", { desc = "Disable the fucking keys, Because I always hit it in mistakes." })

-- ' 是"跳到标记"的前缀，按下去要再等一个字符，误触率极高
map({ "n", "v", "o" }, "'", "<Nop>", { desc = "Disable ' (jump to mark)" })

-- 系统剪贴板：显式入口，不动默认寄存器（yy / 3yy / yiw 照常走 "）
map({ "n", "v" }, "<leader>y", '"+y', { desc = "Yank to system clipboard" })
map({ "n", "v" }, "<leader>p", '"+p', { desc = "Paste from system clipboard" })

map("n", "sL", "<cmd>set splitright<CR><cmd>vsplit<CR>", { desc = "Split right" })
map("n", "sH", "<cmd>set nosplitright<CR><cmd>vsplit<CR>", { desc = "Split left" })
map("n", "sK", "<cmd>set nosplitbelow<CR><cmd>split<CR>", { desc = "Split up" })
map("n", "sJ", "<cmd>set splitbelow<CR><cmd>split<CR>", { desc = "Split down" })

map("n", "sl", "<C-w>l", { desc = "Move to the split window right" })
map("n", "sh", "<C-w>h", { desc = "Move to the split window left" })
map("n", "sk", "<C-w>k", { desc = "Move to the split window up" })
map("n", "sj", "<C-w>j", { desc = "Move to the split window down" })

map('n', 'S', 'A<Enter><Esc>', { desc = '在行尾换行并保持普通模式' })

map("v", "J", ":m '>+1<CR>gv=gv")
map("v", "K", ":m '<-2<CR>gv=gv")

map("n", "tb", "<cmd>tabe<CR>", { desc = "New tab" })
map("n", "t[", "<cmd>-tabnext<CR>", { desc = "Previous tab" })
map("n", "t]", "<cmd>+tabnext<CR>", { desc = "Next tab" })

--map("n", "J", "10j", { desc = "Scroll down 10" })
--map("n", "K", "10k", { desc = "Scroll up 10" })

map("n", "n", "n:set hlsearch<CR>:nohlsearch<CR>", { desc = "Next search" })
map("n", "N", "N:set hlsearch<CR>:nohlsearch<CR>", { desc = "Previous search" })


--vim.api.nvim_create_autocmd("FileType", {
--  pattern = "cpp",
--  callback = function()
--    map("n", "<leader>cc", "<cmd>w<CR><cmd>!g++ -std=c++17 -Wall -Wextra \"%\" -o \"%:r\".exe && \"%:r\".exe<CR>", { buffer = true, desc = "Compile & run C++" })
--  end,
--})
--vim.api.nvim_create_autocmd("FileType", {
--  pattern = "c",
--  callback = function()
--    map("n", "<leader>cc", "<cmd>w<CR><cmd>!gcc -std=c11 -Wall -Wextra \"%\" -o \"%:r\".exe && \"%:r\".exe<CR>", { buffer = true, desc = "Compile & run C" })
--  end,
--})
--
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

-- 跟着当前文件走：把 cwd 设成这个文件所在的目录（不依赖 picker）
map("n", "<leader>cD", function() require("cwd").to_file_dir() end,
  { desc = "cd to current file's dir" })
