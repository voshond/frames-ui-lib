-- The release ZIP (scripts/package.sh), built from the checked-out commit.
describe("FramesUI release ZIP #package", function()
	local dir

	local function Run(command)
		local pipe = io.popen(command .. " 2>&1; echo \" $?\"")
		local output = pipe:read("*a")
		pipe:close()
		return tonumber(output:match("(%d+)%s*$")), output
	end

	before_each(function() dir = io.popen("mktemp -d"):read("*l") end)
	after_each(function() os.execute("rm -rf '" .. dir .. "'") end)

	it("holds the two addons with their licences, and nothing else", function()
		local status, output = Run("bash scripts/package.sh HEAD v1.0.0 '" .. dir .. "'")
		assert.equals(0, status, output)
		local entries, tops = {}, {}
		for entry in io.popen("unzip -Z1 '" .. dir .. "/FramesUI-v1.0.0.zip'"):lines() do
			entries[entry], tops[entry:match("^[^/]+")] = true, true
		end
		assert.same({ FramesUI = true, FramesUI_Widgets = true }, tops)
		for _, file in ipairs({ "FramesUI/FramesUI.toc", "FramesUI/Core/Init.lua", "FramesUI/THIRD_PARTY_NOTICES.md",
			"FramesUI/Art/Lucide-LICENSE.txt", "FramesUI/Fonts/RobotoCondensed-OFL.txt", "FramesUI/Libs/Polymorph/LICENSE",
			"FramesUI_Widgets/FramesUI_Widgets.toc", "FramesUI_Widgets/End.lua" }) do
			assert.is_true(entries[file], file)
		end
		assert.equals(0, (Run("cd '" .. dir .. "' && sha256sum --check FramesUI-v1.0.0.zip.sha256")))
	end)

	it("overwrites no ZIP and refuses an unknown commit", function()
		local build = "bash scripts/package.sh HEAD v1.0.0 '" .. dir .. "'"
		assert.equals(0, (Run(build)))
		assert.is_true(Run(build) ~= 0)
		assert.is_true(Run("bash scripts/package.sh 0000000000000000000000000000000000000000 v1.0.1 '" .. dir .. "'") ~= 0)
	end)
end)
