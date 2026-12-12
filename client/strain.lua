--[[
    whip_fuel — A CAR PULLING ON ITS PUMP (with the hose: server/hose.lua)

    A pump does not give way the moment its hose goes taut (Config.Hose.Strain). On the game that drives the car:

      HELD BACK   Past Start the hose holds the car back, harder the further it is pulled (HoldDecel at Full), and at
                  Full it lets it go no further: what speed the car has away from the pump is taken off it, as GTA's own
                  grip is by client/hose.lua. The car strains, its wheels spin.
      IN STAGES   Meanwhile the pump gives: Seconds at Full tears it (half the pull, twice as long). At Stages[1] it
                  creaks (dust off its base), at Stages[2] it cracks (sparks, concrete), at 1 it comes away. Each stage
                  goes to the server (whip_fuel:strain), which tells every game near it (the same event back).
      A YANK      Taut at more than YankSpeed away from the pump: it comes away at once. A car at speed is not stopped
                  by a petrol pump.
      DRAGGED     Torn off, the pump lies on the ground and weighs TornMass: while its hose is taut the car feels
                  DragShare of what dragging it takes (TornGrip), slower the lighter the car. SnapMetres from its island
                  the hose snaps off the car (server/pumps.lua) and it is free.

    whip_rope's own watch (Config.Hose.BreakStretch) stays the backstop: a pull this game never held still tears it.
]]

local FX_REACH = 120.0       -- metres: a game further than this plays no stage
local SHAKE_EVERY_MS = 450   -- the driver's camera shaken this often while the hose holds

local function S() return Config.Hose.Strain or {} end

