-- ═══════════════════════════════════════════════════════════════════
-- Houston ▸ commands — every staff power, all validated HERE on the
-- server, every use written to houston_logs AND the Discord logs.
-- The admin menu calls the same functions; there is one code path.
-- ═══════════════════════════════════════════════════════════════════

HoustonCmd = {}

local FT = Config.FeetToMeters

-- ── guard: is this player allowed to do this? ──
local function guard(src, perm)
    if src == 0 then return false end
    if not HoustonPerms.Can(src, perm) then
        Houston.Notify(src, 'error', 'No Permission', 'You do not have access to that.')
        return false
    end
    return true
end

local function logCmd(src, action, detailText, targetSrc)
    Houston.Audit(src, action, targetSrc, { text = detailText })
    local me = Houston.online[src]
    HoustonDiscord.Log('commands', '🛠️ ' .. action,
        ('**%s** [#%s] — %s'):format(me and me.name or '?', me and me.pid or '?', detailText or ''),
        HoustonDiscord.Colors.grey)
end

local function targetOf(src, arg, verb)
    local target = Houston.FindOnline(arg)
    if not target then
        Houston.Notify(src, 'error', 'Not Found', ('No online player matches "%s".'):format(tostring(arg)))
        return nil
    end
    return target
end

local function feetArg(arg, fallback)
    local ft = tonumber(arg) or fallback
    if not ft then return nil end
    return math.min(ft, Config.MaxAreaFeet)
end

-- ═══════════════════ movement / self ═══════════════════

function HoustonCmd.Noclip(src)
    if not guard(src, 'noclip') then return end
    TriggerClientEvent('houston:noclip', src)
    logCmd(src, 'noclip', 'toggled noclip')
end

function HoustonCmd.Jump(src)
    if not guard(src, 'jump') then return end
    TriggerClientEvent('houston:jump', src)
    logCmd(src, 'superjump', 'toggled super jump')
end

function HoustonCmd.Tpway(src)
    if not guard(src, 'tpway') then return end
    TriggerClientEvent('houston:tpway', src)
    logCmd(src, 'tpway', 'teleported to waypoint')
end

function HoustonCmd.Wall(src)
    if not guard(src, 'walls') then return end
    TriggerClientEvent('houston:wall', src)
    logCmd(src, 'walls', 'toggled walls')
end

-- ═══════════════════ teleports ═══════════════════

function HoustonCmd.TpTo(src, idArg)
    if not guard(src, 'tpto') then return end
    local target = targetOf(src, idArg); if not target then return end
    local coords = GetEntityCoords(GetPlayerPed(target))
    TriggerClientEvent('houston:teleport', src, coords.x, coords.y, coords.z)
    local t = Houston.online[target]
    Houston.Notify(src, 'success', 'Teleported', ('You jumped to %s [#%d].'):format(t.name, t.pid))
    logCmd(src, 'tpto', ('teleported to %s [#%d]'):format(t.name, t.pid), target)
end

function HoustonCmd.TpToMe(src, idArg)
    if not guard(src, 'tptome') then return end
    local target = targetOf(src, idArg); if not target then return end
    if not HoustonPerms.CanTpToMe(src, target) then
        Houston.Notify(src, 'error', 'Protected', 'That staff member cannot be teleported.')
        return
    end
    local coords = GetEntityCoords(GetPlayerPed(src))
    TriggerClientEvent('houston:teleport', target, coords.x, coords.y, coords.z)
    local t = Houston.online[target]
    Houston.Notify(src, 'success', 'Brought', ('%s [#%d] was brought to you.'):format(t.name, t.pid))
    logCmd(src, 'tptome', ('brought %s [#%d] to them'):format(t.name, t.pid), target)
end

-- ═══════════════════ life ═══════════════════

local function reviveOne(target)
    pcall(function() exports.qbx_medical:Revive(target) end)
    TriggerClientEvent('houston:healed', target)
end

function HoustonCmd.God(src, idArg)
    if not guard(src, 'god') then return end
    local target = idArg and targetOf(src, idArg) or src
    if not target then return end
    reviveOne(target)
    local t = Houston.online[target]
    Houston.Notify(src, 'success', 'Revived', target == src and 'You are back at full health.'
        or ('%s [#%d] was revived.'):format(t.name, t.pid))
    if target ~= src then
        Houston.Notify(target, 'success', 'Revived', 'A staff member brought you back.')
    end
    logCmd(src, 'god', target == src and 'revived self' or ('revived %s [#%d]'):format(t.name, t.pid), target ~= src and target or nil)
end

