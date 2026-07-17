local dap = require("dap")

dap.adapters.coreclr = {
  type = "executable",
  command = vim.fn.expand("~/Dev/netcoredbg/netcoredbg/netcoredbg.exe"),
  args = { "--interpreter=vscode" },
}

dap.configurations.cs = {
  {
    type = "coreclr",
    name = "Launch (console)",
    request = "launch",
    program = function()
      return vim.fn.input("Path to .dll: ", vim.fn.getcwd() .. "/bin/Debug/net8.0/", "file")
    end,
  },
  {
    type = "coreclr",
    name = "Attach to Godot",
    request = "attach",
    processId = require("dap.utils").pick_process,
  },
}
