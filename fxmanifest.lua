fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'whip_fuel'
description 'Fuel for whip: a tank on every car that driving burns, petrol pumps (a nozzle on each side, paid at the pump), jerry cans, and the hose (with whip_rope).'
author 'Whippy'
version '1.0.3'
whip_updates 'WHIPFX/whip_fuel'   -- whip_core checks this repository's releases for a newer version

-- without this resource whip has no fuel at all: cars just drive
shared_script '@whip_core/lib/satellite.lua'
shared_script 'config.lua'
shared_script 'shared/settings.lua'   -- config.lua as a page in /whip → Settings → Fuel
shared_script 'shared/pumps.lua'      -- each side of each pump and its key

client_scripts {
    '@whip_core/client/world_quad.lua',   -- draws the pumps' screens in the world
    'client/tank.lua',     -- burning fuel as you drive, GTA's own gauge
    'client/pumps.lua',    -- the pump's circle, its holsters and screen, the nozzle in your hand, the spill
    'client/car.lua',      -- the nozzle at a car's filler, the jerry can at its doors
    'client/hose.lua',     -- a pump torn off its island, dragged on its hose, leaking petrol
    'client/strain.lua',   -- a car pulling on its pump: held back, the pump creaking, cracking, torn, dragged
    'client/stations.lua', -- the fuel stations' map icons
    'client/dials.lua',    -- the old pumps' rolling counters; after pumps.lua
}

server_scripts {
    'server/tank.lua',       -- the fuel stat, and the engine held off on an empty tank
    'server/pumps.lua',      -- the nozzles, the fills, the money
    'server/jerry_can.lua',  -- pouring a can into a car, filling one at a pump
    'server/hose.lua',       -- the pump's hose, with whip_rope (1.1.0 or newer) when it runs
}

-- the modern pumps' screens and the old pumps' dials
files {
    'html/pump3d/*.html',
}

-- stream/fuel_pump/: the four modern pumps (RON, Globe Oil, LTD, Xero), replacing GTA's on every forecourt
-- whip_pump_lcd: a screen prop for one pump's LCD (unused)
data_file 'DLC_ITYP_REQUEST' 'stream/fuel_pump/whip_pump_lcd.ytyp'
-- whip_pump_torn*: the same pumps, loose, for one a car tears off its island and drags on its hose
-- whip_pump_torn_glow*: their lit sign, screen and lights
data_file 'DLC_ITYP_REQUEST' 'stream/fuel_pump/whip_pump_torn.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/fuel_pump/whip_pump_torn_1a.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/fuel_pump/whip_pump_torn_1b.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/fuel_pump/whip_pump_torn_1d.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/fuel_pump/whip_pump_torn_glow.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/fuel_pump/whip_pump_torn_glow_1a.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/fuel_pump/whip_pump_torn_glow_1b.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/fuel_pump/whip_pump_torn_glow_1d.ytyp'
-- the hose piece
data_file 'DLC_ITYP_REQUEST' 'stream/hose/whip_hose_seg.ytyp'
-- stream/classic_pump/: the three old pumps (Xero, LTD, Globe Oil), replacing GTA's on every forecourt
-- whip_oldpump_dial / whip_vintage_dial: the overlays that show each old pump's last sale
data_file 'DLC_ITYP_REQUEST' 'stream/classic_pump/whip_oldpump_dial.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/classic_pump/whip_vintage_dial.ytyp'

dependencies { 'whip_core' }
whip_requires '1.7'   -- the whip_core it is built for (ctx.succeed / ctx.refuse): the setup report flags an older one
