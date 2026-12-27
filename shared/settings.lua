-- Puts config.lua and the files of the config folder together. Nothing to change here.
local settings = require 'config'
for _, name in ipairs({ 'job', 'prices', 'furniture', 'security', 'life', 'map' }) do
    for key, value in pairs(require('config.' .. name)) do settings[key] = value end
end
return settings
