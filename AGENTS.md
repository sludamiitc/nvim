# AGENTS.md — 环境准备说明（写给自动化助手）

> 这份文件是人也能读的，但**优先服务自动化助手**：目标是把这份 Neovim 配置在目标机器上跑到可用。
> 每一步都给可执行命令和**可判定的输出**，不要靠推测。

## 1. 目标与验收

目标：在目标机器上 `nvim` 能正常启动，文件树 / 搜索 / LSP / 补全可用。

验收以命令为准，两条都过才算完成：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/check.ps1   # 期望 exit 0，全部 OK/SKIP
nvim --headless -c "luafile bootstrap/smoke.lua" -c "qa!"               # 期望最后一行是「全部通过」
```

冒烟测试的 `FAIL` 行会直接说明缺什么，照第 4、5 节的表处理。

## 2. 先体检，再动手

**不要**直接跑安装脚本。先体检，看清缺什么，再决定装哪个——目标机器上可能已经装了一半。

```powershell
# 只读体检（不会改系统）
powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/setup.ps1 -Check

# 确认无误后再装（幂等，重复跑安全）
powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/setup.ps1
```

注意：目标机器很可能**只有 Windows PowerShell 5.1，没有 `pwsh`**（PowerShell 7）。
所有命令都用 `powershell.exe`。如果执行策略拦住了，加上 `-ExecutionPolicy Bypass`。

## 3. 依赖表

| 依赖 | 必需 | 用途 | Windows 安装 | 验证命令 | 缺失时的症状 |
|---|---|---|---|---|---|
| Neovim ≥ 0.11 | 是 | 配置用了 `vim.lsp.config` / `vim.lsp.enable` | `winget install Neovim.Neovim -e` | `nvim --version` | 启动报 `attempt to call field 'config'` |
| git | 是 | lazy.nvim 拉插件 | `winget install Git.Git -e` | `git --version` | 首次启动卡在 clone |
| ripgrep `rg` | 是 | `<leader>fg` 全局搜索 | MSYS2：`pacman -S mingw-w64-ucrt-x86_64-ripgrep` | `rg --version` | grep picker 空结果；snacks 报 `No supported finder found` |
| fd | 是 | 文件搜索 + 文件树实时过滤 | MSYS2：`pacman -S mingw-w64-ucrt-x86_64-fd` | `fd --version` | 文件树能看不能搜；`:checkhealth snacks` 报 `'fd' … is required for searching` |
| C 编译器 (`cc`/`gcc`/`clang`) | 是 | tree-sitter 编 parser | MSYS2：`pacman -S mingw-w64-ucrt-x86_64-gcc` | `cc --version` | `:TSInstall` 失败，`parser c` 这项冒烟测试 FAIL |
| FiraCode Nerd Font | 可选（仅 Neovide） | `guifont`（`lua/options.lua:70`） | **自行安装，不在打包范围**；脚本只检测不安装 | 系统字体设置里能看到 FiraCode | 图标变方框，功能不受影响 |
| Neovide | 可选 | GUI | `winget install Neovide.Neovide -e`；没有 winget 就下 [release](https://github.com/neovide/neovide/releases) 解压 | `neovide --version` | 只能用终端 nvim |
| clangd | 可选 | C/C++ 语义高亮 | MSYS2：`pacman -S mingw-w64-ucrt-x86_64-clang-tools-extra` | `clangd --version` | C/C++ 无高亮和跳转，不影响其他 |

Linux 对应：`apt install neovim ripgrep fd-find git build-essential`（Debian 系）／
`dnf install neovim ripgrep fd git gcc`／`pacman -S neovim ripgrep fd git gcc`。
Debian 的 fd 叫 `fdfind`，需要 `ln -s $(which fdfind) ~/.local/bin/fd`。

关于 `winget` 本身：**它不一定能用**。Windows 11 自带 App Installer，但 `winget.exe` 是
`%LOCALAPPDATA%\Microsoft\WindowsApps` 下的执行别名，agent 的 shell 常常没有这一段 PATH，
于是 `winget` 报「无法识别」但装是装着的。先按这个顺序找：

```powershell
(Get-Command winget -ErrorAction SilentlyContinue).Source
Test-Path "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"   # 通常在这
(Get-AppxPackage -Name Microsoft.DesktopAppInstaller).Version       # 有版本就说明装了
```

真没有（老系统 / LTSC）就去 https://aka.ms/getwinget 装 App Installer，或者直接下安装包，
不要为了装个编辑器去折腾包管理器。

### MSYS2：工具链的安装与 PATH 配置

作者的每台机器都用 **MSYS2 UCRT64**：`gcc` / `clangd` / `rg` / `fd` / `cmake` 全部来自同一个
pacman 源。不要和 winget 版混装——两套 `rg`、两套 `gcc` 同时在 PATH 里，
`where rg` 出两条、构建脚本用错版本，是很难查的一类问题。

**1) 装 MSYS2**（默认装到 `C:\msys64`）

```powershell
winget install --id MSYS2.MSYS2 -e --accept-package-agreements --accept-source-agreements
# 没有 winget：https://www.msys2.org/ 下 msys2-x86_64-*.exe，装到 C:\msys64
```

**2) 首次更新**（新装的 pacman 数据库是空的，不先更新会报 `target not found`）

```powershell
C:\msys64\usr\bin\pacman.exe -Syu --noconfirm
```

如果它提示要关窗口，照做，然后重开终端再跑一次。

**3) 装工具链**（一条命令，`--needed` 可以重复执行）

```powershell
C:\msys64\usr\bin\pacman.exe -S --needed --noconfirm `
  mingw-w64-ucrt-x86_64-gcc `
  mingw-w64-ucrt-x86_64-clang-tools-extra `
  mingw-w64-ucrt-x86_64-ripgrep `
  mingw-w64-ucrt-x86_64-fd `
  mingw-w64-ucrt-x86_64-cmake `
  mingw-w64-ucrt-x86_64-ninja `
  mingw-w64-ucrt-x86_64-pkgconf
```