function HoustonCmd.GodArea(src, ftArg)
    if not guard(src, 'godarea') then return end
    local ft = feetArg(ftArg, nil)
    if not ft then
        Houston.Notify(src, 'error', 'God Area', 'Use: /godarea <feet> — example /godarea 1000')
        return
    end
    local radius = ft * FT
    local center = GetEntityCoords(GetPlayerPed(src))
    local count = 0
    for _, pid in ipairs(GetPlayers()) do
        local p = tonumber(pid)
        local ped = GetPlayerPed(p)
        if ped and ped ~= 0 and #(GetEntityCoords(ped) - center) <= radius then
            reviveOne(p)
            count += 1
        end
    end
    Houston.Notify(src, 'success', 'God Area', ('Revived %d player(s) within %d ft.'):format(count, ft))
    logCmd(src, 'godarea', ('revived %d players within %d ft'):format(count, ft))
end

-- ═══════════════════ cleanup ═══════════════════

-- /dv — the client tells us which vehicle it means (current or aimed)
RegisterNetEvent('houston:dv:do', function(netId)
    local src = source
    if not HoustonPerms.Can(src, 'deletevehicle') then return end
    local veh = NetworkGetEntityFromNetworkId(netId)
    if not veh or veh == 0 or GetEntityType(veh) ~= 2 then return end
    if #(GetEntityCoords(veh) - GetEntityCoords(GetPlayerPed(src))) > 40.0 then return end
    DeleteEntity(veh)
    Houston.Notify(src, 'success', 'Vehicle Deleted', 'Gone.')
    logCmd(src, 'deletevehicle', 'deleted a vehicle')
end)

function HoustonCmd.Dv(src)
    if not guard(src, 'deletevehicle') then return end
    TriggerClientEvent('houston:dv', src)
end

function HoustonCmd.DvArea(src, ftArg)
    if not guard(src, 'deletearea') then return end
    local ft = feetArg(ftArg, nil)
    if not ft then
        Houston.Notify(src, 'error', 'Delete Area', 'Use: /dvarea <feet> — example /dvarea 1000')
        return
    end
    local radius = ft * FT
    local center = GetEntityCoords(GetPlayerPed(src))
    local count = 0
    for _, veh in ipairs(GetAllVehicles()) do
        if DoesEntityExist(veh) and #(GetEntityCoords(veh) - center) <= radius then
            -- never delete a vehicle someone is sitting in
            local occupied = false
            for seat = -1, 6 do
                if GetPedInVehicleSeat(veh, seat) ~= 0 then occupied = true break end
            end
            if not occupied then
                DeleteEntity(veh)
                count += 1
            end
        end
    end
    Houston.Notify(src, 'success', 'Delete Area', ('Deleted %d empty vehicle(s) within %d ft.'):format(count, ft))
    logCmd(src, 'deletearea', ('deleted %d vehicles within %d ft'):format(count, ft))
end

local dvoWhitelist = {}
for _, hash in ipairs(Config.DvoWhitelist) do dvoWhitelist[hash] = true end

function HoustonCmd.Dvo(src)
    if not guard(src, 'deleteobject') then return end
    local radius = Config.DvoRadiusFeet * FT
    local center = GetEntityCoords(GetPlayerPed(src))
    local count = 0
    for _, obj in ipairs(GetAllObjects()) do
        if DoesEntityExist(obj)
            and not dvoWhitelist[GetEntityModel(obj)]
            and #(GetEntityCoords(obj) - center) <= radius then
            DeleteEntity(obj)
            count += 1
        end
    end
    Houston.Notify(src, 'success', 'Objects Cleared', ('Deleted %d spawned object(s) within %d ft.'):format(count, Config.DvoRadiusFeet))
    logCmd(src, 'deleteobject', ('deleted %d objects'):format(count))
end

-- ═══════════════════ mute ═══════════════════

local function setMuted(target, muted)
    local t = Houston.online[target]
    if not t then return end
    t.muted = muted
    TriggerClientEvent('houston:muted', target, muted)
end

function HoustonCmd.Mute(src, idArg)
    if not guard(src, 'mute') then return end
    local target = targetOf(src, idArg); if not target then return end
    local t = Houston.online[target]
    setMuted(target, not t.muted)
    Houston.Notify(src, 'success', t.muted and 'Muted' or 'Unmuted', ('%s [#%d] is now %s.'):format(t.name, t.pid, t.muted and 'muted' or 'unmuted'))
    logCmd(src, 'mute', ('%s %s [#%d]'):format(t.muted and 'muted' or 'unmuted', t.name, t.pid), target)
end

