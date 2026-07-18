local capabilities = vim.lsp.protocol.make_client_capabilities()
local has_cmp, cmp_nvim_lsp = pcall(require, "cmp_nvim_lsp")
if has_cmp then
  capabilities = cmp_nvim_lsp.default_capabilities()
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

    local map = function(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc, silent = true })
    end

    map("n", "gd", vim.lsp.buf.definition, "Go to definition")
    map("n", "gy", vim.lsp.buf.type_definition, "Go to type definition")
    map("n", "gi", vim.lsp.buf.implementation, "Go to implementation")
    map("n", "gr", vim.lsp.buf.references, "Show references")
    map("n", "K", vim.lsp.buf.hover, "Hover documentation")
    map("n", "<F2>", vim.lsp.buf.rename, "Rename symbol")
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

    vim.api.nvim_create_autocmd("CursorHold", {
      buffer = bufnr,
      callback = function()
        pcall(vim.lsp.buf.document_highlight)
      end,
    })
    vim.api.nvim_create_autocmd("CursorMoved", {
      buffer = bufnr,
      callback = vim.lsp.buf.clear_references,
    })

    if client.server_capabilities.inlayHintProvider then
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
vim.lsp.enable("ols")

vim.lsp.config("clangd", {
  cmd = { "clangd", "--background-index" },
  filetypes = { "c", "cpp", "objc", "objcpp" },
  root_markers = { ".clangd", ".clang-tidy", ".clang-format", "compile_commands.json", "compile_flags.txt", ".git" },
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