| 包 | 给谁用 |
|---|---|
| `-gcc` | tree-sitter 编 parser 用的 `cc` / `gcc` |
| `-clang-tools-extra` | `clangd`，C/C++ 语义高亮 |
| `-ripgrep` | `<leader>fg` 全局搜索 |
| `-fd` | 文件树实时过滤 |
| `-cmake` / `-ninja` / `-pkgconf` | 顺带装，编 C++ 项目常用 |

**4) 配 PATH —— 只加 `ucrt64\bin`，绝不要加 `usr\bin`**

```powershell
$ucrt = 'C:\msys64\ucrt64\bin'
$p = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($p -notlike "*$ucrt*") {
  [Environment]::SetEnvironmentVariable('Path', ($p.TrimEnd(';') + ';' + $ucrt), 'User')
}
```

这条规则不是洁癖。`C:\msys64\usr\bin` 里有 `find.exe`、`sort.exe`、`bash.exe`、`link.exe`：

- 放进去之后 `find` / `sort` 会变成 MSYS 版，Windows 自带的那两个被盖掉，各种脚本行为全变；
- 更要命的是 `link.exe`：MSVC 的链接器叫 `link.exe`，被 coreutils 的 `link` 顶掉之后，
  CMake 生成的工程会以极其莫名其妙的方式链接失败。

`ucrt64\bin` 里只有工具链本体，没有这些冲突项。

**5) 生效与验证**

`SetEnvironmentVariable` 只对**新开的进程**生效，所以必须重开终端（和 Neovide）。

```powershell
where.exe rg       # 期望只有一条：C:\msys64\ucrt64\bin\rg.exe
gcc --version
fd --version
clangd --version
cmake --version
```

`where.exe` 要是出两条（一条 winget 装的），PATH 里靠前的那条赢；作者的机器上只保留 MSYS2 这份。

**6) Neovide**

```powershell
winget install --id Neovide.Neovide -e --accept-package-agreements --accept-source-agreements
# 没有 winget：https://github.com/neovide/neovide/releases 下 neovide.exe 解压即可，免安装
```

- Neovide 只是 GUI 外壳，**自己不带编辑器**：它去 PATH 里找 `nvim` 然后 spawn 出来。
  所以 neovim 必须先装好、且在 PATH 里。装完 `where.exe nvim` 能查到才算数。
- 配置就是同一份 `%LOCALAPPDATA%\nvim`，不用给 Neovide 单独配路径。
- `lua/options.lua` 里 `if vim.g.neovide then ... end` 那一段（字体、动画、光标尾迹）
  只在 Neovide 下生效，终端里跑 nvim 不会走它。
- 启动：`neovide`，或 `neovide <file>`。
- Nerd Font 不随包分发，缺了只是图标变方框，见上一节表格最后一行。

## 4. 硬编码路径：新机器上必须处理

这几处写死了作者本机的绝对路径。目标机器没有对应软件时，**不会崩**，但相应功能不可用；
如果要做 C# 开发，按下表改。