function HoustonCmd.MuteArea(src, ftArg)
    if not guard(src, 'mute') then return end
    local ft = feetArg(ftArg, 100)
    local radius = ft * FT
    local center = GetEntityCoords(GetPlayerPed(src))
    local count = 0
    for _, pid in ipairs(GetPlayers()) do
        local p = tonumber(pid)
        if p ~= src then
            local ped = GetPlayerPed(p)
            if ped and ped ~= 0 and #(GetEntityCoords(ped) - center) <= radius then
                setMuted(p, true)
                count += 1
            end
        end
    end
    Houston.Notify(src, 'success', 'Area Muted', ('Muted %d player(s) within %d ft.'):format(count, ft))
    logCmd(src, 'mutearea', ('muted %d players within %d ft'):format(count, ft))
end

-- ═══════════════════ ragdoll ═══════════════════

function HoustonCmd.Ney(src, idArg)
    if not guard(src, 'ney') then return end
    local target = targetOf(src, idArg); if not target then return end
    TriggerClientEvent('houston:ragdoll', target)
    local t = Houston.online[target]
    Houston.Notify(src, 'success', 'Ney!', ('%s [#%d] just fell over.'):format(t.name, t.pid))
    logCmd(src, 'ney', ('ragdolled %s [#%d]'):format(t.name, t.pid), target)
end

-- ═══════════════════ grab (H) ═══════════════════

local grabs = {}   -- grabberSrc -> targetSrc

RegisterNetEvent('houston:grab:request', function(targetNetId)
    local src = source
    if not HoustonPerms.Can(src, 'hgrab') then return end
    if grabs[src] then
        local held = grabs[src]
        grabs[src] = nil
        TriggerClientEvent('houston:grab:release', held)
        logCmd(src, 'hgrab', 'released their grab', held)
        return
    end
    local targetPed = NetworkGetEntityFromNetworkId(targetNetId)
    if not targetPed or targetPed == 0 then return end
    local target
    for _, pid in ipairs(GetPlayers()) do
        local p = tonumber(pid)
        if GetPlayerPed(p) == targetPed then target = p break end
    end
    if not target or target == src then return end
    if #(GetEntityCoords(targetPed) - GetEntityCoords(GetPlayerPed(src))) > (Config.GrabDistance + 2.0) then return end
    grabs[src] = target
    TriggerClientEvent('houston:grab:hold', target, src)
    local t = Houston.online[target]
    Houston.Notify(src, 'info', 'Grabbed', ('Holding %s [#%d]. Press H again to let go.'):format(t.name, t.pid))
    logCmd(src, 'hgrab', ('grabbed %s [#%d]'):format(t.name, t.pid), target)
end)

AddEventHandler('playerDropped', function()
    local src = source
    if grabs[src] then
        TriggerClientEvent('houston:grab:release', grabs[src])
        grabs[src] = nil
    end
    for grabber, held in pairs(grabs) do
        if held == src then grabs[grabber] = nil end
    end
end)

-- ═══════════════════ kick / ban / unban / warn ═══════════════════

function HoustonCmd.Kick(src, idArg, reason)
    if not guard(src, 'kick') then return end
    local target = targetOf(src, idArg); if not target then return end
    if HoustonPerms.Get(target) and HoustonPerms.Get(target).level <= 2 and not HoustonPerms.IsOwner(src) then
        Houston.Notify(src, 'error', 'Protected', 'You cannot kick that staff member.')
        return
    end
    reason = reason and reason ~= '' and reason or nil
    if not reason then
        Houston.Notify(src, 'error', 'Kick', 'A reason is required: /kick <id> <reason>')
        return
    end
    local t = Houston.online[target]
    local coords = GetEntityCoords(GetPlayerPed(target))
    local me = Houston.online[src]

    Houston.AuditPid(src, 'kick', t.pid, t.name, { reason = reason })
    HoustonDiscord.Log('kicks', '👢 Kick',
        ('**%s** [#%d] was kicked by **%s** [#%d]\n**Reason:** %s'):format(t.name, t.pid, me.name, me.pid, reason),
        HoustonDiscord.Colors.orange)

    -- the floating shame marker where they stood, for everyone to see
    TriggerClientEvent('houston:kickmark', -1, coords.x, coords.y, coords.z,
        ('%s [#%d]'):format(t.name, t.pid), reason, Config.KickMarkMins * 60000)

    HoustonChat.System('kick', ('👢 %s [#%d] was kicked — %s'):format(t.name, t.pid, reason),
        { pid = t.pid, name = t.name, avatar = t.avatar })

    DropPlayer(target, ('You were kicked from the city.\nReason: %s'):format(reason))
    Houston.Notify(src, 'success', 'Kicked', ('%s [#%d] is out. Reason: %s'):format(t.name, t.pid, reason))
