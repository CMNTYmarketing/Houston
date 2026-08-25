fx_version 'cerulean'
game 'gta5'

name 'houston'
description 'Houston — Liberty admin system: glass admin menu, sky chat, notifications, permanent city IDs, Discord logging'
author 'Gusto / Liberty99'
version '1.0.0'

lua54 'yes'

ui_page 'html/index.html'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/discord.lua',
    'server/main.lua',
    'server/perms.lua',
    'server/chat.lua',
    'server/commands.lua',
    'server/menu.lua',
}

client_scripts {
    'client/main.lua',
    'client/actions.lua',
    'client/chat.lua',
}

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ox_inventory',
    'qbx_medical',
}