| 位置 | 内容 | 影响 |
|---|---|---|
| `lua/lsp.lua:132` | `~/Dev/omnisharp/OmniSharp.exe` | C# 补全 |
| `lua/dap_setup.lua:5` | `~/Dev/netcoredbg/netcoredbg/netcoredbg.exe` | C# 调试 |
| `lua/lsp.lua:124` | `vim.lsp.rpc.connect("127.0.0.1", 6005)` | Godot 的 gdscript LSP，需要 Godot 编辑器开着 |
| `lua/options.lua:70` | `FiraCode Nerd Font Mono,Microsoft YaHei UI` | Neovide 字体，非 Windows 要换 |

### 推荐改法：加一个不入库的 `lua/local.lua`

`.gitignore` 已经忽略 `lua/local.lua`，所以每台机器可以有自己的覆盖值，不污染仓库。

新建 `lua/local.lua`：

```lua
return {
  omnisharp = "C:/Tools/omnisharp/OmniSharp.exe",
  netcoredbg = "C:/Tools/netcoredbg/netcoredbg.exe",
}
```

然后改 `lua/lsp.lua`（在第 131 行 `vim.lsp.config("omnisharp", {...})` 之前插入）：

```lua
local local_cfg = (function()
  local ok, cfg = pcall(require, "local")
  return ok and cfg or {}
end)()
```

把第 132 行的路径换成 `local_cfg.omnisharp or vim.fn.expand("~/Dev/omnisharp/OmniSharp.exe")`；
`lua/dap_setup.lua:5` 同理，用 `local_cfg.netcoredbg or <原路径>`。

## 5. 冒烟测试的期望输出

`bootstrap/smoke.lua` 检查 21 项，正常时是这样（路径会不同）：

```
OK    nvim                   0.12.2
OK    git                    C:\Program Files\Git\cmd\git.EXE
OK    rg                     C:\msys64\ucrt64\bin\rg.EXE
OK    fd                     C:\msys64\ucrt64\bin\fd.EXE
OK    require lazy           lazy.nvim
OK    require snacks         snacks.nvim
OK    require nvim-treesitter nvim-treesitter
OK    require cmp            nvim-cmp
OK    require dap            nvim-dap
OK    require ufo            nvim-ufo
OK    snacks API             picker + explorer
OK    <leader>ff             files
OK    <leader>fg             grep
OK    <leader>fb             buffers
OK    <leader>fh             help
OK    <leader>fe             explorer
OK    <leader>cd             cwd
OK    parser c
OK    parser cpp
OK    parser lua
OK    SnacksPicker bg        NONE
全部通过
```

退出码：全过是 0，任何一项 FAIL 是 1。

## 6. 故障对照表

| 症状 | 原因 | 处理 |
|---|---|---|
| `E5113: Error while calling lua chunk` + `vim.lsp.config` | Neovim < 0.11 | 升级 Neovim |
| 首次启动卡在 `Cloning into ...lazy.nvim` | 没有 git 或网络不通 | 装 git；或给 git 配代理 |
| `No supported finder found` / grep 无结果 | 缺 `rg` 或 `fd` | 装 ripgrep、fd |
| 文件树打开是空的 | 当前目录没有文件，或 `I` 键把 gitignore 的项藏了 | 按 `I` 切换 ignored |
| `:TSInstall` 报 `cc` 找不到 | 没有 C 编译器 | 装 LLVM 或 MSYS2 gcc，并确认 `cc` 在 PATH |
| 图标是方框 | 没装 Nerd Font | 字体不随包分发，让用户自行装 FiraCode NF 并重启终端；**不要**因此判定环境失败 |
| `require("dap")` 报循环加载 | 有人把配置命名成了 `lua/dap.lua` | 必须叫 `lua/dap_setup.lua`，否则盖住插件模块 |
| 冒烟测试 `SnacksPicker bg` FAIL | 主题把 picker 背景设回去了 | 见 `lua/plugins.lua` 里 `transparent_picker()`，确认它在 `ColorScheme` 之后执行 |

## 7. 动手时不要做的事

- 不要删除或手改 `lazy-lock.json`：那是版本锁，换机器复现的关键。
- 不要 `git add -A`：`.gitignore` 已经排除 `*.bak`、`nvim.log`、根目录的 `check-*.lua` 探针脚本。
- 不要为了“跑通”而注释掉 `lua/plugins.lua` 里的插件：先看冒烟测试说缺什么。
- 不要用 `pwsh` 作为命令名（很多机器没装 PowerShell 7）。

## 8. 改完配置后的自检

```powershell
# 语法 / 加载错误（有就打印，没有就静默）
nvim --headless "+lua print('ok')" "+qa!"

# 全量冒烟
nvim --headless -c "luafile bootstrap/smoke.lua" -c "qa!"
```
