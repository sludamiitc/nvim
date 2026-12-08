# neovim-config

我的 Neovim 配置。**仓库根目录就是配置目录本体**，克隆到 `%LOCALAPPDATA%\nvim` 就能直接用。

Windows 为主（Neovide + MSYS2 工具链），Linux 只保证 Lua 配置本身能跑，字体/路径需要自己调。

## 装（Windows）

```powershell
# 1. 克隆到配置目录（目标目录必须不存在或为空）
git clone <REPO_URL> "$env:LOCALAPPDATA\nvim"
cd "$env:LOCALAPPDATA\nvim"

# 2. 体检：只报告，不改系统
powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/check.ps1

# 3. 按需安装 + 同步插件 + 冒烟测试
powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/setup.ps1
```

`setup.ps1` 是幂等的，跑第二遍只会报告 OK。它用 winget 装 git / neovim / ripgrep / fd / neovide，然后跑 `:Lazy! sync` 和 `bootstrap/smoke.lua`。
字体不在打包范围内——脚本只会报告有没有，不会替你装。

> 机器上可能只有 Windows PowerShell 5.1，没有 `pwsh`（PowerShell 7）。上面的命令用的是 `powershell.exe`，别写成 `pwsh`。

## 装（Linux，手工）

```bash
git clone <REPO_URL> ~/.config/nvim
sudo apt install neovim ripgrep fd-find git build-essential   # 或 dnf/pacman 对应包
ln -s $(which fdfind) ~/.local/bin/fd 2>/dev/null || true
nvim --headless '+Lazy! sync' '+qa!'
nvim --headless -c 'luafile bootstrap/smoke.lua' -c 'qa!'
```

## 目录结构

```
init.lua              -- 入口：leader、lazy 引导、加载顺序
lua/options.lua       -- 编辑器选项 + Neovide 调参 + 外部改动自动重载
lua/keys.lua          -- 全局键位
lua/plugins.lua       -- lazy.nvim 插件清单（gruvbox / snacks / treesitter / cmp / dap / ufo）
lua/lsp.lua           -- LSP（clangd、omnisharp、godot、glsl_analyzer）
lua/dap_setup.lua     -- nvim-dap 适配器（注意：不能叫 dap.lua，会盖住插件模块）
lua/completion.lua    -- nvim-cmp
lua/cwd.lua           -- 切换工作目录（snacks.picker 实现）
bootstrap/            -- 环境检查、安装、冒烟测试
lazy-lock.json        -- 插件版本锁，必须提交
```

## 依赖一览

| 东西 | 必需 | 用途 |
|---|---|---|
| Neovim >= 0.11 | 是 | 配置里用了 `vim.lsp.config` / `vim.lsp.enable` |
| git | 是 | lazy.nvim 拉插件 |
| ripgrep (`rg`) | 是 | 全局搜索（`<leader>fg`） |
| fd | 是 | 文件搜索、文件树的实时过滤 |
| C 编译器 | 是 | tree-sitter 编译 parser |
| FiraCode Nerd Font | Neovide 需要 | `guifont`，见 `lua/options.lua:70`；**自行安装，不随包分发** |
| clangd | 可选 | C/C++ 语义高亮 |
| OmniSharp / netcoredbg | 可选 | C# 补全与调试，路径写死在配置里，见 AGENTS.md |

## 常用键位

`leader` 是空格。

| 键 | 作用 |
|---|---|
| `<leader>fe` | 文件树（snacks explorer） |
| `<leader>ff` / `fg` / `fb` / `fh` | 文件 / 全局搜索 / buffer / help |
| `<leader>cd` | 切换工作目录 |
| `<leader>cD` | 切到当前文件所在目录 |
| `<leader>f` | LSP 格式化 |
| `gd` `K` `<leader>a` | 跳转定义 / 悬浮 / code action |
| `Tab` / `<S-Tab>` | 补全菜单上下（或 snippet 跳转） |
| `]g` `[g` | 下一个/上一个诊断 |

## 换机器

见 [AGENTS.md](./AGENTS.md)。那份文档是写给自动化助手看的：依赖表、硬编码路径、验收命令、
故障对照表都在里面，人照着做也一样能通。
