if vim.fn.has("win32") == 1 and vim.fn.match(vim.o.shell, [[\(zsh\|bash\|sh\)]]) ~= -1 then
  vim.opt.shellcmdflag = "-c"
  vim.opt.shellxquote = ""
end

--vim.opt.number = true
--vim.opt.relativenumber = true
vim.opt.tabstop = 4
vim.opt.shiftwidth = 4
vim.opt.softtabstop = 4
vim.opt.autoindent = true
vim.opt.hidden = true
vim.opt.updatetime = 300
vim.opt.shortmess:append("c")
vim.opt.list = false
vim.opt.scrolloff = 10
vim.opt.ttimeoutlen = 0
vim.opt.timeout = false
vim.opt.viewoptions = "cursor,folds,slash,unix"
vim.opt.wrap = true
vim.opt.textwidth = 0
vim.opt.indentexpr = ""
vim.opt.foldmethod = "indent"
vim.opt.foldlevel = 99
vim.opt.foldenable = true
vim.opt.formatoptions:remove("tc")
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.showmode = false
vim.opt.showcmd = true
vim.opt.wildmenu = true
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.inccommand = "split"
vim.opt.completeopt = { "longest", "noinsert", "menuone", "noselect", "preview" }
vim.opt.lazyredraw = true
vim.opt.visualbell = true
vim.opt.updatetime = 300
vim.opt.virtualedit = "block"

vim.opt.encoding = "utf-8"
vim.opt.backup = false
vim.opt.writebackup = false

vim.opt.guicursor = "n-v-c:block,i-ci-ve:block,r-cr:hor20,o:hor50"

if vim.g.neovide then
  -- 1. 禁用全局核心动画
  vim.g.neovide_disable_all_animations = true

  -- 2. 彻底关闭光标动画与拖尾
  vim.g.neovide_cursor_trail_size = 0
  vim.g.neovide_cursor_animate_in_insert_mode = false
  vim.g.neovide_cursor_animate_command_line = false

  -- 3. 关闭所有光标粒子特效
  vim.g.neovide_cursor_vfx_mode = "none"

  -- 4. 禁用窗口和滚动平滑动画
  vim.g.neovide_scroll_animation_length = 0
  vim.g.neovide_window_floating_opacity = 1.0
  vim.g.neovide_window_floating_blur = false
end
