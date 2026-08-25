-- ═══════════════════════════════════════════════════════════════════
-- Houston ▸ client chat — the sky chat. T to talk, everyone welcome.
-- Also catches the classic chat:addMessage event so every other
-- resource's messages still land in the sky.
-- ═══════════════════════════════════════════════════════════════════

local focused = false

RegisterCommand('houstonchat', function()
    if focused or Houston_IsMenuOpen() then return end
    focused = true
    Houston_SetChatFocused(true)
    SetNuiFocus(true, true)
    SendNUIMessage({ type = 'chat:focus' })
end, false)
RegisterKeyMapping('houstonchat', 'Houston — talk in the sky chat', 'keyboard', 'T')

RegisterNUICallback('chatSend', function(data, cb)
    if type(data) == 'table' and type(data.text) == 'string' and data.text ~= '' then
        if data.text:sub(1, 1) == '/' then
            -- typed a command in chat — run it like the F8-less legends they are
            ExecuteCommand(data.text:sub(2))
        else
            TriggerServerEvent('houston:chat:send', data.text)
        end
    end
    cb({})
end)

RegisterNUICallback('chatClose', function(_, cb)
    focused = false
    Houston_SetChatFocused(false)
    if not Houston_IsMenuOpen() then SetNuiFocus(false, false) end
    cb({})
end)

RegisterNetEvent('houston:chat:message', function(msg)
    SendNUIMessage({ type = 'chat:message', payload = msg })
end)

-- classic-chat compatibility: qbx_core and friends still fire this
RegisterNetEvent('chat:addMessage', function(data)
    if type(data) ~= 'table' then return end
    local text
    if data.args then
        if #data.args >= 2 then
            text = ('%s: %s'):format(tostring(data.args[1]), tostring(data.args[2]))
        else
            text = tostring(data.args[1] or '')
        end
    elseif data.message then
        text = tostring(data.message)
    end
    if not text or text == '' then return end
    text = text:gsub('%^%d', '') -- strip color codes
    SendNUIMessage({ type = 'chat:message', payload = { system = 'info', text = text } })
end)
