-- ═══════════════════════════════════════════════════════════════════
-- Houston ▸ client actions — noclip, walls, grab, superjump, ragdoll,
-- waypoint teleport, vehicle picking, kick markers.
-- ═══════════════════════════════════════════════════════════════════

-- ─────────────────────────── noclip ───────────────────────────
local noclip = false

RegisterNetEvent('houston:noclip', function()
    noclip = not noclip
    local ped = PlayerPedId()
    SetEntityInvincible(ped, noclip)
    SetEntityVisible(ped, not noclip, false)
    SetEntityCollision(ped, not noclip, not noclip)
    FreezeEntityPosition(ped, noclip)
    exports.houston:Notify({ kind = noclip and 'success' or 'info', title = 'No Clip', message = noclip and 'ON — WASD to fly, SPACE up, CTRL down, SHIFT fast.' or 'OFF' })
    if not noclip then return end
    CreateThread(function()
        while noclip do
            Wait(0)
            ped = PlayerPedId()
            local speed = 0.6
            if IsControlPressed(0, 21) then speed = 3.0 end      -- SHIFT = fast
            local heading = GetGameplayCamRot(2).z
            local pitch = GetGameplayCamRot(2).x
            local pos = GetEntityCoords(ped)
            local dx, dy, dz = 0.0, 0.0, 0.0
            local radH, radP = math.rad(heading), math.rad(pitch)
            local fx = -math.sin(radH) * math.cos(radP)
            local fy = math.cos(radH) * math.cos(radP)
            local fz = math.sin(radP)
            if IsControlPressed(0, 32) then dx = dx + fx * speed dy = dy + fy * speed dz = dz + fz * speed end -- W
            if IsControlPressed(0, 33) then dx = dx - fx * speed dy = dy - fy * speed dz = dz - fz * speed end -- S
            if IsControlPressed(0, 34) then dx = dx + -math.sin(radH + math.pi/2) * speed dy = dy + math.cos(radH + math.pi/2) * speed end -- A
            if IsControlPressed(0, 35) then dx = dx + -math.sin(radH - math.pi/2) * speed dy = dy + math.cos(radH - math.pi/2) * speed end -- D
            if IsControlPressed(0, 22) then dz = dz + speed end  -- SPACE
            if IsControlPressed(0, 36) then dz = dz - speed end  -- CTRL
            SetEntityCoordsNoOffset(ped, pos.x + dx, pos.y + dy, pos.z + dz, true, true, true)
            SetEntityHeading(ped, heading)
        end
        local p = PlayerPedId()
        SetEntityInvincible(p, false)
        SetEntityVisible(p, true, false)
        SetEntityCollision(p, true, true)
        FreezeEntityPosition(p, false)
    end)
end)

-- ─────────────────────────── super jump ───────────────────────────
local superjump = false
RegisterNetEvent('houston:jump', function()
    superjump = not superjump
    exports.houston:Notify({ kind = superjump and 'success' or 'info', title = 'Super Jump', message = superjump and 'ON' or 'OFF' })
    if not superjump then return end
    CreateThread(function()
        while superjump do
            Wait(0)
            SetSuperJumpThisFrame(PlayerId())
        end
    end)
end)

-- ─────────────────────────── ragdoll (/ney) ───────────────────────────
RegisterNetEvent('houston:ragdoll', function()
    local ped = PlayerPedId()
    SetPedCanRagdoll(ped, true)
    SetPedToRagdoll(ped, 7000, 7000, 0, true, true, false)
end)

-- ─────────────────────────── waypoint teleport ───────────────────────────
RegisterNetEvent('houston:tpway', function()
    local blip = GetFirstBlipInfoId(8)
    if not DoesBlipExist(blip) then
        exports.houston:Notify({ kind = 'error', title = 'TP Waypoint', message = 'Set a waypoint on the map first.' })
        return
    end
    local coords = GetBlipInfoIdCoord(blip)
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    local ent = (veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped) and veh or ped
    DoScreenFadeOut(200)
    Wait(250)
    -- find the ground: probe downward from a stack of heights
    local found, z = false, 0.0
    for _, h in ipairs({ 1000.0, 800.0, 600.0, 400.0, 300.0, 200.0, 100.0, 50.0 }) do
        SetEntityCoordsNoOffset(ent, coords.x, coords.y, h, false, false, false)
        Wait(50)
        found, z = GetGroundZFor_3dCoord(coords.x, coords.y, h, false)
        if found then break end
    end
    SetEntityCoords(ent, coords.x, coords.y, found and (z + 1.0) or 1000.0, false, false, false, false)
    if not found then GiveDelayedWeaponToPed(ped, `GADGET_PARACHUTE`, 1, false) end
    Wait(200)
    DoScreenFadeIn(400)
end)

-- ─────────────────────────── /dv vehicle picker ───────────────────────────
RegisterNetEvent('houston:dv', function()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then
        -- closest vehicle within 10m
        local pos = GetEntityCoords(ped)
        veh = GetClosestVehicle(pos.x, pos.y, pos.z, 10.0, 0, 71)
        if veh == 0 then
            -- last resort: scan the pool
            local best, bestDist = 0, 10.0
            for _, v in ipairs(GetGamePool('CVehicle')) do
                local d = #(GetEntityCoords(v) - pos)
                if d < bestDist then best, bestDist = v, d end
            end
            veh = best
        end
    end
    if veh == 0 then
        exports.houston:Notify({ kind = 'error', title = 'Delete Vehicle', message = 'No vehicle close enough.' })
        return
    end
    TriggerServerEvent('houston:dv:do', NetworkGetNetworkIdFromEntity(veh))
end)

