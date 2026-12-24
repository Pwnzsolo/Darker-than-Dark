-- Run all pure-Luau tests:  lune run tests/run
local process = require("@lune/process")
local T = require("./TestKit")

require("./specs/Rng.spec")(T)
require("./specs/Layout.spec")(T)
require("./specs/Loot.spec")(T)
require("./specs/RaidLedger.spec")(T)
require("./specs/Combat.spec")(T)
require("./specs/Abilities.spec")(T)
require("./specs/Inventory.spec")(T)
require("./specs/Extraction.spec")(T)
require("./specs/Hollowed.spec")(T)
require("./specs/Bonewright.spec")(T)
require("./specs/Lampwraith.spec")(T)
require("./specs/LagComp.spec")(T)
require("./specs/Projectile.spec")(T)

process.exit(if T.run() == 0 then 0 else 1)
