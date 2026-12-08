-- 切换 Neovim 的工作目录。
-- snacks.picker 的 files / grep 都以 vim.fn.getcwd() 为根，
-- 所以改 cwd 就等于换了搜索范围，不用关掉再重开 nvim。
--
--- 为什么不用 'autochdir'：
--   它会在每次切 buffer 时改 cwd，导致 picker 的搜索根、
--   :e 的相对路径、按 cwd 推导的东西全都在你脚下换地板。
--   想要"跟着当前文件走"就用下面的 to_file_dir() 手动触发。
local M = {}

local NOISE = { [".git"] = true, ["CMakeFiles"] = true, [".cache"] = true, ["node_modules"] = true }

local function is_noise(rel)
  for seg in rel:gmatch("[^/]+") do
    if NOISE[seg] then
      return true
    end
  end
  return false
end

local function list_dirs(root, depth)
  local out = {}
  pcall(function()
    for name, kind in vim.fs.dir(root, { depth = depth }) do
      if kind == "directory" and not is_noise(name) then
        out[#out + 1] = name
      end
    end
  end)
  return out
end

function M.pick()
  local cwd = vim.fn.getcwd()
  local parent = vim.fs.dirname(cwd)

  local items = {}
  if parent and parent ~= cwd then
    items[#items + 1] = { text = "../   " .. parent, dir = parent }
  end
  items[#items + 1] = { text = "@    " .. cwd .. "  (current)", dir = cwd }
  for _, rel in ipairs(list_dirs(cwd, 3)) do
    items[#items + 1] = { text = rel .. "/", dir = cwd .. "/" .. rel }
  end

  -- 静态列表：opts.items 就是 default finder 的返回值（picker.lua:115）。
  -- format = "text" 直接渲染 item.text，不碰文件名截断那套逻辑。
  Snacks.picker.pick({
    source = "cwd",
    title = "cd  " .. cwd,
    items = items,
    format = "text",
    preview = "none",
    layout = { preset = "dropdown" },
    confirm = function(picker, item)
      picker:close()
      if item and type(item.dir) == "string" and vim.fn.isdirectory(item.dir) == 1 then
        vim.fn.chdir(item.dir)
        vim.notify("cwd -> " .. vim.fn.getcwd(), vim.log.levels.INFO)
      end
    end,
  })
end

-- 把 cwd 设成当前文件所在目录（不需要 picker）
function M.to_file_dir()
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then
    vim.notify("buffer has no file", vim.log.levels.WARN)
    return
  end
  vim.fn.chdir(vim.fs.dirname(file))
  vim.notify("cwd -> " .. vim.fn.getcwd(), vim.log.levels.INFO)
end

return M
