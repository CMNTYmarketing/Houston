-- ═══════════════════════════════════════════════════════════════════
-- Houston ▸ main — permanent city IDs, ban gate at the door,
-- playtime, and the online-player cache every other file leans on.
-- ═══════════════════════════════════════════════════════════════════

Houston = {
    online = {},   -- src -> { pid, name, charName, avatar, discord, license, steam, muted }
    byPid  = {},   -- pid -> src (online only)
}

-- ── schema: created automatically; HOUSTON.sql exists for HeidiSQL too ──
local SCHEMA = {
    [[CREATE TABLE IF NOT EXISTS houston_players (
        id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
        license VARCHAR(64) NOT NULL UNIQUE,
        discord VARCHAR(32) DEFAULT NULL,
        steam VARCHAR(32) DEFAULT NULL,
        name VARCHAR(64) DEFAULT NULL,
        char_name VARCHAR(64) DEFAULT NULL,
        avatar_url VARCHAR(255) DEFAULT NULL,
        play_minutes INT NOT NULL DEFAULT 0,
        first_seen TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
        last_seen TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        KEY idx_discord (discord),
        KEY idx_name (name)
    ) AUTO_INCREMENT=100 CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS houston_staff (
        player_id INT NOT NULL PRIMARY KEY,
        team VARCHAR(32) NOT NULL DEFAULT 'Tickets',
        role VARCHAR(32) NOT NULL DEFAULT 'Member',
        level TINYINT NOT NULL DEFAULT 4,
        perms TEXT,
        added_by INT DEFAULT NULL,
        updated_at TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
    ) CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS houston_warnings (
        id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
        player_id INT NOT NULL,
        staff_id INT NOT NULL,
        reason TEXT NOT NULL,
        clip VARCHAR(255) DEFAULT NULL,
        created_at TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
        KEY idx_player (player_id)
    ) CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS houston_bans (
        id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
        player_id INT NOT NULL,
        license VARCHAR(64) DEFAULT NULL,
        discord VARCHAR(32) DEFAULT NULL,
        steam VARCHAR(32) DEFAULT NULL,
        reason VARCHAR(32) NOT NULL,
        detail TEXT,
        expires_at DATETIME DEFAULT NULL,
        banned_by INT DEFAULT NULL,
        active TINYINT NOT NULL DEFAULT 1,
        unbanned_by INT DEFAULT NULL,
        unbanned_at DATETIME DEFAULT NULL,
        created_at TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
        KEY idx_player (player_id),
        KEY idx_active (active)
    ) CHARSET=utf8mb4]],
    [[CREATE TABLE IF NOT EXISTS houston_logs (
        id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
        actor_id INT DEFAULT NULL,
        actor_name VARCHAR(64) DEFAULT NULL,
        action VARCHAR(32) NOT NULL,
        target_id INT DEFAULT NULL,
        target_name VARCHAR(64) DEFAULT NULL,
        details TEXT,
        created_at TIMESTAMP NULL DEFAULT CURRENT_TIMESTAMP,
        KEY idx_actor (actor_id),
        KEY idx_target (target_id),
        KEY idx_action (action)
    ) CHARSET=utf8mb4]],
}

CreateThread(function()
    for _, q in ipairs(SCHEMA) do
        MySQL.query.await(q)
    end
    print('^2[houston] database ready^0')
end)

-- ── identifier helpers ──
local function identsOf(src)
    local out = {}
    for _, id in ipairs(GetPlayerIdentifiers(src)) do
        local kind = id:match('^([^:]+):')
        if kind then out[kind] = id end
    end
    return out
end
Houston.IdentsOf = identsOf

-- ── the ban gate — runs while the player is still on the loading screen ──
AddEventHandler('playerConnecting', function(name, _, deferrals)
    local src = source
    deferrals.defer()
    Wait(0)
    local ids = identsOf(src)
    if not ids.license then
        deferrals.done('Houston: no license identifier found. Restart FiveM and try again.')
        return
    end
    deferrals.update('Houston is checking your city record...')

    local discordNum = ids.discord and ids.discord:gsub('discord:', '') or nil
    local rows = MySQL.query.await([[
        SELECT b.*, p.name AS pname FROM houston_bans b
        LEFT JOIN houston_players p ON p.id = b.player_id
        WHERE b.active = 1 AND (b.license = ? OR (b.discord IS NOT NULL AND b.discord = ?) OR (b.steam IS NOT NULL AND b.steam = ?))
    ]], { ids.license, discordNum or '', ids.steam or '' })

    for _, ban in ipairs(rows or {}) do
        if ban.expires_at then
            local exp = MySQL.scalar.await('SELECT IF(? > NOW(), TIMESTAMPDIFF(HOUR, NOW(), ?), NULL)', { ban.expires_at, ban.expires_at })
            if exp then
                deferrals.done(('⛔ You are banned from this city.\nReason: %s\nTime left: about %s hour(s).'):format(
                    (Config.BanReasons[ban.reason] and Config.BanReasons[ban.reason].label) or ban.reason, exp))
                return
            else
                MySQL.update('UPDATE houston_bans SET active = 0 WHERE id = ?', { ban.id })
            end
        else
            deferrals.done(('⛔ You are permanently banned from this city.\nReason: %s'):format(
                (Config.BanReasons[ban.reason] and Config.BanReasons[ban.reason].label) or ban.reason))
            return
        end
    end

    -- upsert the permanent city record
    deferrals.update('Houston is stamping your city ID...')
    local pid = MySQL.scalar.await('SELECT id FROM houston_players WHERE license = ?', { ids.license })
    if not pid then
        pid = MySQL.insert.await(
            'INSERT INTO houston_players (license, discord, steam, name) VALUES (?, ?, ?, ?)',
            { ids.license, discordNum, ids.steam, name })
    else
        MySQL.update('UPDATE houston_players SET discord = ?, steam = ?, name = ? WHERE id = ?',
            { discordNum, ids.steam, name, pid })
    end
    deferrals.done()
end)

