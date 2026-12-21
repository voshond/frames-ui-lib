-- wow-ui-testing runner config (see the library's README, "Configuring wowtest").
return {
	specs = { { dir = "tests/spec/" } },
	path = { "./tests/?.lua" },
	proof = {
		setup = "tests/proof/setup.lua",
		scenarios = { "tests/proof/scenarios.lua" },
	},
	syntax = {
		include = { "FramesUI", "FramesUI_Widgets", "FramesUI_Gallery" },
		exclude = { "*/Libs/*" },
	},
}
