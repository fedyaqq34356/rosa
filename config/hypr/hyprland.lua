local v = require("cfg.vars")

require("cfg.env")
require("cfg.look")
require("cfg.animations")
require("cfg.binds")
require("cfg.rules")
require("cfg.motion")
require("cfg.startup")

if not v.serezha then
    pcall(require, "cfg.physics")
    pcall(require, "cfg.cut")
    pcall(require, "cfg.runes")
end

if v.serezha then
    require("cfg.serezha")
end

pcall(dofile, os.getenv("HOME") .. "/.config/hypr-local.lua")
