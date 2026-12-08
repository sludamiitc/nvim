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
vim.opt.updatetime = 50
vim.opt.list = false
vim.opt.scrolloff = 8
vim.opt.wrap = true
vim.opt.textwidth = 0
--vim.opt.indentexpr = ""
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.showmode = true
vim.opt.ignorecase = true
vim.opt.smartcase =	true
--vim.opt.showcmd = true
--vim.opt.wildmenu = true
--vim.opt.completeopt = { "longest", "noinsert", "menuone", "noselect", "preview" }
--vim.opt.visualbell = true
--vim.opt.virtualedit = "block"

vim.opt.encoding = "utf-8"
--vim.opt.backup = false
vim.opt.writebackup = false

vim.opt.hlsearch = false
vim.opt.incsearch = true
vim.opt.swapfile = false

-- vim.opt.guicursor = "n-v-c:block,i-ci-ve:block,r-cr:hor20,o:hor50"

if vim.g.neovide then
  -- 1. 光标滑动
  --    g:neovide_disable_all_animations 这个选项不存在，写了也不会生效。
  --    真正决定光标滑动时长的是下面两个，默认分别是 0.150 和 0.04 秒。
  --    文档原文："Set to 0 to disable."
  vim.g.neovide_cursor_animation_length = 0
  vim.g.neovide_cursor_short_animation_length = 0

  -- 2. 光标拖尾与插入模式动画
  vim.g.neovide_cursor_trail_size = 0
  vim.g.neovide_cursor_animate_in_insert_mode = false
  vim.g.neovide_cursor_animate_command_line = false

  -- 3. 关闭所有光标粒子特效
  -- "" 才是"关闭"；"none" 不是合法模式名，Neovide 会忽略它
  vim.g.neovide_cursor_vfx_mode = ""

  -- 4. 禁用窗口和滚动平滑动画
  vim.g.neovide_scroll_animation_length = 0
  vim.g.neovide_scroll_animation_far_lines = 0
  vim.g.neovide_window_floating_opacity = 1.0
  vim.g.neovide_window_floating_blur = false

  -- 5. 字体：对齐 Windows Terminal 的 profiles.defaults.font
  --    face = "CodeNewRoman Nerd Font", size = 17
  --    Neovide 的 guifont 格式是：
  --      主字体,回退字体1,回退字体2:选项1:选项2
  --    选项对所有字体统一生效，所以 :h17 只能写一次、放在最后。
  --    写成 "A:h17,B:h17" 会被当成选项串 "h17,B:h17" 解析 -> Invalid size。
  -- vim.o.guifont = "CodeNewRoman Nerd Font,Microsoft YaHei UI:h17"
  vim.o.guifont = "CodeNewRoman Nerd Font Mono,Microsoft YaHei UI:h17"
end

-- ============================================================
-- 实现热重载：磁盘永远赢 (disk always wins)
-- 只要文件在外部被改动（比如 agent/vibe coding 改写），立即丢弃
-- 当前缓冲区里的未保存改动，无条件重读磁盘内容，不弹任何提示。
--
-- 为什么不用 Vim 自带的 'autoread' + :checktime 来实现：
--   1. 'autoread' 只在缓冲区“没有改动”时才静默重载；缓冲区有改动时
--      它只会弹 W12 提示问你要不要重载 —— 而“我正在编辑时 agent 改了
--      文件”恰恰就是你需要它的场景。
--   2. 更坑的是：只要注册了 FileChangedShell autocmd，Vim 就既不弹提示
--      也不重载，:checktime 直接变成空操作（实测确认）。也就是说
--      “注册 autocmd 自己处理 FileChangedShell”这条路本身是走不通的。
--   3. :checktime 在非交互环境下还会静默失败。
-- 所以这里自己记录磁盘状态并比较，完全绕开 Vim 的内部状态机。
-- ============================================================

-- 注意：这里是 false，不是 true。
-- 查过 :help FileChangedShell / v:fcs_choice / 'autoread' 之后确认：
--   * 缓冲区有改动时，Vim 只会弹 W12 提示，根本不会静默重载；
--   * 而只要注册了 FileChangedShell autocmd，Vim 就既不提示也不重载
--     （:checktime 变成空操作，实测确认）。
-- 所以 Vim 自带的这套机制对“正在编辑时 agent 改了文件”这个场景完全无用，
-- 只会带来提示噪音。这里关掉它，重载 100% 由下面的轮询负责。
vim.o.autoread = false

