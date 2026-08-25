-- ═══════════════════════════════════════════════════════════════════
-- Houston ▸ menu backend — everything the admin panel shows or does.
-- The panel is just buttons; every action lands in HoustonCmd, which
-- re-checks permissions. The UI hiding things is cosmetic, not security.
-- ═══════════════════════════════════════════════════════════════════

-- who am I + what can the panel show me
lib.callback.register('houston:menu:self', function(src)
    local me = Houston.online[src]
    if not me then return { isStaff = false } end
    local s = HoustonPerms.Get(src)
    if not s then return { isStaff = false } end
    local permList = {}
    for _, p in ipairs(Config.Perms) do
        if HoustonPerms.Can(src, p.key) then permList[#permList + 1] = p.key end
    end
    return {
        isStaff = true,
        owner = s.owner or false,
        cityId = me.pid,
        name = me.name,
        avatar = me.avatar,
        team = s.team, role = s.role, level = s.level,
        perms = permList,
        can = {
            ban = HoustonPerms.Can(src, 'ban'),
            unban = HoustonPerms.Can(src, 'unban'),
            jump = HoustonPerms.Can(src, 'jump'),
            ney = HoustonPerms.Can(src, 'ney'),
            staffmgmt = HoustonPerms.Can(src, 'staffmgmt'),
        },
        config = {
            teams = Config.Teams,
            roles = Config.Roles,
            perms = Config.Perms,
            banReasons = (function()
                local out = {}
                for k, v in pairs(Config.BanReasons) do out[#out + 1] = { key = k, label = v.label, days = v.days } end
                table.sort(out, function(a, b) return a.key < b.key end)
                return out
            end)(),
        },
    }
end)

-- online player grid
lib.callback.register('houston:menu:players', function(src)
    if not HoustonPerms.IsStaff(src) then return {} end
    local out = {}
    for psrc, me in pairs(Houston.online) do
        local s = HoustonPerms.Get(psrc)
        out[#out + 1] = {
            src = psrc,
            pid = me.pid,
            name = me.name,
            charName = me.charName,
            avatar = me.avatar,
            muted = me.muted,
            staff = s and { team = s.team, role = s.role, level = s.level } or nil,
        }
    end
    table.sort(out, function(a, b) return a.pid < b.pid end)
    return out
end)

-- deep-dive on one player (by permanent city id; works offline too)
lib.callback.register('houston:menu:player', function(src, pid)
    if not HoustonPerms.IsStaff(src) then return nil end
    pid = tonumber(pid)
    if not pid then return nil end
    local row = MySQL.single.await('SELECT * FROM houston_players WHERE id = ?', { pid })
    if not row then return nil end

    local out = {
        pid = row.id,
        name = row.name,
        charName = row.char_name,
        avatar = row.avatar_url,
        discord = row.discord,
        hours = math.floor((row.play_minutes or 0) / 60),
        minutes = (row.play_minutes or 0) % 60,
        firstSeen = row.first_seen,
        lastSeen = row.last_seen,
        online = Houston.byPid[row.id] ~= nil,
    }

    local psrc = Houston.byPid[row.id]
    if psrc then
        out.src = psrc
        out.muted = Houston.online[psrc].muted
        local ok, player = pcall(function() return exports.qbx_core:GetPlayer(psrc) end)
        if ok and player and player.PlayerData then
            out.money = { cash = player.PlayerData.money.cash or 0, bank = player.PlayerData.money.bank or 0 }
            out.citizenid = player.PlayerData.citizenid
            if player.PlayerData.gang and player.PlayerData.gang.name ~= 'none' then
                out.gang = player.PlayerData.gang.label or player.PlayerData.gang.name
            end
            if player.PlayerData.job then
                out.job = player.PlayerData.job.label
            end
        end
        local okInv, items = pcall(function() return exports.ox_inventory:GetInventoryItems(psrc) end)
        if okInv and type(items) == 'table' then
            local inv = {}
            for _, item in pairs(items) do
                if item and item.name then
                    inv[#inv + 1] = { name = item.name, label = item.label or item.name, count = item.count or 1, slot = item.slot }
                end
            end
            table.sort(inv, function(a, b) return (a.slot or 0) < (b.slot or 0) end)
            out.inventory = inv
        end
    end

    local staffRow = MySQL.single.await('SELECT * FROM houston_staff WHERE player_id = ?', { pid })
    if staffRow then
        out.staff = { team = staffRow.team, role = staffRow.role, level = staffRow.level,
            perms = staffRow.perms and json.decode(staffRow.perms) or {} }
    end

    out.warnings = MySQL.query.await([[
        SELECT w.id, w.reason, w.clip, w.created_at, p.name AS staff_name, w.staff_id
        FROM houston_warnings w LEFT JOIN houston_players p ON p.id = w.staff_id
        WHERE w.player_id = ? ORDER BY w.id DESC LIMIT 50
    ]], { pid }) or {}

    out.bans = MySQL.query.await([[
        SELECT b.id, b.reason, b.expires_at, b.active, b.created_at, p.name AS staff_name
        FROM houston_bans b LEFT JOIN houston_players p ON p.id = b.banned_by
        WHERE b.player_id = ? ORDER BY b.id DESC LIMIT 20
    ]], { pid }) or {}

    out.history = MySQL.query.await([[
        SELECT action, actor_name, details, created_at FROM houston_logs
        WHERE target_id = ? ORDER BY id DESC LIMIT 50
    ]], { pid }) or {}

    return out
end)

-- search the whole city registry (online + offline)
lib.callback.register('houston:menu:search', function(src, query)
    if not HoustonPerms.IsStaff(src) then return {} end
    if type(query) ~= 'string' or #query == 0 then return {} end
    local n = tonumber(query:gsub('^#', ''))
    local rows
    if n then
        rows = MySQL.query.await('SELECT id, name, char_name, avatar_url, play_minutes, last_seen FROM houston_players WHERE id = ? LIMIT 20', { n })
    else
        rows = MySQL.query.await([[
            SELECT id, name, char_name, avatar_url, play_minutes, last_seen FROM houston_players
            WHERE name LIKE ? OR char_name LIKE ? ORDER BY last_seen DESC LIMIT 20
        ]], { '%' .. query .. '%', '%' .. query .. '%' })
    end
    local out = {}
    for _, r in ipairs(rows or {}) do
        out[#out + 1] = {
            pid = r.id, name = r.name, charName = r.char_name, avatar = r.avatar_url,
            hours = math.floor((r.play_minutes or 0) / 60),
            online = Houston.byPid[r.id] ~= nil,
        }
    end
    return out
end)

-- one dispatcher for the simple player actions (buttons on the player card)
lib.callback.register('houston:menu:action', function(src, data)
    if type(data) ~= 'table' then return false end
    local action = data.action
    local pid = tonumber(data.pid)
    -- always address by permanent city id — never by session id, which can collide
    local idArg = pid and ('#' .. pid)

    if action == 'goto'   then HoustonCmd.TpTo(src, idArg)
    elseif action == 'bring'  then HoustonCmd.TpToMe(src, idArg)
    elseif action == 'revive' then HoustonCmd.God(src, idArg)
    elseif action == 'mute'   then HoustonCmd.Mute(src, idArg)
    elseif action == 'ney'    then HoustonCmd.Ney(src, idArg)
    elseif action == 'kick'   then HoustonCmd.Kick(src, idArg, tostring(data.reason or ''))
    elseif action == 'ban'    then HoustonCmd.BanPid(src, pid, tostring(data.reason or ''))
    elseif action == 'unban'  then HoustonCmd.Unban(src, pid)
    elseif action == 'warn'   then return HoustonCmd.Warn(src, pid, tostring(data.reason or ''), data.clip and tostring(data.clip) or nil)
    else return false end
    return true
end)

-- take an item out of an online player's pockets
lib.callback.register('houston:menu:removeItem', function(src, data)
    if not HoustonPerms.IsStaff(src) then return false end
    local pid = tonumber(data and data.pid)
    local targetSrc = pid and Houston.byPid[pid]
    if not targetSrc then return false, 'Player is not online.' end
    local name = tostring(data.name or '')
    local count = math.max(1, tonumber(data.count) or 1)
    local ok, removed = pcall(function()
        return exports.ox_inventory:RemoveItem(targetSrc, name, count, nil, tonumber(data.slot))
    end)
    if ok and removed then
        local t = Houston.online[targetSrc]
        Houston.AuditPid(src, 'removeitem', pid, t and t.name, { item = name, count = count })
        HoustonDiscord.Log('commands', '🎒 Item removed',
            ('**%s** removed **%dx %s** from **%s** [#%d]'):format(
                Houston.online[src] and Houston.online[src].name or '?', count, name, t and t.name or '?', pid),
            HoustonDiscord.Colors.grey)
        return true
    end
    return false, 'Could not remove that item.'
end)

-- ── staff management (Owner only) ──
lib.callback.register('houston:menu:staffList', function(src)
    if not HoustonPerms.IsStaff(src) then return {} end
    local rows = MySQL.query.await([[
        SELECT s.*, p.name, p.char_name, p.avatar_url FROM houston_staff s
        JOIN houston_players p ON p.id = s.player_id ORDER BY s.level, p.name
    ]]) or {}
    local out = {}
    for _, r in ipairs(rows) do
        out[#out + 1] = {
            pid = r.player_id, name = r.name, charName = r.char_name, avatar = r.avatar_url,
            team = r.team, role = r.role, level = r.level,
            perms = r.perms and json.decode(r.perms) or {},
            online = Houston.byPid[r.player_id] ~= nil,
        }
    end
    return out
end)

lib.callback.register('houston:menu:staffSet', function(src, data)
    if not HoustonPerms.Can(src, 'staffmgmt') then return false, 'Owner only.' end
    local pid = tonumber(data and data.pid)
    if not pid then return false, 'Bad player id.' end
    local exists = MySQL.scalar.await('SELECT id FROM houston_players WHERE id = ?', { pid })
    if not exists then return false, ('No player with city ID #%d.'):format(pid) end
    local me = Houston.online[src]
    HoustonPerms.SetStaff(pid, tostring(data.team or 'Tickets'), tostring(data.role or 'Member'),
        tonumber(data.level) or 4, data.perms or {}, me and me.pid)
    local pname = MySQL.scalar.await('SELECT name FROM houston_players WHERE id = ?', { pid })
    Houston.AuditPid(src, 'staffset', pid, pname, { team = data.team, role = data.role, level = data.level, perms = data.perms })
    HoustonDiscord.Log('staff', '🛡️ Staff updated',
        ('**%s** [#%d] → team **%s**, role **%s**, Admin %s'):format(pname or '?', pid, data.team, data.role, data.level),
        HoustonDiscord.Colors.purple)
    return true
end)

lib.callback.register('houston:menu:staffRemove', function(src, pid)
    if not HoustonPerms.Can(src, 'staffmgmt') then return false end
    pid = tonumber(pid)
    if not pid then return false end
    local pname = MySQL.scalar.await('SELECT name FROM houston_players WHERE id = ?', { pid })
    HoustonPerms.RemoveStaff(pid)
    Houston.AuditPid(src, 'staffremove', pid, pname)
    HoustonDiscord.Log('staff', '🛡️ Staff removed',
        ('**%s** [#%d] is no longer staff'):format(pname or '?', pid), HoustonDiscord.Colors.purple)
    return true
end)

-- ── bans board ──
lib.callback.register('houston:menu:bans', function(src)
    if not HoustonPerms.IsStaff(src) then return {} end
    return MySQL.query.await([[
        SELECT b.id, b.player_id AS pid, b.reason, b.expires_at, b.created_at,
               p.name, p.avatar_url AS avatar, s.name AS staff_name
        FROM houston_bans b
        LEFT JOIN houston_players p ON p.id = b.player_id
        LEFT JOIN houston_players s ON s.id = b.banned_by
        WHERE b.active = 1 ORDER BY b.id DESC LIMIT 200
    ]]) or {}
end)

-- ── recent activity feed ──
lib.callback.register('houston:menu:logs', function(src)
    if not HoustonPerms.IsStaff(src) then return {} end
    return MySQL.query.await('SELECT actor_name, action, target_name, target_id, details, created_at FROM houston_logs ORDER BY id DESC LIMIT 100') or {}
end)
