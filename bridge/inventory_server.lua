-- Storage and items: ox_inventory, qb-inventory (version 2), ps-inventory and qs-inventory.
-- An owner is a player's server id or the name of a stash. An item is { name, label, count, metadata, slot }.
-- To support another inventory add a block with the same functions.
Inventory = {}
local stashes = {}      -- [name] = { label, slots, weight }
local allowed = function() return false end
local kind = Bridge.inventory

local function isStash(owner) return type(owner) == 'string' end

-- check(source, stash) tells if this player may open it right now
function Inventory.guard(check)
    allowed = check
    if kind == 'ox_inventory' then
        exports.ox_inventory:registerHook('openInventory', function(payload) return allowed(payload.source, payload.inventoryId) end, { inventoryFilter = { '^estate_[%w_]+' } })
    end
end

if kind == 'ox_inventory' then
    local ox = exports.ox_inventory
    function Inventory.stash(name, label, slots, weight) ox:RegisterStash(name, label, slots, weight) end
    function Inventory.count(source, item) return ox:GetItemCount(source, item) or 0 end
    function Inventory.canCarry(source, item, count, metadata) return ox:CanCarryItem(source, item, count, metadata) and true or false end
    function Inventory.add(owner, item, count, metadata) return ox:AddItem(owner, item, count, metadata) and true or false end
    function Inventory.remove(owner, item, count, metadata, slot) return ox:RemoveItem(owner, item, count, metadata, slot) and true or false end
    function Inventory.items(name)
        local list = {}
        for _, item in pairs(ox:GetInventoryItems(name) or {}) do if item and item.name and item.count > 0 then list[#list + 1] = item end end
        return list
    end

elseif kind == 'qb-inventory' or kind == 'ps-inventory' then
    local function qb() return exports[kind] end
    local function prepare(name)
        local data = stashes[name] or { label = name, slots = 50, weight = 100000 }
        local box = qb():GetInventory(name)
        if not box then
            qb():CreateInventory(name, { label = data.label, maxweight = data.weight, slots = data.slots })
            box = qb():GetInventory(name)
        end
        return box
    end
    function Inventory.stash(name, label, slots, weight) stashes[name] = { label = label, slots = slots, weight = weight } end
    function Inventory.count(source, item) return qb():GetItemCount(source, item) or 0 end
    function Inventory.canCarry(source, item, count) return qb():CanAddItem(source, item, count) and true or false end
    function Inventory.add(owner, item, count, metadata)
        if isStash(owner) then prepare(owner) end
        return qb():AddItem(owner, item, count, false, metadata or false, 'eg-housing') and true or false
    end
    function Inventory.remove(owner, item, count, _, slot)
        if isStash(owner) then prepare(owner) end
        return qb():RemoveItem(owner, item, count, slot or false, 'eg-housing') and true or false
    end
    function Inventory.items(name)
        local box, list = prepare(name), {}
        for slot, item in pairs(box and box.items or {}) do
            if item and item.name and (item.amount or 0) > 0 then list[#list + 1] = { name = item.name, label = item.label, count = item.amount, metadata = item.info, slot = item.slot or tonumber(slot) } end
        end
        return list
    end
    function Inventory.show(source, name)
        local data = stashes[name]
        qb():OpenInventory(source, name, { label = data.label, maxweight = data.weight, slots = data.slots })
    end

elseif kind == 'qs-inventory' then
    local function qs() return exports['qs-inventory'] end
    local function full(name) return 'Stash_' .. name end -- this is what the inventory calls them
    function Inventory.stash(name, label, slots, weight) stashes[name] = { label = label, slots = slots, weight = weight } end
    function Inventory.count(source, item) return qs():GetItemTotalAmount(source, item) or 0 end
    function Inventory.canCarry(source, item, count) return qs():CanCarryItem(source, item, count) and true or false end
    function Inventory.add(owner, item, count, metadata)
        if not isStash(owner) then return qs():AddItem(owner, item, count, nil, metadata) == true end
        local data = stashes[owner] or { slots = 50, weight = 100000 }
        return qs():AddItemIntoStash(full(owner), item, count, nil, metadata, data.slots, data.weight) ~= false
    end
    function Inventory.remove(owner, item, count, _, slot)
        if not isStash(owner) then return qs():RemoveItem(owner, item, count, slot) ~= false end
        local data = stashes[owner] or { slots = 50, weight = 100000 }
        return qs():RemoveItemIntoStash(full(owner), item, count, slot, data.slots, data.weight) ~= false
    end
    function Inventory.items(name)
        local list = {}
        for slot, item in pairs(qs():GetStashItems(full(name)) or {}) do
            if item and item.name and (item.amount or 0) > 0 then list[#list + 1] = { name = item.name, label = item.label, count = item.amount, metadata = item.info, slot = item.slot or tonumber(slot) } end
        end
        return list
    end
    function Inventory.show(source, name)
        local data = stashes[name]
        qs():RegisterStash(source, name, data.slots, data.weight, data.label)
    end

else
    function Inventory.stash() end
    function Inventory.count() return 0 end
    function Inventory.canCarry() return false end
    function Inventory.add() return false end
    function Inventory.remove() return false end
    function Inventory.items() return {} end
    function Inventory.show() end
end

-- ox_inventory opens a stash from the client and asks the guard. For the others the server opens it itself
RegisterNetEvent('eg-housing:openStash', function(name)
    local source = source
    if kind == 'ox_inventory' or type(name) ~= 'string' or not stashes[name] or not allowed(source, name) then return end
    Inventory.show(source, name)
end)
