-- 冒烟测试：不改配置、不打开界面，只回答一个问题——这份配置在这台机器上能不能用。
-- 跑法： nvim --headless -c "luafile bootstrap/smoke.lua" -c "qa!"
-- 退出码 0 = 全通过，1 = 有失败项（agent 直接看这一行就够了）。

local fails = 0
local function say(state, name, detail)
  io.write(string.format("%-5s %-22s %s\n", state, name, detail or ""))
end
local function ok(name, detail)
  say("OK", name, detail)
end
local function bad(name, detail)
  say("FAIL", name, detail or "")
  fails = fails + 1
end

-- 1. nvim 版本
local v = vim.version()
if v.major > 0 or v.minor >= 11 then
  ok("nvim", string.format("%d.%d.%d", v.major, v.minor, v.patch))
else
  bad("nvim", "需要 >= 0.11（vim.lsp.config / vim.lsp.enable）")
end

-- 2. 外部命令
for _, b in ipairs({ "git", "rg", "fd" }) do
  if vim.fn.executable(b) == 1 then ok(b, vim.fn.exepath(b)) else bad(b, "不在 PATH 里") end
end

-- 3. 插件能否 require
local mods = {
  { "lazy", "lazy.nvim" },
  { "snacks", "snacks.nvim" },
  { "nvim-treesitter", "nvim-treesitter" },
  { "cmp", "nvim-cmp" },
  { "dap", "nvim-dap" },
  { "ufo", "nvim-ufo" },
}
for _, m in ipairs(mods) do
  local name, label = m[1], m[2]
  local good, err = pcall(require, name)
  if good then ok("require " .. name, label) else bad("require " .. name, tostring(err):gsub("\n", " ")) end
end

-- 4. snacks 的入口函数存在（不真的打开界面）
local okSnacks = pcall(function()
  assert(type(Snacks.picker.files) == "function", "picker.files")
  assert(type(Snacks.picker.grep) == "function", "picker.grep")
  assert(Snacks.explorer ~= nil and (getmetatable(Snacks.explorer) or {}).__call ~= nil, "explorer")
end)
-- 注意 Snacks.explorer 是「模块命名空间」而不是函数，它是靠 __call 元方法转发的，
-- 所以这里不能拿 type(...) == "function" 判断。
if okSnacks then
  ok("snacks API", "picker + explorer")
else
  bad("snacks API", "函数缺失，检查 lua/plugins.lua")
end

-- 5. 键位是否挂上（leader 是空格）
local maps = { ff = "files", fg = "grep", fb = "buffers", fh = "help", fe = "explorer", cd = "cwd" }
for k, label in pairs(maps) do
  local got = vim.fn.maparg(" " .. k, "n")
  if got ~= "" then ok("<leader>" .. k, label) else bad("<leader>" .. k, "没映射") end
end

-- 6. treesitter 至少能用 C/C++/Lua 的 parser
for _, lang in ipairs({ "c", "cpp", "lua" }) do
  local good = pcall(vim.treesitter.language.inspect, lang)
  if good then ok("parser " .. lang) else bad("parser " .. lang, ":TSInstall " .. lang) end
end

-- 7. 我们改过的那个组是否还是透明（防止哪天被主题覆盖回去）
local hl = vim.api.nvim_get_hl(0, { name = "SnacksPicker", link = false })
if hl.bg == nil then
  ok("SnacksPicker bg", "NONE")
else
  bad("SnacksPicker bg", string.format("被设成了 #%06x", hl.bg))
end

if fails > 0 then
  io.write(string.format("%d 项失败\n", fails))
  vim.cmd("cq 1")
end
io.write("全部通过\n")
