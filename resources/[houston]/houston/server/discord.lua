-- ═══════════════════════════════════════════════════════════════════
-- Houston ▸ Discord — the server talks to Discord DIRECTLY (no bot
-- process, no Railway). One bot token, invited to the logs guild with
-- Manage Channels; Houston creates its log channels itself on boot.
-- ═══════════════════════════════════════════════════════════════════

HoustonDiscord = {}

local TOKEN = GetConvar('houston:discordToken', '')
local GUILD = GetConvar('houston:logGuild', '1541632678330245170')
local API   = 'https://discord.com/api/v10'

local channelIds = {}   -- name -> id, resolved at boot
local ready = false

local COLORS = {
    red    = 15548997,  -- bans / kicks
    orange = 15105570,  -- warnings
    blue   = 3447003,   -- unbans / info
    green  = 5763719,   -- connections
    purple = 10181046,  -- staff changes
    grey   = 9807270,   -- commands / chat
}
HoustonDiscord.Colors = COLORS

-- ── tiny sequential request queue (keeps us far from rate limits) ──
local queue = {}
local pumping = false

local function request(method, path, body, cb)
    queue[#queue + 1] = { method = method, path = path, body = body, cb = cb }
    if pumping then return end
    pumping = true
    CreateThread(function()
        while #queue > 0 do
            local job = table.remove(queue, 1)
            local done = promise.new()
            PerformHttpRequest(API .. job.path, function(status, text)
                if job.cb then
                    local ok, data = pcall(json.decode, text or '')
                    job.cb(status, ok and data or nil)
                end
                done:resolve(true)
            end, job.method, job.body and json.encode(job.body) or '', {
                ['Authorization'] = 'Bot ' .. TOKEN,
                ['Content-Type'] = 'application/json',
            })
            Citizen.Await(done)
            Wait(350)
        end
        pumping = false
    end)
end

-- ── boot: find or create every log channel in the guild ──
local function provisionChannels()
    request('GET', ('/guilds/%s/channels'):format(GUILD), nil, function(status, chans)
        if status ~= 200 or type(chans) ~= 'table' then
            print(('^3[houston] Discord logging OFF — bot cannot see guild %s (HTTP %s). Invite the bot to the logs server and restart.^0'):format(GUILD, status))
            return
        end
        local byName = {}
        for _, c in ipairs(chans) do byName[c.name] = c.id end
        local wanted = {}
        for _, name in pairs(Config.LogChannels) do wanted[name] = true end
        for name in pairs(wanted) do
            if byName[name] then
                channelIds[name] = byName[name]
            else
                request('POST', ('/guilds/%s/channels'):format(GUILD), { name = name, type = 0 }, function(s2, made)
                    if s2 == 201 and made then
                        channelIds[name] = made.id
                        print(('^2[houston] created log channel #%s^0'):format(name))
                    else
                        print(('^3[houston] could not create #%s (HTTP %s) — give the bot Manage Channels^0'):format(name, s2))
                    end
                end)
            end
        end
        ready = true
        print('^2[houston] Discord logging connected^0')
    end)
end

if TOKEN ~= '' then
    CreateThread(function()
        Wait(2000)
        provisionChannels()
    end)
else
    print('^3[houston] no houston:discordToken set — Discord logging disabled (game still works fine)^0')
end

-- ── public: send an embed to a category channel ──
---@param category string key of Config.LogChannels (bans/kicks/warnings/commands/connections/staff/chat)
---@param title string
---@param description string
---@param color? number
---@param fields? table[]
function HoustonDiscord.Log(category, title, description, color, fields)
    if TOKEN == '' then return end
    local chanName = Config.LogChannels[category]
    if not chanName then return end
    CreateThread(function()
        -- channels may still be provisioning right after boot
        local tries = 0
        while not channelIds[chanName] and tries < 20 do Wait(1000) tries += 1 end
        local id = channelIds[chanName]
        if not id then return end
        request('POST', ('/channels/%s/messages'):format(id), {
            embeds = { {
                title = title,
                description = description,
                color = color or COLORS.grey,
                fields = fields,
                timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
                footer = { text = 'Houston' },
            } },
        })
    end)
end

-- plain text (used for sky-chat mirroring)
function HoustonDiscord.Text(category, content)
    if TOKEN == '' then return end
    local chanName = Config.LogChannels[category]
    if not chanName or not channelIds[chanName] then return end
    request('POST', ('/channels/%s/messages'):format(channelIds[chanName]), {
        content = content,
        allowed_mentions = { parse = {} },
    })
end

-- ── avatars: look a user up once, hand back a CDN url ──
---@param discordId string numeric id
---@param cb fun(url: string|nil)
function HoustonDiscord.FetchAvatar(discordId, cb)
    if TOKEN == '' or not discordId then cb(nil) return end
    request('GET', ('/users/%s'):format(discordId), nil, function(status, user)
        if status == 200 and user and user.avatar then
            cb(('https://cdn.discordapp.com/avatars/%s/%s.png?size=64'):format(discordId, user.avatar))
        else
            cb(nil)
        end
    end)
end