-- ─────────────────────────── walls (player ESP) ───────────────────────────
local wallsOn = false
local wallData = {}

RegisterNetEvent('houston:wall', function()
    wallsOn = not wallsOn
    exports.houston:Notify({ kind = wallsOn and 'success' or 'info', title = 'Walls', message = wallsOn and 'ON' or 'OFF' })
    if not wallsOn then return end
    -- refresher
    CreateThread(function()
        while wallsOn do
            wallData = lib.callback.await('houston:wall:data', false) or {}
            Wait(5000)
        end
    end)
    -- painter
    CreateThread(function()
        while wallsOn do
            Wait(0)
            local myPos = GetEntityCoords(PlayerPedId())
            for _, player in ipairs(GetActivePlayers()) do
                local sid = GetPlayerServerId(player)
                local info = wallData[tostring(sid)]
                if info and player ~= PlayerId() then
                    local ped = GetPlayerPed(player)
                    local pos = GetEntityCoords(ped)
                    if #(pos - myPos) < 120.0 then
                        local line1 = ('%s  #%d'):format(info.name or '?', info.pid or 0)
                        local line2 = info.gang and ('🩸 ' .. info.gang) or nil
                        local line3 = info.staff and ('🛡️ ' .. info.staff) or nil
                        local text = line1
                        if line2 then text = text .. '\n' .. line2 end
                        if line3 then text = text .. '\n' .. line3 end
                        local sx, sy = World3dToScreen2d(pos.x, pos.y, pos.z + 1.1)
                        if sx then
                            SetTextScale(0.32, 0.32)
                            SetTextFont(4)
                            SetTextColour(190, 220, 255, 235)
                            SetTextOutline()
                            SetTextCentre(true)
                            SetTextEntry('STRING')
                            AddTextComponentString(text)
                            DrawText(sx, sy)
                        end
                    end
                end
            end
        end
    end)
end)

-- ─────────────────────────── H grab ───────────────────────────
local heldBy = nil   -- server id of the staff member holding me

RegisterCommand('houstongrab', function()
    -- the server decides if we're staff; we just nominate the nearest player
    local myPed = PlayerPedId()
    local myPos = GetEntityCoords(myPed)
    local best, bestDist = nil, 3.0
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            local ped = GetPlayerPed(player)
            local d = #(GetEntityCoords(ped) - myPos)
            if d < bestDist then best, bestDist = ped, d end
        end
    end
    -- with no target we still ping the server — that's how a grab is RELEASED
    TriggerServerEvent('houston:grab:request', best and NetworkGetNetworkIdFromEntity(best) or 0)
end, false)
RegisterKeyMapping('houstongrab', 'Houston — grab the nearest player (staff)', 'keyboard', 'H')

RegisterNetEvent('houston:grab:hold', function(grabberServerId)
    local grabberPed = GetPlayerPed(GetPlayerFromServerId(grabberServerId))
    if grabberPed == 0 then return end
    heldBy = grabberServerId
    AttachEntityToEntity(PlayerPedId(), grabberPed, 11816, 0.35, 0.45, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
    exports.houston:Notify({ kind = 'warning', title = 'Grabbed', message = 'A staff member has hold of you.' })
end)

RegisterNetEvent('houston:grab:release', function()
    heldBy = nil
    DetachEntity(PlayerPedId(), true, false)
    exports.houston:Notify({ kind = 'info', title = 'Released', message = 'You were let go.' })
end)

-- ─────────────────────────── kick markers ───────────────────────────
local kickMarks = {}

local painting = false

RegisterNetEvent('houston:kickmark', function(x, y, z, who, reason, durationMs)
    kickMarks[#kickMarks + 1] = { x = x, y = y, z = z, who = who, reason = reason, until_ = GetGameTimer() + (durationMs or 300000) }
    if painting then return end
    painting = true
    CreateThread(function()
        while #kickMarks > 0 do
            Wait(0)
            local now = GetGameTimer()
            local myPos = GetEntityCoords(PlayerPedId())
            local alive = false
            for i = #kickMarks, 1, -1 do
                local m = kickMarks[i]
                if now > m.until_ then
                    table.remove(kickMarks, i)
                else
                    alive = true
                    if #(vector3(m.x, m.y, m.z) - myPos) < 150.0 then
                        local sx, sy = World3dToScreen2d(m.x, m.y, m.z + 0.6)
                        if sx then
                            SetTextScale(0.38, 0.38)
                            SetTextFont(4)
                            SetTextColour(255, 120, 80, 240)
                            SetTextOutline()
                            SetTextCentre(true)
                            SetTextEntry('STRING')
                            AddTextComponentString(('👢 %s was kicked here\n%s'):format(m.who, m.reason))
                            DrawText(sx, sy)
                        end
                    end
                end
            end
            if not alive then break end
        end
        painting = false
    end)
end)
