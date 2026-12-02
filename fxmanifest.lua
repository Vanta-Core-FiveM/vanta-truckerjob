fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'vanta-truckerjob'
author 'Vanta Core (based on qb-truckerjob by Kakarot)'
description 'Trucker job for Vanta Core: deliveries, the truck and the distance-based pay are all decided by the server'
version '2.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-truckerjob'

-- Resources that depend on qb-truckerjob keep working.
provide 'qb-truckerjob'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'locales/*.lua',
    'config.lua',
}

-- No PolyZone, qb-menu or progressbar needed: lib/ has the progress bar and the menu.
client_scripts {
    'lib/client.lua',
    'client/main.lua',
}

server_script 'server/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/job.css',
    'html/app.js',
}

dependency 'vanta-core'