end

-- Ban by permanent city id — works for online AND offline players.
function HoustonCmd.BanPid(src, pid, reasonKey)
    if not guard(src, 'ban') then return end
    local rule = Config.BanReasons[reasonKey]
    if not rule then
        Houston.Notify(src, 'error', 'Ban', 'Reason must be one of: hacker, culture, crashout, whitelist')
        return
    end
    local row = MySQL.single.await('SELECT * FROM houston_players WHERE id = ?', { pid })
    if not row then
        Houston.Notify(src, 'error', 'Ban', ('No player with city ID #%s exists.'):format(tostring(pid)))
        return
    end
    local targetSrc = Houston.byPid[row.id]
    if targetSrc and HoustonPerms.Get(targetSrc) and HoustonPerms.Get(targetSrc).level <= 2 and not HoustonPerms.IsOwner(src) then
        Houston.Notify(src, 'error', 'Protected', 'You cannot ban that staff member.')
        return
    end
    local me = Houston.online[src]
    local expiresSql = rule.days > 0 and os.date('%Y-%m-%d %H:%M:%S', os.time() + rule.days * 86400) or nil

    MySQL.insert.await([[
        INSERT INTO houston_bans (player_id, license, discord, steam, reason, expires_at, banned_by)
        VALUES (?, ?, ?, ?, ?, ?, ?)
    ]], { row.id, row.license, row.discord, row.steam, reasonKey, expiresSql, me and me.pid })

    Houston.AuditPid(src, 'ban', row.id, row.name, { reason = reasonKey, days = rule.days })
    HoustonDiscord.Log('bans', '⛔ Ban',
        ('**%s** [#%d] was banned by **%s** [#%d]\n**Reason:** %s%s'):format(
            row.name or '?', row.id, me and me.name or '?', me and me.pid or 0, rule.label,
            rule.days > 0 and (' (%d days)'):format(rule.days) or ' (permanent)'),
        HoustonDiscord.Colors.red)

    HoustonChat.System('ban', ('⛔ %s [#%d] was BANNED — %s'):format(row.name or 'Unknown', row.id, rule.label),
        { pid = row.id, name = row.name, avatar = row.avatar_url })

    if targetSrc then
        DropPlayer(targetSrc, ('You have been banned from this city.\nReason: %s%s'):format(
            rule.label, rule.days > 0 and (' — %d days'):format(rule.days) or ''))
    end
    Houston.Notify(src, 'success', 'Banned', ('#%d %s — %s.'):format(row.id, row.name or '', rule.label))
end

function HoustonCmd.Ban(src, idArg, reasonKey)
    if not guard(src, 'ban') then return end
    -- accept an online server/city id or name; resolve to the permanent pid
    local target = Houston.FindOnline(idArg)
    local pid = target and Houston.online[target].pid or tonumber(tostring(idArg):gsub('^#', ''))
    if not pid then
        Houston.Notify(src, 'error', 'Ban', 'Use: /ban <id> <hacker|culture|crashout|whitelist>')
        return
    end
    HoustonCmd.BanPid(src, pid, reasonKey)
end

function HoustonCmd.Unban(src, pidArg)
    if not guard(src, 'unban') then return end
    local pid = tonumber(tostring(pidArg or ''):gsub('^#', ''))
    if not pid then
        Houston.Notify(src, 'error', 'Unban', 'Use: /unban <city id>')
        return
    end
    local me = Houston.online[src]
    local row = MySQL.single.await('SELECT * FROM houston_players WHERE id = ?', { pid })
    local n = MySQL.update.await('UPDATE houston_bans SET active = 0, unbanned_by = ?, unbanned_at = NOW() WHERE player_id = ? AND active = 1',
        { me and me.pid, pid })
    if not n or n == 0 then
        Houston.Notify(src, 'error', 'Unban', ('#%d has no active ban.'):format(pid))
        return
    end
    Houston.AuditPid(src, 'unban', pid, row and row.name)
    HoustonDiscord.Log('bans', '🔵 Unban',
        ('**%s** [#%d] was unbanned by **%s** [#%d]'):format(row and row.name or '?', pid, me and me.name or '?', me and me.pid or 0),
        HoustonDiscord.Colors.blue)
    HoustonChat.System('unban', ('🔵 %s [#%d] was unbanned — welcome back'):format(row and row.name or 'Unknown', pid),
        { pid = pid, name = row and row.name, avatar = row and row.avatar_url })
    Houston.Notify(src, 'success', 'Unbanned', ('#%d %s can fly in again.'):format(pid, row and row.name or ''))
