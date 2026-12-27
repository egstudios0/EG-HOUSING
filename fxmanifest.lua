fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'eg-housing'
author 'EG'
description 'EG-HOUSING. Real estate for Qbox, QBCore and ESX: build homes in game, buy, rent, furnish and pay for them'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'bridge/init.lua',              -- finds the framework, the inventory, the target and the garage
}

client_scripts {
    'bridge/framework/qb_client.lua',
    'bridge/framework/esx_client.lua',
    'bridge/client.lua',
    'bridge/target.lua',
    'bridge/inventory_client.lua',
    'bridge/garage_client.lua',
    'bridge/music.lua',
    'client/main.lua',
    'client/inside.lua',
    'client/useful.lua',
    'client/finish.lua',
    'client/living.lua',
    'client/yard.lua',
    'client/place.lua',
    'client/security.lua',
    'client/life.lua',
    'client/outside.lua',
    'client/view.lua',
    'client/builder.lua',
    'client/menu.lua',
    'client/photo.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'bridge/framework/qb_server.lua',
    'bridge/framework/esx_server.lua',
    'bridge/server.lua',
    'bridge/inventory_server.lua',
    'bridge/garage_server.lua',
    'server/main.lua',
    'server/access.lua',
    'server/agent.lua',
    'server/deals.lua',
    'server/bills.lua',
    'server/items.lua',
    'server/living.lua',
    'server/finish.lua',
    'server/yard.lua',
    'server/security.lua',
    'server/life.lua',
    'server/outside.lua',
    'server/photo.lua',
}

ui_page 'html/index.html'

files {
    'config.lua',
    'config/*.lua',
    'shared/settings.lua',
    'locales/*.json',
    'data/*.lua',
    'stream/eg_housing.ytyp',
    'stream/eg_housing_new.ytyp',
    'stream/eg_housing_props.ytyp',
    'html/**/*',
}

data_file 'DLC_ITYP_REQUEST' 'stream/eg_housing.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/eg_housing_new.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/eg_housing_props.ytyp'

dependencies {
    '/onesync',
    'ox_lib',
    'oxmysql',
}

-- Files that stay open when the script is sold with asset escrow.
-- config, data and shared have to stay open: they are read with require, and encrypted files cannot be read like that
escrow_ignore {
    'config.lua',
    'config/*.lua',
    'data/*.lua',
    'shared/*.lua',
    'bridge/*.lua',
    'bridge/framework/*.lua',
    'locales/*.json',
    'install/**/*',
    'html/**/*',
    'stream/**/*.ytd',
    'stream/**/*.ytyp',
    '*.md',
}
