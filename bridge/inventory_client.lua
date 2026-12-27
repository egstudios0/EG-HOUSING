-- Storage and items, client side.
Inventory = {}
local kind = Bridge.inventory

function Inventory.open(name)
    if kind == 'ox_inventory' then return exports.ox_inventory:openInventory('stash', name) end
    TriggerServerEvent('eg-housing:openStash', name)
end

function Inventory.has(item)
    if kind == 'ox_inventory' then return (exports.ox_inventory:Search('count', item) or 0) > 0 end
    if kind == 'qb-inventory' or kind == 'ps-inventory' then return exports[kind]:HasItem(item, 1) == true end
    if kind == 'qs-inventory' then return (exports['qs-inventory']:Search(item) or 0) > 0 end
    return false
end

-- The name people read
function Inventory.label(name)
    local ok, item = pcall(function()
        if kind == 'ox_inventory' then return exports.ox_inventory:Items(name) end
        if kind == 'qs-inventory' then return exports['qs-inventory']:GetItemList()[name] end
        return exports['qb-core']:GetCoreObject().Shared.Items[name]
    end)
    return ok and item and item.label or name
end