end

function HoustonCmd.Warn(src, pid, reason, clip)
    if not HoustonPerms.IsStaff(src) then
        Houston.Notify(src, 'error', 'No Permission', 'Staff only.')
        return false
    end
    pid = tonumber(pid)
    if not pid or not reason or reason == '' then
        Houston.Notify(src, 'error', 'Warning', 'A player and a reason are required.')
        return false
    end
    local row = MySQL.single.await('SELECT id, name FROM houston_players WHERE id = ?', { pid })
    if not row then
        Houston.Notify(src, 'error', 'Warning', ('No player with city ID #%d.'):format(pid))
        return false
    end
    local me = Houston.online[src]
    MySQL.insert.await('INSERT INTO houston_warnings (player_id, staff_id, reason, clip) VALUES (?, ?, ?, ?)',
        { pid, me.pid, reason, clip and clip ~= '' and clip or nil })
    Houston.AuditPid(src, 'warn', pid, row.name, { reason = reason, clip = clip })
    HoustonDiscord.Log('warnings', '⚠️ Staff Warning',
        ('**%s** [#%d] was warned by **%s** [#%d]\n**Reason:** %s%s'):format(
            row.name or '?', pid, me.name, me.pid, reason,
            (clip and clip ~= '') and ('\n**Clip:** %s'):format(clip) or ''),
        HoustonDiscord.Colors.orange)
    local targetSrc = Houston.byPid[pid]
    if targetSrc then
        Houston.Notify(targetSrc, 'warning', 'Staff Warning', reason)
    end
    Houston.Notify(src, 'success', 'Warning Issued', ('#%d %s was warned.'):format(pid, row.name or ''))
    return true
end

-- ═══════════════════ chat command bindings ═══════════════════

local function cmd(name, fn)
    RegisterCommand(name, function(source, args)
        if source == 0 then print('[houston] in-game only') return end
        fn(source, args)
    end, false)
end

cmd('nc',      function(s) HoustonCmd.Noclip(s) end)
cmd('jump',    function(s) HoustonCmd.Jump(s) end)
cmd('tpway',   function(s) HoustonCmd.Tpway(s) end)
cmd('wall',    function(s) HoustonCmd.Wall(s) end)
cmd('dv',      function(s) HoustonCmd.Dv(s) end)
cmd('dvo',     function(s) HoustonCmd.Dvo(s) end)
cmd('tpto',    function(s, a) HoustonCmd.TpTo(s, a[1]) end)
cmd('tptome',  function(s, a) HoustonCmd.TpToMe(s, a[1]) end)
cmd('god',     function(s, a) HoustonCmd.God(s, a[1]) end)
cmd('godarea', function(s, a) HoustonCmd.GodArea(s, a[1]) end)
cmd('dvarea',  function(s, a) HoustonCmd.DvArea(s, a[1]) end)
cmd('mute',    function(s, a) HoustonCmd.Mute(s, a[1]) end)
cmd('mutearea',function(s, a) HoustonCmd.MuteArea(s, a[1]) end)
cmd('ney',     function(s, a) HoustonCmd.Ney(s, a[1]) end)
cmd('ban',     function(s, a) HoustonCmd.Ban(s, a[1], (a[2] or ''):lower()) end)
cmd('unban',   function(s, a) HoustonCmd.Unban(s, a[1]) end)
cmd('kick',    function(s, a) HoustonCmd.Kick(s, a[1], table.concat(a, ' ', 2)) end)
cmd('warn',    function(s, a)
    local target = Houston.FindOnline(a[1])
    local pid = target and Houston.online[target].pid or tonumber(tostring(a[1] or ''):gsub('^#', ''))
    HoustonCmd.Warn(s, pid, table.concat(a, ' ', 2), nil)
end)

-- ═══════════════════ walls data feed ═══════════════════
-- the /wall overlay polls this while active — name, city id, gang, staff rank
lib.callback.register('houston:wall:data', function(src)
    if not HoustonPerms.Can(src, 'walls') then return {} end
    local out = {}
    for psrc, me in pairs(Houston.online) do
        local entry = { pid = me.pid, name = me.name }
        local ok, player = pcall(function() return exports.qbx_core:GetPlayer(psrc) end)
        if ok and player and player.PlayerData then
            if player.PlayerData.gang and player.PlayerData.gang.name ~= 'none' then
                entry.gang = player.PlayerData.gang.label or player.PlayerData.gang.name
            end
        end
        local s = HoustonPerms.Get(psrc)
        if s then entry.staff = ('%s %s'):format(s.team, s.role) end
        out[tostring(psrc)] = entry
    end
    return out
end)
