-- ═══════════════════════════════════════════════════════════════════
-- Houston ▸ perms — who is staff, what they can do.
--   • level 1 is the Owner, matched by identifier, always everything
--   • level 2 adds /jump /ney /unban + tp-immunity
--   • level 3 adds /ban
--   • level 4 gets only the ticked base perms
--   • every staff member gets hgrab
-- The DB row is the truth; this file only caches it.
-- ═══════════════════════════════════════════════════════════════════

HoustonPerms = {}

local staffCache = {}   -- pid -> { team, role, level, perms = {k=true} }

local VALID_PERMS = {}
for _, p in ipairs(Config.Perms) do VALID_PERMS[p.key] = true end

local function loadStaffRow(pid)
    local row = MySQL.single.await('SELECT * FROM houston_staff WHERE player_id = ?', { pid })
    if not row then staffCache[pid] = nil return nil end
    local perms = {}
    if row.perms then
        local ok, decoded = pcall(json.decode, row.perms)
        if ok and type(decoded) == 'table' then
            for _, k in ipairs(decoded) do if VALID_PERMS[k] then perms[k] = true end end
        end
    end
    staffCache[pid] = { team = row.team, role = row.role, level = row.level, perms = perms }
    return staffCache[pid]
end

function HoustonPerms.Invalidate(pid) staffCache[pid] = nil end

-- ── is this src the Owner (by identifier, not by DB)? ──
function HoustonPerms.IsOwner(src)
    local me = Houston.online[src]
    if not me then return false end
    if me.discord and ('discord:' .. me.discord) == Config.Owner.discord then return true end
    if me.steam and me.steam == Config.Owner.steam then return true end
    return false
end

-- ── the staff record for an online player (owner is always level 1) ──
---@return table|nil staff { team, role, level, perms }
function HoustonPerms.Get(src)
    local me = Houston.online[src]
    if not me then return nil end
    local row = staffCache[me.pid]
    if row == nil then row = loadStaffRow(me.pid) end
    if HoustonPerms.IsOwner(src) then
        return {
            team = row and row.team or 'Anti-Chaos',
            role = row and row.role or 'Director',
            level = 1,
            perms = setmetatable({}, { __index = function() return true end }),
            owner = true,
        }
    end
    if not row then return nil end
    if row.level == 1 then row.level = 2 end -- level 1 can never come from the DB
    return row
end

function HoustonPerms.IsStaff(src)
    return HoustonPerms.Get(src) ~= nil
end

-- ── the one gate every action goes through ──
-- perm may be a base perm key, or 'ban' / 'unban' / 'jump' / 'ney' / 'hgrab' / 'staffmgmt'
function HoustonPerms.Can(src, perm)
    local s = HoustonPerms.Get(src)
    if not s then return false end
    if s.level == 1 then return true end
    if perm == 'staffmgmt' then return false end             -- owner only
    if perm == 'hgrab' then return true end                  -- all staff
    if perm == 'ban' then return s.level <= 3 end
    if perm == 'unban' or perm == 'jump' or perm == 'ney' then return s.level <= 2 end
    return s.perms[perm] == true
end

-- targets at level <= 2 cannot be dragged around; the Owner can pull anyone
function HoustonPerms.CanTpToMe(actorSrc, targetSrc)
    local actor = HoustonPerms.Get(actorSrc)
    if not actor then return false end
    if actor.level == 1 then return true end
    local target = HoustonPerms.Get(targetSrc)
    if target and target.level <= 2 then return false end
    return true
end

-- ── staff CRUD (Owner only — enforced again at the callback layer) ──
function HoustonPerms.SetStaff(pid, team, role, level, permList, addedByPid)
    level = math.max(2, math.min(4, tonumber(level) or 4))
    local clean = {}
    for _, k in ipairs(permList or {}) do
        if VALID_PERMS[k] then clean[#clean + 1] = k end
    end
    MySQL.query.await([[
        INSERT INTO houston_staff (player_id, team, role, level, perms, added_by)
        VALUES (?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE team = VALUES(team), role = VALUES(role),
            level = VALUES(level), perms = VALUES(perms)
    ]], { pid, team, role, level, json.encode(clean), addedByPid })
    staffCache[pid] = nil
    local src = Houston.byPid[pid]
    if src then TriggerClientEvent('houston:selfChanged', src) end
end

function HoustonPerms.RemoveStaff(pid)
    MySQL.query.await('DELETE FROM houston_staff WHERE player_id = ?', { pid })
    staffCache[pid] = nil
    local src = Houston.byPid[pid]
    if src then TriggerClientEvent('houston:selfChanged', src) end
end

-- ── bootstrap: make sure the Owner has a staff row the first time they join ──
AddEventHandler('playerJoining', function()
    local src = source
    CreateThread(function()
        Wait(2000)
        local me = Houston.online[src]
        if me and HoustonPerms.IsOwner(src) then
            local existing = MySQL.scalar.await('SELECT player_id FROM houston_staff WHERE player_id = ?', { me.pid })
            if not existing then
                local all = {}
                for _, p in ipairs(Config.Perms) do all[#all + 1] = p.key end
                MySQL.insert.await('INSERT INTO houston_staff (player_id, team, role, level, perms) VALUES (?, ?, ?, 1, ?)',
                    { me.pid, 'Anti-Chaos', 'Director', json.encode(all) })
                print(('^2[houston] Owner bootstrapped as staff (city id #%d)^0'):format(me.pid))
            end
        end
    end)
end)
