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
    -- `mode` must include "x": the plugin maps <C-n> in BOTH normal mode
    -- ("Find Under") and visual mode ("Find Subword Under", vm/maps/all.vim:50-51).
    -- lazy.nvim's keys handler defaults mode to "n" (handler/keys.lua:41), so
    -- without this the visual-mode <C-n> never exists and selecting text first
    -- then pressing <C-n> does nothing until the plugin is loaded once.
    keys = {
      { "<C-n>", mode = { "n", "x" } },
      { "<C-Down>", mode = { "n", "x" } },
      { "<C-Up>", mode = { "n", "x" } },
    },
  },
  {
    "mfussenegger/nvim-dap",
    dependencies = { "nvim-neotest/nvim-nio" },
    -- 配置放在 lua/dap_setup.lua：不能叫 lua/dap.lua，
    -- 那个文件名会盖住插件自己的 dap 模块，require("dap") 立刻变成循环加载。
    config = function()
      require("dap_setup")
    end,
  },
  {
    "rcarriga/nvim-dap-ui",
    dependencies = { "mfussenegger/nvim-dap" },
    config = true,
  },

  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    -- 必须启动即加载：下面的 FileType autocmd 要赶在任何 buffer 之前注册
    lazy = false,
    build = ":TSUpdate",
    config = function()
      -- main 分支的 setup() 只认 install_dir，master 时代的
      -- ensure_installed / auto_install / highlight / indent 全部是死参数。
      -- 装 parser 走 install()，开高亮走 vim.treesitter.start()。
      pcall(require("nvim-treesitter").install, { "c", "cpp", "c_sharp", "lua", "vim", "vimdoc" })

      vim.api.nvim_create_autocmd("FileType", {
        callback = function(args)
          -- parser 没装时会抛错，pcall 保证不影响打开文件
          pcall(vim.treesitter.start, args.buf)
        end,
      })
    end,
  },

  {
    "kevinhwang91/nvim-ufo",
    dependencies = { "kevinhwang91/promise-async" },
    event = "BufReadPost",
    config = function()
      vim.o.foldcolumn = "0"
      vim.o.foldlevel = 99
      vim.o.foldlevelstart = 99
      vim.o.foldenable = true
      vim.opt.viewoptions:append("folds")

      require("ufo").setup({
        provider_selector = function()
          -- ufo 只接受 [main, fallback] 两项，不能塞三个
          return { "lsp", "indent" }
        end,
        fold_virt_text_handler = function(virtText, lnum, endLnum, width, truncate)
          local newVirtText = {}
          local suffix = ("  ⋯ %d lines"):format(endLnum - lnum)
          local sufWidth = vim.fn.strdisplaywidth(suffix)
          local targetWidth = width - sufWidth
          local curWidth = 0
          for _, chunk in ipairs(virtText) do
            local chunkText = chunk[1]
            local chunkWidth = vim.fn.strdisplaywidth(chunkText)
            if targetWidth > curWidth + chunkWidth then
              table.insert(newVirtText, chunk)
            else
              chunkText = truncate(chunkText, targetWidth - curWidth)
              table.insert(newVirtText, { chunkText, chunk[2] })
              break
            end
            curWidth = curWidth + chunkWidth
          end
          table.insert(newVirtText, { suffix, "UfoFoldedEllipsis" })
          return newVirtText
        end,
      })

      vim.keymap.set("n", "zR", require("ufo").openAllFolds)
      vim.keymap.set("n", "zM", require("ufo").closeAllFolds)
      vim.keymap.set("n", "zK", function()
        local winid = require("ufo").peekFoldedLinesUnderCursor()
        if not winid then
          vim.lsp.buf.hover()
        end
      end)

      -- 折叠状态持久化：离开时保存 view，回来时恢复
      vim.api.nvim_create_autocmd("BufWinLeave", {
        callback = function()
          if vim.bo.buftype == "" and vim.fn.expand("%") ~= "" then
            vim.cmd("silent! mkview")
          end
        end,
      })
      vim.api.nvim_create_autocmd("BufWinEnter", {
        callback = function()
          if vim.bo.buftype ~= "" or vim.fn.expand("%") == "" then
            return
          end
          local buf = vim.api.nvim_get_current_buf()
          vim.defer_fn(function()
            if vim.api.nvim_get_current_buf() == buf then
              vim.cmd("silent! loadview")
            end
          end, 80)
        end,
      })
    end,
  },

  -- 文件树。snacks 是「一坨模块」，只有 opts 里显式给表的模块才启用，
  -- 这里只开 explorer + picker，不会顺带把 terminal/notifier 全装上。
  {
    "folke/snacks.nvim",
    priority = 1000,
    -- 必须启动即加载：explorer 的 watch（libuv fs_event）和 replace_netrw
    -- 都在 setup() 里注册 autocmd，走 VeryLazy 会赶不上 `nvim .` 那一刻。
    lazy = false,
    keys = {
      -- 全局开关：任意窗口的普通模式下都能按，再按一次关掉。
      -- snacks 的 picker 对同一 source 是 toggle 语义（picker/init.lua:77-81：
      -- 已经开着就 close 掉），所以这里不需要自己判断状态。
      -- 不和 yazi.nvim 抢键：那边是 <leader>e / <leader>E。
      { "<leader>fd", function() Snacks.explorer() end, desc = "Explorer: toggle any window" },
      { "<leader>fe", function() Snacks.explorer() end, desc = "Explorer (cwd)" },

      -- 原来 telescope 那四个入口，换成 snacks.picker 的同名 source
      { "<leader>ff", function() Snacks.picker.files() end, desc = "Find files" },
      { "<leader>fg", function() Snacks.picker.grep() end, desc = "Live grep" },
      { "<leader>fb", function() Snacks.picker.buffers() end, desc = "Buffers" },
      { "<leader>fh", function() Snacks.picker.help() end, desc = "Help tags" },
      { "<leader>cd", function() require("cwd").pick() end, desc = "Change working directory" },
    },
    opts = {
      explorer = {
        -- 默认就是 true。init.lua 已把 netrwPlugin 从 rtp 里禁掉，两处不冲突。
        replace_netrw = true,
        -- 默认 true（走系统回收站）。Windows 上若 :checkhealth snacks 报找不到
        -- 回收站实现，d 会删不掉，那时再改成 false 换成硬删。
        trash = true,
      },
      picker = {
        sources = {
          explorer = {
            -- 默认 { preset = "sidebar", preview = false }。sidebar 是左窄栏，
            -- 预览得手动按 P；这里直接常驻开，方便看文件内容。
            layout = { preset = "sidebar", preview = true },
            -- 默认 fuzzy = false，输入框是精确子串匹配；改 true 后能 "tsc" 命中
            -- typescript。代价是 match 变噪声，但也因此支持 <Tab> 多选的过滤语义。
            matcher = { fuzzy = true, keep_parents = true },

            -- 打字默认会重跑一次 fd：source/explorer.lua 的 setup() 里装了个
            -- filter.transform，只要 filter 从「空」变「非空」就 return true，
            -- 等于强制 refresh，finder 重跑 -> M.search() -> 从 cwd 递归整棵子树。
            -- 想只过滤「当前已经列出来的这一层」，就得掐掉那个 transform。
            -- 直接在下面写 filter.transform 没用：setup() 是
            --   Snacks.config.merge(opts, { filter = { transform = ... } })
            -- 第二个参数优先，会把我们写的覆盖掉。所以这里替换整个 config 函数。
            config = function(src_opts)
              local src = require("snacks.picker.source.explorer")
              local resolved = src.setup(src_opts)
              resolved.filter = vim.tbl_deep_extend("force", resolved.filter or {}, {
                -- 只有 filter.search 非空（也就是显式用 live search）时才允许重跑 finder。
                -- 普通打字写的是 filter.pattern，这里返回 false，finder 不动，
                -- 交给 matcher 在已加载的列表上过滤。
                transform = function(_, filter)
                  return filter.search ~= ""
                end,
              })

              -- 三处行为覆盖。键位必须绑「动作名」而不是函数：
              -- 键值写成函数时 snacks 传给它的第一个参数不是 picker 对象，
              -- 里面调 picker:current() 会报 attempt to call method 'current' (a nil value)。
              -- 绑字符串则走 M.resolve -> config.action(picker, name) -> opts.actions[name]，
              -- 回调签名稳定为 (picker, item, action)。
              local ExplorerActions = require("snacks.explorer.actions")
              local Tree = require("snacks.explorer.tree")
              resolved.actions = resolved.actions or {}

              -- 进入目录 = 换根 + 清空过滤 + 强制重跑 finder。
              -- 关键是这里要真的 chdir：picker:set_cwd() 只改 picker 自己的 cwd，
              -- 而 Snacks.explorer() 每次打开都用 vim.fn.getcwd(0) 当起点，
              -- 不切 nvim 的 cwd 的话，关掉再开就又回到原来的根（你看到的 ~）。
              local function same_dir(a, b)
                if not a or not b then
                  return false
                end
                return vim.fs.normalize(a) == vim.fs.normalize(b)
              end

              local function enter_dir(picker, dir)
                if not dir or dir == "" then
                  return
                end
                picker.input:set("", "")
                picker.list.win:focus()
                if same_dir(vim.fn.getcwd(), dir) then
                  picker:set_cwd(dir)
                  picker:find({ refresh = true })
                else
                  -- 只 chdir，别再自己调 find()。
                  -- explorer 自己在 list 窗口监听了 DirChanged（source/explorer.lua:84）：
                  --   on("DirChanged", function() p:set_cwd(...); p:find() end)
                  -- 我们再调一次就是两个 fd 任务并发，结果互相追加，
                  -- 列表里每条出现两次（AppData 显示两遍、搜索 nvim 出 6 条重复就是这个）。
                  vim.fn.chdir(dir)
                end
              end

              -- <BS> 上跳也跟着 chdir，跟 . 保持同一套语义
              resolved.actions.explorer_up = function(picker)
                enter_dir(picker, vim.fs.dirname(picker:cwd()))
              end

              -- . = 进入光标项：目录就进它本身，文件就进它所在的目录
              resolved.actions.explorer_enter = function(picker, item)
                item = item or picker:current()
                if not item then
                  return
                end
                enter_dir(picker, item.dir and item.file or vim.fs.dirname(item.file))
              end

              -- Z = 先清过滤再全折叠，免得过滤态下关完又被过滤结果重排
              resolved.actions.explorer_collapse_all = function(picker)
                picker.input:set("", "")
                Tree:close_all(picker:cwd())
                picker:find({ refresh = true })
              end

              -- <CR> / l：搜索态下「回到常规树 + 光标落到选中项」，不自动展开；
              -- 常规态保持插件原行为（目录展开/折叠，文件打开）。
              -- 先 close_all 是为了干掉上次浏览残留的展开状态——
              -- 插件自带的 update() 会把这些目录原样恢复，看着就像「冒出一堆无关文件夹」。
              resolved.actions.confirm = function(picker, item, action)
                if not item then
                  return
                end
                if not picker.input.filter:is_empty() then
                  picker.input:set("", "")
                  -- 必须手动把焦点挪回列表：插件原本靠 M.update() 里那句
                  --   if filter.meta.searching then ... picker.list.win:focus() end
                  -- 但我们换掉了 transform，meta.searching 永远是 nil，那句不会执行。
                  -- 焦点留在输入框的话，. / l / Z 全都不响应（那些键绑在列表窗口上）。
                  picker.list.win:focus()
                  Tree:close_all(picker:cwd())
                  ExplorerActions.update(picker, { target = item.file, refresh = true })
                  return
                end
                return ExplorerActions.actions.confirm(picker, item, action)
              end

              resolved.win = resolved.win or {}
              resolved.win.list = resolved.win.list or {}
              resolved.win.list.keys = resolved.win.list.keys or {}
              resolved.win.list.keys["."] = "explorer_enter"
              resolved.win.list.keys["Z"] = "explorer_collapse_all"

              -- 输入框里的 <Esc>：有过滤词就清掉并把焦点还给列表，
              -- 没过滤词才关窗。插件默认只在原地清词，人还困在输入框里。
              resolved.actions.explorer_exit_search = function(picker)
                if picker.input.filter:is_empty() then
                  return picker:close()
                end
                picker.input:set("", "")
                picker.list.win:focus()
              end
              resolved.win.input = resolved.win.input or {}
              resolved.win.input.keys = resolved.win.input.keys or {}
              resolved.win.input.keys["<Esc>"] = "explorer_exit_search"
              return resolved
            end,
          },
        },
      },
    },
    config = function(_, opts)
      require("snacks").setup(opts)

      -- 去掉 picker 浮窗的底色。
      -- 所有 picker 窗口的 winhl 最终都汇聚到 SnacksPicker 这一个根组
      -- （picker.lua:239 调 highlight.winhl("SnacksPicker")），掐住它就够。
      -- 它原本 link 到 NormalFloat：你的 Normal 是 bg=NONE（透出终端/Neovide 的底），
      -- NormalFloat 却带着一层实色底（gruvbox 下实测 #07080d），
      -- 于是文件树那一栏比正文多一层底色。
      local function transparent_picker()
        -- bg = "NONE" 是 API 接受的字面量（等价 Vimscript 的 guibg=NONE），实测能读回 NONE。
        -- 不用 link = "Normal"：那样哪天 Normal 有了实底色，浮窗也会跟着变实，
        -- 而这里的诉求是「永远和正文一个观感」。
        -- 注意 nvim_get_hl 默认返回的是 link 信息（link 组的 fg/bg 都是空的），
        -- 要拿真正解析后的颜色必须传 link = false，否则下面取到的 fg 全是 nil。
        local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
        vim.api.nvim_set_hl(0, "SnacksPicker", { fg = normal.fg, bg = "NONE" })

        -- 光掐主体不够：winhl() 还会把 FloatBorder / FloatTitle / FloatFooter
        -- 映射成 SnacksPicker{List,Input,Preview,Box}{Border,Title,Footer}，
        -- 这些组 link 到主题的 Border / Title，而 gruvbox 的 Border 带着
        -- NormalFloat 的底色（#07080d），于是输入框那圈圆角和预览窗的标题栏
        -- 会画出一条深色带子。这里提前把这一圈组定义成「只留描边色、无底色」，
        -- 插件后面用 default=true 去设同名组时会跳过，不会覆盖回来。
        -- 注意 fg 必须给个真值：如果只写 bg = "NONE"、fg 留空，这个组就等于「空组」，
        -- nvim 会退回 FloatBorder（= link NormalFloat，带 #07080d 底），前面白干。
        -- gruvbox 的 FloatBorder 自己 fg 就是空的，所以这里再兜一层 Normal 的前景色。
        local border_fg = vim.api.nvim_get_hl(0, { name = "FloatBorder", link = false }).fg or normal.fg
        local title_fg = vim.api.nvim_get_hl(0, { name = "FloatTitle", link = false }).fg or normal.fg
        for _, win in ipairs({ "List", "Input", "Preview", "Box" }) do
          for _, part in ipairs({ "Border", "Title", "Footer" }) do
            vim.api.nvim_set_hl(0, "SnacksPicker" .. win .. part, {
              fg = part == "Border" and border_fg or title_fg,
              bg = "NONE",
            })
          end
        end

        -- 光标行：固定一个底色，不要 reverse。
        -- 坑来自 snacks：list.lua:86 写的是
        --   highlight.winhl("SnacksPickerList", { CursorLine = "Visual" })
        -- 所以光标行那个组 link 到主题的 Visual。gruvbox 的 Visual 是
        --   { bg = #665c54, reverse = true }
        -- reverse 是逐 cell 翻转的：每个 span 自己的前景色会被翻成它自己的底色，
        -- 于是同一行里图标变绿底、git 状态点变品红底、空白变米黄底，成了彩条。
        -- 这里换成单一底色（= gruvbox 原生 CursorLine 的 bg1），文字保持各自颜色。
        vim.api.nvim_set_hl(0, "SnacksPickerListCursorLine", {
          fg = "NONE",
          bg = "#3c3836",
        })
      end
      transparent_picker()

      -- nvim_set_hl 的 default=false 能压住 snacks 自己的默认定义，
      -- 但 :colorscheme 会 highlight clear 把它清掉，所以换主题后要重设一次。
      -- snacks 的 ColorScheme 回调先注册、先执行，我们在后面盖上去。
      vim.api.nvim_create_autocmd("ColorScheme", {
        group = vim.api.nvim_create_augroup("SnacksTransparentPicker", { clear = true }),
        callback = transparent_picker,
      })
    end,
  },
}