local autoread_group = vim.api.nvim_create_augroup("NeoVimAutoread", { clear = true })

-- 取文件的时间戳和大小。
-- 必须用 uv.fs_stat 的纳秒字段：vim.fn.getftime() 只有秒级精度，
-- 而 agent 经常在同一秒内连改两次，只比秒数会漏掉。
local function stat_of(path)
  local st = vim.uv.fs_stat(path)
  if not st then
    return nil
  end
  return { mtime = st.mtime.sec * 1e9 + st.mtime.nsec, size = st.size }
end

-- 读磁盘内容并算摘要。只在轮询发现 mtime/size 都没变时才调用，
-- 所以正常空闲轮询不会反复读文件内容。
-- 关键：必须去掉末尾换行再算。文件通常以 \n 结尾（25 字节），而
-- nvim_buf_get_lines 给出的行是不含末尾换行的（24 字节）。不归一化的话
-- 两种摘要永远不相等，每次自己 :w 之后都会多一次无意义的重载。
local function hash_of(path)
  local lines = vim.fn.readfile(path, "b")
  if not lines or #lines == 0 then
    return "empty"
  end
  return vim.fn.sha256((table.concat(lines, "\n"):gsub("\n+$", "")))
end

-- 记录“我们已知的”磁盘状态。凡是 Neovim 自己读写过文件的时刻都刷新它，
-- 这样只有真正的外部改动才会被认作“变了”。
local function mark_synced(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
    return
  end
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" then
    return
  end
  local st = stat_of(name)
  if st == nil then
    return
  end
  st.hash = hash_of(name)
  vim.b[buf].autoread_state = st
end

-- 缓冲区当前内容的摘要。算法必须和 hash_of 完全一致（同样去掉末尾换行），
-- 否则“内容其实相同”会被误判成外部改动，产生多余的 :edit! 重载。
local function hash_of_buffer(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  if not lines or #lines == 0 then
    return "empty"
  end
  return vim.fn.sha256((table.concat(lines, "\n"):gsub("\n+$", "")))
end

-- 保存/恢复“光标位置”这件事有两个坑：
--   1. winsaveview()/winrestview() 作用在“当前窗口”上。现在定时器会轮询所有
--      缓冲区，重载后台缓冲区时如果不加区分，就会把当前窗口的视图错误地
--      存下来又恢复回去。所以必须按“显示这个缓冲区的窗口”精确配对。
--   2. winsaveview().lnum 是“文件里的行号”，而 :edit! 会把光标重置到第 1 行
--      （lnum=1）。要保留的是“屏幕上第几行”（即 line(".") 的语义），
--      所以恢复时统一用 topline + 相对行偏移，这样重载后光标停在原来的
--      视觉位置，而不是被拉回文件开头。
local function capture_views(buf)
  local views = {}
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    if vim.api.nvim_win_is_valid(win) then
      -- winsaveview() 只作用于当前窗口，所以借 nvim_win_call 临时切过去再存；
      -- nvim_win_call 结束后会自动回到原来的窗口，不会打扰你正在看的地方。
      local v = vim.api.nvim_win_call(win, vim.fn.winsaveview)
      views[#views + 1] = { win = win, topline = v.topline, rel = v.lnum - v.topline }
    end
  end
  return views
end

local function restore_views(views)
  for _, item in ipairs(views) do
    if vim.api.nvim_win_is_valid(item.win) then
      vim.api.nvim_win_call(item.win, function()
        local total = vim.api.nvim_buf_line_count(0)
        -- 行数可能因为重载变少，先夹到合法范围，避免报错
        local lnum = math.max(1, math.min(item.topline + item.rel, total))
        local topline = math.max(1, math.min(item.topline, total))
        pcall(vim.fn.winrestview, { lnum = lnum, topline = topline })
      end)
    end
  end
end

-- 强制重读磁盘内容。
-- 必须用 vim.cmd.edit(name) 这种 API 形式传文件名：Neovim 0.12 在 Windows 上
-- :edit "<带引号的绝对路径>" 会报 E32: No file name（不加引号的绝对路径反而正常）。
local function reload_from_disk(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" or vim.fn.filereadable(name) == 0 then
    return
  end
  -- 内容本来就一样（例如自己刚写完文件）：不重载，避免任何自触发的循环
  if hash_of_buffer(buf) == hash_of(name) then
    mark_synced(buf)
    return
  end

  local views = capture_views(buf)
  vim.api.nvim_buf_call(buf, function()
    -- 临时关掉 'autoread'：这样 Vim 在切缓冲区/获焦时不会去检查时间戳，
    -- 也就不会弹出任何 W12 提示来打断你（重载完全由我们自己负责）。
    local saved_autoread = vim.o.autoread
    vim.o.autoread = false
    -- 带 ! 是必须的：不带 ! 会被 E37（“有未保存改动”）拦下，
    -- 而这里的目标恰恰就是丢掉这些未保存改动。
    pcall(vim.cmd.edit, { args = { name }, bang = true })
    vim.o.autoread = saved_autoread
  end)
  restore_views(views)
  mark_synced(buf)
end

-- 判断某个缓冲区对应的文件是否在外部被改过（只判断，不重载）。
local function disk_changed(buf)
  if type(buf) ~= "number" or not vim.api.nvim_buf_is_valid(buf) then
    return false
  end
  -- 只处理普通文件缓冲区，terminal / quickfix / prompt 之类直接跳过
  if vim.bo[buf].buftype ~= "" then
    return false
  end
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" or vim.fn.filereadable(name) == 0 then
    return false
  end

  local state = stat_of(name)
  if state == nil then
    return false
  end
  local known = vim.b[buf].autoread_state
  if known == nil then
    -- 第一次看到这个缓冲区，先记基线，这一次不算“变了”
    mark_synced(buf)
    return false
  end

  -- 时间戳变新或大小变化：直接判定为外部改动
  if state.mtime > known.mtime or state.size ~= known.size then
    return true
  end

  -- mtime 和 size 都没变：可能是 Windows 上极快的连续写入让 mtime 滞后了
  -- （实测连续三次写入会返回同一个纳秒值）。这种情况才去比内容摘要。
  return hash_of(name) ~= known.hash
end

local function check_disk(args)
  local buf = (args and args.buf) or vim.api.nvim_get_current_buf()
  if disk_changed(buf) then
    reload_from_disk(buf)
  end
end

local function poll_all()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.b[buf].autoread_state ~= nil and disk_changed(buf) then
      reload_from_disk(buf)
    end
  end
end

vim.api.nvim_create_autocmd({ "FocusGained", "CursorHold", "CursorHoldI" }, {
  group = autoread_group,
  pattern = "*",
  callback = poll_all,
})

vim.api.nvim_create_autocmd("BufEnter", {
  group = autoread_group,
  pattern = "*",
  callback = check_disk,
})

-- 离开缓冲区时也立刻检查它一次：这样“有改动 + 外部已改”的缓冲区
-- 在切换动作开始前就被清理，从根上避免 W12。
vim.api.nvim_create_autocmd("BufLeave", {
  group = autoread_group,
  pattern = "*",
  callback = function(args)
    -- 包一层 pcall：在离开缓冲区的过程中抛错会打断你的操作
    pcall(check_disk, args)
  end,
})

-- 一个手动入口，便于排查问题和自动化测试：
--   :AutoreadCheck   立刻把所有已加载缓冲区与磁盘对一遍
vim.api.nvim_create_user_command("AutoreadCheck", function()
  poll_all()
end, { desc = "Check all loaded buffers against disk and reload changed ones" })

-- 低频定时轮询。
-- 为什么还需要它：CursorHold 只在你“停下手”时才触发。如果你正在另一个
-- 缓冲区里连续打字，空闲事件不会来，这时切回一个“有改动且外部已改”的
-- 后台缓冲区就可能撞上 Vim 自己的 W12 提示。200ms 一次的全量检查把这个
-- 窗口压到几乎不存在；检查本身只是几个 stat 调用，开销可以忽略。
local shutting_down = false
local timer = assert(vim.uv.new_timer())
timer:start(200, 200, vim.schedule_wrap(function()
  if shutting_down then
    return
  end
  pcall(poll_all)
end))

-- Neovim 退出时收掉定时器
vim.api.nvim_create_autocmd("VimLeavePre", {
  group = autoread_group,
  callback = function()
    shutting_down = true
    timer:stop()
    if not timer:is_closing() then
      timer:close()
    end
  end,
})

vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost" }, {
  group = autoread_group,
  pattern = "*",
  callback = function(args)
    mark_synced(args.buf)
  end,
})