--- A hose is out (whip_rope's), and the strain is on.
local function strainOn()
    return Config.Hose.Enabled ~= false and S().Enabled ~= false and GetResourceState('whip_rope') == 'started'
end

--- Where a key's pump stands (its key says, in tenths of a metre: shared/pumps.lua).
local function pumpOfKey(key)
    local x, y, z = key:match('^pump_(%-?%d+)_(%-?%d+)_(%-?%d+)_[AB]$')
    if not x then return nil end
    return vector3(tonumber(x) / 10.0, tonumber(y) / 10.0, tonumber(z) / 10.0)
end

--- Where the hose leaves the island's pump: its outlet (Config.Hose.Outlets) nearest `near`, or OutletHeight up.
local function outletOf(key, near)
    local at = pumpOfKey(key)
    if not at then return nil end
    for name, list in pairs(Config.Hose.Outlets or {}) do
        local pump = GetClosestObjectOfType(at.x, at.y, at.z, 1.0, GetHashKey(name), false, false, false)
        if pump ~= 0 then
            local best, bestD = nil, math.huge
            for _, o in ipairs(list) do
                local w = GetOffsetFromEntityInWorldCoords(pump, o.x, o.y, o.z)
                local d = #(w - near)
                if d < bestD then best, bestD = w, d end
            end
            if best then return best end
        end
    end
    return at + vector3(0.0, 0.0, tonumber(Config.Hose.OutletHeight) or 1.1)
end

--- The nozzle in this car (tied to it), or nil.
local function nozzleOn(veh)
    local c = GetEntityCoords(veh)
    local obj = GetClosestObjectOfType(c.x, c.y, c.z, 6.0, Nozzle.HASH, false, false, false)
    if obj ~= 0 and IsEntityAttachedToEntity(obj, veh) then return obj end
    return nil
end

--- Still driving `veh`, its nozzle (`key`) in it, in `state` ('car': its pump on its island; 'torn').
local function still(veh, key, state)
    local ped = PlayerPedId()
    if not DoesEntityExist(veh) or GetVehiclePedIsIn(ped, false) ~= veh or GetPedInVehicleSeat(veh, -1) ~= ped then
        return false
    end
    local f = Nozzle.faces[key]
    if not f or f.n ~= state or f.car ~= NetworkGetNetworkIdFromEntity(veh) then return false end
    return state ~= 'car' or not f.gone
end

--- Take up to `cut` m/s off the car's speed along (ux, uy) (away from what holds it); answers its speed that way.
local function holdBack(veh, ux, uy, cutOf)
    local v = GetEntityVelocity(veh)
    local out = v.x * ux + v.y * uy
    if out > 0.0 then
        local cut = math.min(out, cutOf(out))
        if cut > 0.0 then SetEntityVelocity(veh, v.x - ux * cut, v.y - uy * cut, v.z) end
    end
    return out
end

--- The way from `from` to `to`, flat, and how far (3D).
local function awayFrom(from, to)
    local d = to - from
    local flat = math.sqrt(d.x * d.x + d.y * d.y)
    if flat < 0.01 then return 0.0, 0.0, #d end
    return d.x / flat, d.y / flat, #d
end

--- Its pump on its island: held back, and the strain added up, every frame while this game drives the car.
local function pullOnPump(veh, key)
    local s = S()
    local L = tonumber(Config.Hose.Length) or 3.0
    local start = tonumber(s.Start) or 0.05
    local full = math.max(start + 0.01, tonumber(s.Full) or 0.25)
    local hold = tonumber(s.HoldDecel) or 14.0
    local seconds = math.max(0.1, tonumber(s.Seconds) or 2.5)
    local yank = tonumber(s.YankSpeed) or 7.0
    local stages = type(s.Stages) == 'table' and s.Stages or {}
    local creak, crack = tonumber(stages[1]) or 0.3, tonumber(stages[2]) or 0.7
    -- By the car's weight (Config.Hose.Strain.ByMass): a heavier car pulls harder, so it is held less before Full, tears
    -- the pump sooner and yanks it at a lower speed (by the square root: momentum); a lighter one the other way
    local m = type(s.ByMass) == 'table' and s.ByMass or nil
    if m then
        local mass = GetVehicleHandlingFloat(veh, 'CHandlingData', 'fMass') or 0.0
        local k = mass > 0.0 and mass / (tonumber(m.Reference) or 1500.0) or 1.0
        k = math.max(tonumber(m.Min) or 0.4, math.min(tonumber(m.Max) or 3.0, k))
        hold, seconds, yank = hold / k, seconds / k, yank / math.sqrt(k)
    end

    local nozzle = nozzleOn(veh)
    local outlet = outletOf(key, nozzle and GetEntityCoords(nozzle) or GetEntityCoords(veh))
    if not outlet then return Wait(250) end
    local given, told, toldAt, shakeAt, tornAt = 0.0, 0, 0, 0, nil
    while still(veh, key, 'car') do
        if nozzle and not DoesEntityExist(nozzle) then nozzle = nozzleOn(veh) end
        local p = nozzle and GetEntityCoords(nozzle) or GetEntityCoords(veh)
        local ux, uy, d = awayFrom(outlet, p)
        local stretch = d / L - 1.0
        local pull = math.max(0.0, math.min(1.0, (stretch - start) / (full - start)))
        if pull > 0.0 then
            local dt = GetFrameTime()
            local out = holdBack(veh, ux, uy, function(out)
                -- A yank goes on; held at Full (till it gives), no further; before it, by how hard it is pulled
                if out > yank then return 0.0 end
                -- Said off and still on its island 2 s later (a hose the server does not know): no longer held
                if tornAt and GetGameTimer() - tornAt > 2000 then return 0.0 end
                if stretch >= full and given < 1.0 then return out end
                return hold * pull * dt
            end)
            if out > yank and given < 1.0 then given = 1.0 end
            given = math.min(1.0, given + dt * pull / seconds)
            local now = GetGameTimer()
            if given < 1.0 and now >= shakeAt then
                shakeAt = now + SHAKE_EVERY_MS
                ShakeGameplayCam('SMALL_EXPLOSION_SHAKE', 0.02 + 0.06 * pull)
            end
            local stage = given >= 1.0 and 3 or given >= crack and 2 or given >= creak and 1 or 0
            -- Each stage once; coming away said again each second till the server has it off its island
            if stage > told or (stage == 3 and now - toldAt > 1000) then
                told, toldAt = stage, now
                if stage == 3 then tornAt = tornAt or now end
                TriggerServerEvent('whip_fuel:strain', key, stage)
            end
        end
        Wait(0)
    end
end

--- Its pump torn off and dragged: its weight holds the car back while the hose is taut.
local function dragPump(veh, key)
    local s = S()
    local L = tonumber(Config.Hose.Length) or 3.0
    local share = math.max(0.0, tonumber(s.DragShare) or 0.5)
    local drag = (tonumber(Config.Hose.TornGrip) or 6.0) * (tonumber(Config.Hose.TornMass) or 1400)
    local mass = math.max(500.0, GetVehicleHandlingFloat(veh, 'CHandlingData', 'fMass') or 0.0)
    local decel = drag / mass * share
    local nozzle = nozzleOn(veh)
    while still(veh, key, 'torn') do
        local copy = decel > 0.0 and Nozzle.tornCopy(key)
        if copy then
            if nozzle and not DoesEntityExist(nozzle) then nozzle = nozzleOn(veh) end
            local p = nozzle and GetEntityCoords(nozzle) or GetEntityCoords(veh)
            local ux, uy, d = awayFrom(GetEntityCoords(copy), p)
            if d > L then
                local dt = GetFrameTime()
                holdBack(veh, ux, uy, function() return decel * dt end)
            end
            Wait(0)
        else
            Wait(100)
        end
    end
end

CreateThread(function()
    while true do
        local ped = PlayerPedId()
        local veh = GetVehiclePedIsIn(ped, false)
        local key = veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped and strainOn() and Nozzle.inCar(veh)
        local f = key and Nozzle.faces[key]
        if f and f.n == 'car' and not f.gone then
            pullOnPump(veh, key)
        elseif f and f.n == 'torn' then
            dragPump(veh, key)
        else
            Wait(250)
        end
    end
end)

-- ============================================================================
-- EVERY GAME: THE STAGES, SEEN AND HEARD
-- ============================================================================

local function fx(name, at, scale)
    if not HasNamedPtfxAssetLoaded('core') then
        RequestNamedPtfxAsset('core')
        local untilAt = GetGameTimer() + 1000
        while not HasNamedPtfxAssetLoaded('core') and GetGameTimer() < untilAt do Wait(0) end
    end
    UseParticleFxAsset('core')
    StartParticleFxNonLoopedAtCoord(name, at.x, at.y, at.z, 0.0, 0.0, 0.0, scale or 1.0, false, false, false)
end

local function sound(name, set, at, range)
    PlaySoundFromCoord(-1, name, at.x, at.y, at.z, set, false, range or 30, false)
end

--- A stage of a pump giving way (server/hose.lua): `at` is where its hose leaves it (1 to 3) or where it snapped off
--- the car (4).
RegisterNetEvent('whip_fuel:strain', function(_, stage, at)
    if type(at) ~= 'table' or not tonumber(at.x) then return end
    local pos = vector3(at.x + 0.0, at.y + 0.0, at.z + 0.0)
    local me = GetEntityCoords(PlayerPedId())
    local far = #(me - pos)
    if far > FX_REACH then return end
    CreateThread(function()
        local found, ground = GetGroundZFor_3dCoord(pos.x, pos.y, pos.z + 0.5, false)
        local base = vector3(pos.x, pos.y, found and ground or pos.z - 2.0)
        if stage == 1 then
            fx('ent_dst_dust', base, 1.0)
        elseif stage == 2 then
            fx('ent_brk_sparking_wires', pos, 0.8)
            fx('ent_dst_concrete_large', base, 0.7)
            sound('Drill_Pin_Break', 'DLC_HEIST_FLEECA_SOUNDSET', pos, 25)
        elseif stage == 3 then
            fx('ent_dst_concrete_large', base, 1.2)
            fx('ent_dst_rocks', base, 1.0)
            fx('ent_sht_electrical_box', pos, 1.0)
            sound('Crash', 'DLC_HEIST_HACKING_SNAKE_SOUNDS', base, 40)
            if far < 12.0 then ShakeGameplayCam('MEDIUM_EXPLOSION_SHAKE', 0.12) end
        elseif stage == 4 then
            fx('ent_brk_sparking_wires', pos, 0.5)
            sound('Drill_Pin_Break', 'DLC_HEIST_FLEECA_SOUNDSET', pos, 25)
        end
    end)
end)
