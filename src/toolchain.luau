--!strict
-- Tool versions that sherpa expects in the project (rokit pins).

local Toolchain = {}

Toolchain.tools = {
	stylua = "JohnnyMorganz/stylua@2.6.0",
	darklua = "seaofvoices/darklua@0.19.0",
	["luau-lsp"] = "JohnnyMorganz/luau-lsp@1.70.1",
	rojo = "rojo-rbx/rojo@7.7.1",
} :: { [string]: string }

return table.freeze(Toolchain)
