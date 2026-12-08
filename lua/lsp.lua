local capabilities = vim.lsp.protocol.make_client_capabilities()
local has_cmp, cmp_nvim_lsp = pcall(require, "cmp_nvim_lsp")
if has_cmp then
  -- cmp 的 default_capabilities 是一张新表，直接赋值会丢掉 semanticTokens；必须合并
  capabilities = vim.tbl_deep_extend("force", capabilities, cmp_nvim_lsp.default_capabilities())
end

vim.lsp.config("*", {
  capabilities = capabilities,
})

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if not client then
      return
    end
    local bufnr = args.buf

    -- clangd 只保留语义高亮：关诊断、关补全
    local is_clangd = client.name == "clangd"
    if is_clangd then
      vim.diagnostic.enable(false, { bufnr = bufnr })
      client.server_capabilities.completionProvider = nil
	  client.server_capabilities.semanticTokensProvider = nil

      vim.schedule(function()
        local st = require("vim.lsp.semantic_tokens")
        local h = st.__STHighlighter and st.__STHighlighter.active[bufnr]
        if h then
          h.debounce = 60
          local s = h.client_state[args.data.client_id]
          if s then
            s.supports_range = false
          end
        end
      end)
    end

    local map = function(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc, silent = true })
    end

    map("n", "gd", vim.lsp.buf.definition, "Go to definition")
    map("n", "gy", vim.lsp.buf.type_definition, "Go to type definition")
    map("n", "gi", vim.lsp.buf.implementation, "Go to implementation")
    map("n", "gr", vim.lsp.buf.references, "Show references")
    map("n", "K", vim.lsp.buf.hover, "Hover documentation")
    map("n", "<F5>", vim.lsp.buf.rename, "Rename symbol")
    map("n", "<leader>f", function()
      vim.lsp.buf.format({ async = true })
    end, "Format buffer")
    map("x", "<leader>f", function()
      vim.lsp.buf.format({ async = true })
    end, "Format selection")
    map("n", "<leader>a", vim.lsp.buf.code_action, "Code action")
    map("x", "<leader>a", function()
      vim.lsp.buf.code_action(vim.fn.visualmode())
    end, "Code action (selection)")
    map("n", "<leader>ac", vim.lsp.buf.code_action, "Code action (cursor)")
    map("n", "<leader>qf", function()
      vim.lsp.buf.code_action({ context = { only = { "quickfix" } } })
    end, "Quick fix")
    map("n", "<leader>re", vim.lsp.buf.code_action, "Refactor")
    map("n", "<leader>r", vim.lsp.buf.code_action, "Refactor")
    map("x", "<leader>r", function()
      vim.lsp.buf.code_action(vim.fn.visualmode())
    end, "Refactor (selection)")
    map("n", "<leader>cl", vim.lsp.codelens.run, "Run code lens")
    map("n", "<leader>as", function()
      vim.lsp.buf.code_action({ context = { only = { "source" } } })
    end, "Source action")

    -- document_highlight 已关闭：光标停一下就给同名符号加下划线，太吵。
    -- 顺带省掉 CursorHold 那次 documentHighlight 请求，clangd 不用为此再算一遍。

    if client.server_capabilities.inlayHintProvider and not is_clangd then
      vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
    end
  end,
})

vim.diagnostic.config({
  virtual_text = true,
  signs = false,
  underline = true,
  update_in_insert = false,
})
vim.keymap.set("n", "[g", vim.diagnostic.goto_prev, { desc = "Previous diagnostic" })
vim.keymap.set("n", "]g", vim.diagnostic.goto_next, { desc = "Next diagnostic" })

vim.lsp.config("ols", {
  cmd = { "ols" },
  filetypes = { "odin" },
  root_markers = { "ols.json", ".git" },
})
-- vim.lsp.enable("ols")

