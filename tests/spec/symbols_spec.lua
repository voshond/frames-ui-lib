local Helpers = require("helpers")

local function State(region) return region.__state end

-- The bake needs rsvg-convert and ImageMagick, whose versions move the
-- art by a texel here and there, so the specs check the bake's output
-- against the manifest instead of baking again.
local function LoadSymbols()
	local chunk = assert(loadfile("FramesUI/Art/Symbols.lua"))
	local FUI = { __building = true, Atlas = {} }
	setfenv(chunk, setmetatable({ LibStub = function() return FUI end }, { __index = _G }))
	chunk()
	return FUI.Atlas.symbols
end

-- An uncompressed 32-bit TGA: width, height and a pixel reader (r, g, b, a).
local function ReadTga(bytes)
	local width = bytes:byte(13) + bytes:byte(14) * 256
	local height = bytes:byte(15) + bytes:byte(16) * 256
	return width, height, function(x, y)
		local offset = 18 + (y * width + x) * 4
		return bytes:byte(offset + 3), bytes:byte(offset + 2), bytes:byte(offset + 1), bytes:byte(offset + 4)
	end
end

-- The most opaque texel of a cell.
local function Core(symbols, pixel, cell)
	local best
	for y = 0, symbols.cell - 1 do
		for x = 0, symbols.cell - 1 do
			local r, g, b, a = pixel(cell[1] * symbols.cell + x, cell[2] * symbols.cell + y)
			if not best or a > best[4] then best = { r, g, b, a } end
		end
	end
	return best
end

describe("Baked symbols #art", function()
	it("bakes every symbol of the manifest, in its order, in every finish, from a committed source", function()
		local manifest = dofile("symbols/manifest.lua")
		local symbols = LoadSymbols()
		local names = {}
		for _, symbol in ipairs(manifest.symbols) do
			names[#names + 1] = symbol[1]
			assert.is_true(Helpers.ReadFile("symbols/svg/" .. symbol[1] .. ".svg") ~= nil, symbol[1] .. ".svg")
		end
		assert.same(names, symbols.order)
		for _, finish in ipairs(manifest.finishes) do
			local cells = assert(symbols.finishes[finish.name], finish.name)
			for _, name in ipairs(names) do assert.is_not_nil(cells[name], finish.name .. " " .. name) end
		end
	end)

	it("draws a power-of-two 32-bit top-left TGA that holds every cell", function()
		local symbols = LoadSymbols()
		local bytes = Helpers.ReadFile("FramesUI/Art/Symbols.tga")
		local width, height = ReadTga(bytes)
		assert.equals(32, bytes:byte(17))
		assert.equals(0x28, bytes:byte(18))
		assert.equals(symbols.width, width)
		assert.equals(symbols.height, height)
		assert.is_true(width == 2 ^ math.floor(math.log(width) / math.log(2) + 0.5))
		assert.is_true(height == 2 ^ math.floor(math.log(height) / math.log(2) + 0.5))
		for _, cells in pairs(symbols.finishes) do
			for name, cell in pairs(cells) do
				assert.is_true((cell[1] + 1) * symbols.cell <= width and (cell[2] + 1) * symbols.cell <= height, name)
			end
		end
	end)

	it("bakes gold in Blizzard's yellow to orange and plain in grey", function()
		local symbols = LoadSymbols()
		local _, _, pixel = ReadTga(Helpers.ReadFile("FramesUI/Art/Symbols.tga"))
		local gold = Core(symbols, pixel, symbols.finishes.gold.settings)
		assert.equals(255, gold[4])
		assert.is_true(gold[1] > gold[2] and gold[2] > gold[3], "red over green over blue")
		local plain = Core(symbols, pixel, symbols.finishes.plain.settings)
		assert.is_true(plain[1] == plain[2] and plain[2] == plain[3], "grey")
	end)
end)

describe("Symbols in components #components", function()
	local function Setup()
		local FUI = Helpers.LoadLibrary()
		return FUI, FUI:New("Host")
	end

	it("shows a baked symbol in an icon, and tints the plain finish with a theme token", function()
		local FUI, UI = Setup()
		local gold = UI:Icon(UIParent, { symbol = "settings", border = false })
		assert.equals(FUI:Media("Symbols"), State(gold.texture).texture)
		local plain = UI:Icon(UIParent, { symbol = "settings", finish = "plain", color = "text", border = false })
		local goldCell, plainCell = State(gold.texture).texCoords, State(plain.texture).texCoords
		assert.is_false(goldCell[1] == plainCell[1] and goldCell[3] == plainCell[3], "another cell")
		assert.same(UI.theme.colors.text, State(plain.texture).vertexColor)
		assert.has_error(function() UI:Icon(UIParent, { symbol = "no_such_symbol" }) end)
		assert.has_error(function() UI:Icon(UIParent, { symbol = "settings", finish = "chrome" }) end)
	end)

	it("keeps a gold symbol's colours on a button and gives a plain one the text's colour", function()
		local FUI, UI = Setup()
		local gold = UI:Button(UIParent, { text = "Settings", symbol = "settings" })
		assert.equals(FUI:Media("Symbols"), State(gold.icon).texture)
		assert.is_nil(State(gold.icon).vertexColor)
		local plain = UI:IconButton(UIParent, { symbol = "settings", finish = "plain" })
		assert.same(UI.theme.colors.text, State(plain.icon).vertexColor)
	end)
end)
