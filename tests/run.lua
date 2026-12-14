--[[
Runs the specs with the wow-ui-testing runner (wowtest), configured by
tests/wut.config.lua. Run from the repository root:

  luajit tests/run.lua                  all specs
  luajit tests/run.lua border           spec paths containing "border"
  luajit tests/run.lua -t "tee"         only tests whose full name contains the text
  luajit tests/run.lua -j               spec files in parallel
]]
local wutDir = dofile("tests/wut.lua")
arg[0] = wutDir .. "/wowtest/cli.lua"
dofile(arg[0])