-- ── player fully in ──
AddEventHandler('playerJoining', function()
    local src = source
    local ids = identsOf(src)
    if not ids.license then return end
    local row = MySQL.single.await('SELECT id, avatar_url, play_minutes, first_seen = last_seen AS fresh FROM houston_players WHERE license = ?', { ids.license })
    if not row then return end
    local discordNum = ids.discord and ids.discord:gsub('discord:', '') or nil
    Houston.online[src] = {
        pid = row.id,
        name = GetPlayerName(src) or 'Unknown',
        charName = nil,
        avatar = row.avatar_url,
        discord = discordNum,
        license = ids.license,
        steam = ids.steam,
        muted = false,
        minutes = row.play_minutes or 0,
    }
    Houston.byPid[row.id] = src

    -- refresh the Discord avatar in the background
    if discordNum then
        HoustonDiscord.FetchAvatar(discordNum, function(url)
            if url and Houston.online[src] then
                Houston.online[src].avatar = url
                MySQL.update('UPDATE houston_players SET avatar_url = ? WHERE id = ?', { url, row.id })
            end
        end)
    end

    HoustonChat.System('join', ('🟢 %s flew into the city — welcome!'):format(GetPlayerName(src)), {
        pid = row.id, name = GetPlayerName(src), avatar = row.avatar_url,
    })
    HoustonDiscord.Log('connections', '🟢 Player joined',
        ('**%s** [#%d] flew in'):format(GetPlayerName(src), row.id), HoustonDiscord.Colors.green)
end)

-- character finished loading → we get the RP name
RegisterNetEvent('QBCore:Server:OnPlayerLoaded', function()
    local src = source
    local me = Houston.online[src]
    if not me then return end
    local ok, player = pcall(function() return exports.qbx_core:GetPlayer(src) end)
    if ok and player and player.PlayerData and player.PlayerData.charinfo then
        me.charName = ('%s %s'):format(player.PlayerData.charinfo.firstname or '', player.PlayerData.charinfo.lastname or '')
        MySQL.update('UPDATE houston_players SET char_name = ? WHERE id = ?', { me.charName, me.pid })
    end
end)

AddEventHandler('playerDropped', function(reason)
    local src = source
    local me = Houston.online[src]
    if not me then return end
    HoustonDiscord.Log('connections', '⚪ Player left',
        ('**%s** [#%d] left (%s)'):format(me.name, me.pid, reason or 'unknown'), HoustonDiscord.Colors.grey)
    Houston.byPid[me.pid] = nil
    Houston.online[src] = nil
end)

-- ── playtime: +1 minute per connected player, batched write ──
CreateThread(function()
    while true do
        Wait(60000)
        local pids = {}
        for _, me in pairs(Houston.online) do
            me.minutes = (me.minutes or 0) + 1
            pids[#pids + 1] = me.pid
        end
        if #pids > 0 then
            MySQL.update('UPDATE houston_players SET play_minutes = play_minutes + 1 WHERE id IN (' .. table.concat(pids, ',') .. ')')
        end
    end
end)

-- ── shared helpers ──
function Houston.Audit(actor, action, target, details)
    local a = actor and Houston.online[actor] or nil
    local t = target and Houston.online[target] or nil
    MySQL.insert('INSERT INTO houston_logs (actor_id, actor_name, action, target_id, target_name, details) VALUES (?, ?, ?, ?, ?, ?)', {
        a and a.pid, a and a.name, action, t and t.pid, t and t.name,
        details and json.encode(details) or nil,
    })
end

-- audit with an already-known target pid (offline targets)
function Houston.AuditPid(actor, action, targetPid, targetName, details)
    local a = actor and Houston.online[actor] or nil
    MySQL.insert('INSERT INTO houston_logs (actor_id, actor_name, action, target_id, target_name, details) VALUES (?, ?, ?, ?, ?, ?)', {
        a and a.pid, a and a.name, action, targetPid, targetName,
        details and json.encode(details) or nil,
    })
end

function Houston.Notify(src, kind, title, message)
    TriggerClientEvent('houston:notify', src, { kind = kind, title = title, message = message })
end

-- resolve "#id or server id or name piece" typed by staff → online src
function Houston.FindOnline(query)
    if not query then return nil end
    local q = tostring(query):gsub('^#', '')
    local n = tonumber(q)
    if n then
        if Houston.byPid[n] then return Houston.byPid[n] end
        if Houston.online[n] then return n end
    end
    q = q:lower()
    for src, me in pairs(Houston.online) do
        if me.name:lower():find(q, 1, true) or (me.charName or ''):lower():find(q, 1, true) then
            return src
        end
    end
    return nil
end

-- /id — everyone can check their own city ID
RegisterCommand('id', function(source)
    if source == 0 then return end
    local me = Houston.online[source]
    if me then
        Houston.Notify(source, 'info', 'Your City ID', ('You are #%d — this ID is yours for life.'):format(me.pid))
    end
end, false)

exports('GetCityId', function(src) return Houston.online[src] and Houston.online[src].pid end)