vim.lsp.config("clangd", {
  cmd = { "clangd", "--background-index", "--header-insertion=never" },
  filetypes = { "c", "cpp", "objc", "objcpp" },
  root_markers = { ".clangd", ".clang-tidy", ".clang-format", "compile_commands.json", "compile_flags.txt", ".git" },
  handlers = {
    ["textDocument/publishDiagnostics"] = function() end,
  },
  -- Neovim 0.12 新增了 textDocument/semanticTokens/range：只请求可见行。
  -- 但它的回包会用"可见切片"覆盖整个 buffer 的 tokens，紧接着 on_win 里
  -- nvim_buf_clear_namespace(bufnr, ns, 0, -1) 会把整个 buffer 的高亮清掉，
  -- 再只按当前窗口那一屏重画 —— 另一个分屏里的高亮就是这么没的。
  -- 而且 supports_range 为真时还会挂 WinScrolled -> on_change()，
  -- 每滚动一次就发一次 token 请求，这是延迟的另一个来源。
  -- 把 range 能力抹掉，强制走 full/delta，高亮立刻变稳定。
  on_init = function(client)
    local stp = client.server_capabilities.semanticTokensProvider
    if stp then
      stp.range = nil
    end
  end,
})
vim.lsp.enable("clangd")

vim.lsp.config("godot", {
  cmd = function()
    return vim.lsp.rpc.connect("127.0.0.1", 6005)
  end,
  filetypes = { "gdscript" },
  root_markers = { "project.godot", ".git" },
})
vim.lsp.enable("godot")

vim.lsp.config("omnisharp", {
  cmd = { vim.fn.expand("~/Dev/omnisharp/OmniSharp.exe"), "--languageserver", "--hostPID", tostring(vim.uv.os_getpid()) },
  filetypes = { "cs", "vb" },
  root_markers = { "*.sln", "*.csproj", ".git" },
})
vim.lsp.enable("omnisharp")

vim.lsp.config("glsl_analyzer", {
  cmd = { "glsl_analyzer" },
  filetypes = { "glsl" },
  root_markers = { ".git" },
})
vim.lsp.enable("glsl_analyzer")

-- clangd 语义 token 的高亮组（gruvbox 不一定定义了 @lsp.type.*）
local lsp_links = {
  ["@lsp.type.namespace"]     = "@module",
  ["@lsp.type.type"]          = "@type",
  ["@lsp.type.class"]         = "@type",
  ["@lsp.type.struct"]        = "@type",
  ["@lsp.type.union"]         = "@type",
  ["@lsp.type.enum"]          = "@type",
  ["@lsp.type.enumMember"]    = "@constant",
  ["@lsp.type.function"]      = "@function",
  ["@lsp.type.method"]        = "@function",
  ["@lsp.type.macro"]         = "@function",
  ["@lsp.type.parameter"]     = "@variable.parameter",
  ["@lsp.type.property"]      = "@property",
  ["@lsp.type.variable"]      = "@variable",
  ["@lsp.type.typeParameter"] = "@type",
  ["@lsp.mod.deprecated"]     = "@comment",
}
for from, to in pairs(lsp_links) do
  vim.api.nvim_set_hl(0, from, { link = to, default = true })
end

-- LspReference* 彻底置空：document_highlight 已经不调用了，
-- 这里再把组清掉，防止别的插件（或将来误加回来）又把下划线带回来。
for _, group in ipairs({ "LspReferenceText", "LspReferenceRead", "LspReferenceWrite" }) do
  vim.api.nvim_set_hl(0, group, {})
end

-- 折叠交给 nvim-ufo（见 lua/plugins.lua）

-- 折叠行不要灰底（Folded 默认带背景），折叠列也已经关掉
local function clear_fold_highlights()
  vim.cmd("highlight Folded guibg=NONE ctermbg=NONE")
  vim.cmd("highlight FoldColumn guibg=NONE ctermbg=NONE")
end
clear_fold_highlights()
vim.api.nvim_create_autocmd("ColorScheme", { callback = clear_fold_highlights })
