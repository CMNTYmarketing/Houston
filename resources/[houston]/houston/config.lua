Config = {}

-- ═══════════════════════════════════════════════════════════════════
-- THE OWNER — Admin 1, always. Matched by identifier; nobody else can
-- ever hold level 1, and nothing in the menu can take it away.
-- ═══════════════════════════════════════════════════════════════════
Config.Owner = {
    steam   = 'steam:11000016810dfbe',        -- 76561199706202046
    discord = 'discord:1150612465776869477',
}

-- Staff teams (labels shown in the menu; stored as-is in the DB)
Config.Teams = { 'Tickets', 'Gangs', 'Legal', 'Entertainment', 'Anti-Chaos' }

-- Staff roles (labels only — power comes from the admin LEVEL + perm toggles)
Config.Roles = { 'Member', 'Lead', 'ADM', 'Manager', 'Director' }

-- Admin levels. LOWER number = MORE power.
--   1 = Owner only (everything, staff management, untouchable)
--   2 = everything + /jump /ney /unban, cannot be tptome'd
--   3 = base perms + /ban
--   4 = base perms only (whatever boxes are ticked)
Config.Levels = {
    [1] = 'Admin 1 — Owner',
    [2] = 'Admin 2',
    [3] = 'Admin 3',
    [4] = 'Admin 4',
}

-- The base permissions — each is a checkbox in the staff editor.
-- 'hgrab' is granted to every staff member automatically.
Config.Perms = {
    { key = 'noclip',       label = 'No Clip',            cmd = '/nc',       icon = '🚀' },
    { key = 'deletevehicle',label = 'Delete Vehicle',     cmd = '/dv',       icon = '🚗' },
    { key = 'walls',        label = 'Walls (player ESP)', cmd = '/wall',     icon = '👁️' },
    { key = 'god',          label = 'God / Revive',       cmd = '/god',      icon = '💚' },
    { key = 'tpto',         label = 'Teleport To',        cmd = '/tpto',     icon = '🎯' },
    { key = 'tptome',       label = 'Teleport To Me',     cmd = '/tptome',   icon = '🧲' },
    { key = 'godarea',      label = 'God Area',           cmd = '/godarea',  icon = '🌐' },
    { key = 'deletearea',   label = 'Delete Area (cars)', cmd = '/dvarea',   icon = '🧹' },
    { key = 'mute',         label = 'Mute',               cmd = '/mute',     icon = '🔇' },
    { key = 'deleteobject', label = 'Delete Objects',     cmd = '/dvo',      icon = '🪓' },
    { key = 'tpway',        label = 'TP to Waypoint',     cmd = '/tpway',    icon = '📍' },
    { key = 'kick',         label = 'Kick',               cmd = '/kick',     icon = '👢' },
}

-- Ban reasons. 'whitelist' is the only temp ban (7 days) — the rest are forever.
Config.BanReasons = {
    hacker    = { label = 'Hacker',            days = 0 },
    culture   = { label = 'Bad Culture',       days = 0 },
    crashout  = { label = 'Crashout',          days = 0 },
    whitelist = { label = 'Whitelist Removed', days = 7 },
}

-- ═══════════════════════════════════════════════════════════════════
-- Discord logging — token + guild live in houston.cfg (convars), never here.
-- Channels are created automatically in the logs guild if missing.
-- ═══════════════════════════════════════════════════════════════════
Config.LogChannels = {
    bans        = 'houston-bans',
    kicks       = 'houston-kicks',
    warnings    = 'houston-warnings',
    commands    = 'houston-commands',
    connections = 'houston-connections',
    staff       = 'houston-staff-changes',
    chat        = 'houston-sky-chat',
}

-- ═══════════════════════════════════════════════════════════════════
-- Tuning
-- ═══════════════════════════════════════════════════════════════════
Config.FeetToMeters   = 0.3048
Config.MaxAreaFeet    = 5000      -- cap for /godarea and /dvarea
Config.DvoRadiusFeet  = 20        -- fixed radius for /dvo
Config.GrabDistance   = 3.0       -- meters, H-grab reach
Config.KickMarkMins   = 5         -- minutes the floating kick text stays up
Config.ChatMaxLen     = 200
Config.ChatCooldownMs = 1500

-- Objects /dvo must NEVER delete (props legit resources spawn)
Config.DvoWhitelist = {
    `prop_med_bag_01b`,   -- ox_inventory drops
}
