fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'XS-Racing'
author 'XyraL'
description 'Street and official racing for Qbox and QBCore. Tracks you build in game, sprint, circuit and drag races, buy-ins, ranked seasons and crews.'
version '1.0.0'

dependencies {
    'ox_lib',
    'oxmysql',
}

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'locales/en.lua',
    'shared/locale.lua',
    'shared/util.lua',
    'shared/track.lua',
    'shared/rules.lua',
}

client_scripts {
    'bridge/framework.lua',
    'bridge/keys.lua',
    'bridge/dispatch.lua',
    'bridge/phone.lua',
    'client/ui.lua',
    'client/vehicle.lua',
    'client/hud.lua',
    'client/props.lua',
    'client/placement.lua',
    'client/race.lua',
    'client/drag.lua',
    'client/builder.lua',
    'client/main.lua',
    'client/profile.lua',
    'client/phone.lua',
    'client/hub.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'bridge/framework.lua',
    'bridge/inventory.lua',
    'bridge/keys.lua',
    'bridge/dispatch.lua',
    'bridge/phone.lua',
    'server/db.lua',
    'server/access.lua',
    'server/racers.lua',
    'server/profiles.lua',
    'server/crews.lua',
    'server/seasons.lua',
    'server/tracks.lua',
    'server/discover.lua',
    'server/ladder.lua',
    'server/races.lua',
    'server/drag.lua',
    'server/official.lua',
    'server/tournaments.lua',
    'server/police.lua',
    'server/admin.lua',
    'server/hub.lua',
    'server/main.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/css/*.css',
    'html/js/*.js',
    'html/fonts/*.woff2',
    'html/fonts/*.txt',
    'html/vendor/leaflet/LICENSE.txt',
    'html/vendor/leaflet/leaflet.js',
    'html/vendor/leaflet/leaflet.css',
    'html/vendor/leaflet/images/*.png',
    'html/assets/*.webp',
    'html/assets/maps/tiles/*.webp',
    'html/hub/*.html',
    'html/hub/*.css',
    'html/hub/*.js',
    'html/hub/*.png',
}
