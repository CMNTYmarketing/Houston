-- ═══════════════════════════════════════════════════════════════════
-- Houston ▸ client main — keybinds, NUI plumbing, notifications.
--   INSERT = admin menu (staff only) · T = sky chat · H = grab
-- ═══════════════════════════════════════════════════════════════════

local menuOpen = false
local chatFocused = false

-- ── notifications (also exported for any other resource to use) ──
local function notify(data)
    SendNUIMessage({ type = 'notify', payload = data })
end
RegisterNetEvent('houston:notify', notify)
exports('Notify', notify)

-- ── admin menu ──
local function openMenu()
    if menuOpen then return end
    local self = lib.callback.await('houston:menu:self', false)
    if not self or not self.isStaff then
        notify({ kind = 'error', title = 'Houston', message = 'Staff only.' })
        return
    end
    menuOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ type = 'admin:open', payload = self })
end

local function closeMenu()
    if not menuOpen then return end
    menuOpen = false
    if not chatFocused then SetNuiFocus(false, false) end
    SendNUIMessage({ type = 'admin:close' })
end

RegisterCommand('houstonmenu', function()
    if menuOpen then closeMenu() else openMenu() end
end, false)
RegisterKeyMapping('houstonmenu', 'Houston — open the admin menu', 'keyboard', 'INSERT')
RegisterCommand('admin', function() openMenu() end, false)

-- ── NUI callbacks: the panel talking back ──
RegisterNUICallback('close', function(_, cb)
    closeMenu()
    cb({})
end)

-- generic data fetches, proxied straight to the server callbacks
local PROXIES = {
    players    = 'houston:menu:players',
    player     = 'houston:menu:player',
    search     = 'houston:menu:search',
    action     = 'houston:menu:action',
    removeItem = 'houston:menu:removeItem',
    staffList  = 'houston:menu:staffList',
    staffSet   = 'houston:menu:staffSet',
    staffRemove= 'houston:menu:staffRemove',
    bans       = 'houston:menu:bans',
    logs       = 'houston:menu:logs',
}
for name, event in pairs(PROXIES) do
    RegisterNUICallback(name, function(data, cb)
        local ok, res, err = pcall(function()
            return lib.callback.await(event, false, data and data.arg)
        end)
        cb({ ok = ok and res ~= false, data = ok and res or nil, error = err })
    end)
end

-- tools tab buttons run the real chat commands — one code path for everything
RegisterNUICallback('runCommand', function(data, cb)
    if type(data) == 'table' and type(data.cmd) == 'string' then
        -- only Houston's own commands can be run from the panel
        local allowed = {
            nc = true, dv = true, wall = true, god = true, godarea = true, dvarea = true,
            dvo = true, tpway = true, jump = true, mutearea = true, id = true,
        }
        local first = data.cmd:match('^(%S+)')
        if allowed[first] then
            ExecuteCommand(data.cmd)
        end
    end
    cb({})
end)

-- ── refresh my own panel if the Owner edits my perms while I'm on ──
RegisterNetEvent('houston:selfChanged', function()
    if menuOpen then
        local self = lib.callback.await('houston:menu:self', false)
        SendNUIMessage({ type = 'admin:self', payload = self })
    end
    notify({ kind = 'info', title = 'Houston', message = 'Your staff access was updated.' })
end)

-- ── teleport + heal plumbing ──
RegisterNetEvent('houston:teleport', function(x, y, z)
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    DoScreenFadeOut(200)
    Wait(250)
    if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped then
        SetEntityCoords(veh, x, y, z + 0.5, false, false, false, false)
    else
        SetEntityCoords(ped, x, y, z + 0.5, false, false, false, false)
    end
    Wait(250)
    DoScreenFadeIn(400)
end)

RegisterNetEvent('houston:healed', function()
    local ped = PlayerPedId()
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    ClearPedBloodDamage(ped)
    SetPedArmour(ped, 100)
end)

-- ── voice mute enforcement ──
local isMuted = false
RegisterNetEvent('houston:muted', function(state)
    isMuted = state
    if state then
        pcall(function() exports['pma-voice']:overrideProximityRange(0.05, true) end)
        notify({ kind = 'warning', title = 'Muted', message = 'A staff member muted you.' })
    else
        pcall(function() exports['pma-voice']:clearProximityOverride() end)
        notify({ kind = 'info', title = 'Unmuted', message = 'You can talk again.' })
    end
end)

exports('IsMenuOpen', function() return menuOpen end)

-- shared state for chat.lua
Houston_SetChatFocused = function(state) chatFocused = state end
Houston_IsMenuOpen = function() return menuOpen end
