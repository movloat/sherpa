--!strict
-- Версии инструментов, которые sherpa ожидает в проекте (rokit-пины).

local Toolchain = {}

Toolchain.tools = {
	stylua = "JohnnyMorganz/stylua@2.6.0",
	darklua = "seaofvoices/darklua@0.19.0",
	["luau-lsp"] = "JohnnyMorganz/luau-lsp@1.70.1",
	rojo = "rojo-rbx/rojo@7.7.1",
} :: { [string]: string }

return table.freeze(Toolchain)
