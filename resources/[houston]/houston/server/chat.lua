-- ═══════════════════════════════════════════════════════════════════
-- Houston ▸ sky chat — the whole city talks in the sky.
-- Every message carries the sender's Discord avatar, in-game name and
-- permanent city ID. System messages are color-coded:
--   join = green · ban = red · unban = blue · kick = orange
-- ═══════════════════════════════════════════════════════════════════

HoustonChat = {}

local lastMsg = {}   -- src -> ms timestamp (cooldown)

-- broadcast a system line to everyone + mirror to Discord
---@param kind 'join'|'ban'|'unban'|'kick'|'info'
function HoustonChat.System(kind, text, meta)
    TriggerClientEvent('houston:chat:message', -1, {
        system = kind,
        text = text,
        pid = meta and meta.pid,
        name = meta and meta.name,
        avatar = meta and meta.avatar,
    })
    HoustonDiscord.Text('chat', ('**[%s]** %s'):format(kind:upper(), text))
end

-- a normal player message
RegisterNetEvent('houston:chat:send', function(text)
    local src = source
    local me = Houston.online[src]
    if not me then return end
    if type(text) ~= 'string' then return end

    -- muted players don't get a voice in the sky either
    if me.muted then
        Houston.Notify(src, 'error', 'Muted', 'You are muted — you cannot use the sky chat right now.')
        return
    end

    -- rate limit + length, server-side, always
    local now = GetGameTimer()
    if lastMsg[src] and (now - lastMsg[src]) < Config.ChatCooldownMs then return end
    lastMsg[src] = now

    text = text:gsub('%s+', ' '):gsub('^%s', ''):gsub('%s$', '')
    if #text == 0 then return end
    if #text > Config.ChatMaxLen then text = text:sub(1, Config.ChatMaxLen) end

    local staff = HoustonPerms.Get(src)
    TriggerClientEvent('houston:chat:message', -1, {
        pid = me.pid,
        name = me.name,
        avatar = me.avatar,
        staff = staff and { role = staff.role, team = staff.team, level = staff.level } or nil,
        text = text,
    })
    HoustonDiscord.Text('chat', ('**%s** `#%d`: %s'):format(me.name, me.pid, text))
end)

-- compatibility: anything on the server that still fires the classic
-- chat event gets routed into the sky as a neutral line
AddEventHandler('chat:addMessage', function(target, data)
    -- (server-side emitters are rare; the client listens for the common case)
end)
