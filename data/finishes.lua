-- Generated: coverings for floors and walls. Prices are for a square meter and can be changed.
-- size: meters one picture covers. wide: the same pattern repeated, used where the home's own covering is larger. homes: what can be changed in every interior and how much of it there is
local list = {
    { name = 'oak', kind = 'floor', price = 34, size = 1.5 },
    { name = 'oakdark', kind = 'floor', price = 38, size = 1.5 },
    { name = 'oakworn', kind = 'floor', price = 22, size = 1.5 },
    { name = 'whitewash', kind = 'floor', price = 32, size = 1.5 },
    { name = 'honey', kind = 'floor', price = 30, size = 1.4 },
    { name = 'herring', kind = 'floor', price = 46, size = 1.5 },
    { name = 'herringdark', kind = 'floor', price = 50, size = 1.5 },
    { name = 'carpet', kind = 'floor', price = 18, size = 1, wide = 2 },
    { name = 'carpetgreen', kind = 'floor', price = 18, size = 1, wide = 2 },
    { name = 'concrete', kind = 'floor', price = 20, size = 2.4 },
    { name = 'slab', kind = 'floor', price = 28, size = 2 },
    { name = 'checker', kind = 'floor', price = 26, size = 1.8 },
    { name = 'checkgreen', kind = 'floor', price = 26, size = 1.8 },
    { name = 'hex', kind = 'floor', price = 34, size = 0.6, wide = 1.8 },
    { name = 'saltillo', kind = 'floor', price = 30, size = 1.6 },
    { name = 'cement', kind = 'floor', price = 40, size = 1, wide = 2 },
    { name = 'terrazzo', kind = 'floor', price = 44, size = 1.6 },
    { name = 'marble', kind = 'floor', price = 72, size = 1.6 },
    { name = 'nero', kind = 'floor', price = 80, size = 1.6 },
    { name = 'plaster', kind = 'wall', price = 8, size = 2.4 },
    { name = 'cream', kind = 'wall', price = 8, size = 2.4 },
    { name = 'beige', kind = 'wall', price = 8, size = 2.4 },
    { name = 'sage', kind = 'wall', price = 9, size = 2.4 },
    { name = 'navy', kind = 'wall', price = 10, size = 2.4 },
    { name = 'blush', kind = 'wall', price = 9, size = 2.4 },
    { name = 'mint', kind = 'wall', price = 7, size = 2.4 },
    { name = 'mustard', kind = 'wall', price = 9, size = 2.4 },
    { name = 'sky', kind = 'wall', price = 9, size = 2.4 },
    { name = 'teal', kind = 'wall', price = 10, size = 2.4 },
    { name = 'char', kind = 'wall', price = 10, size = 2.4 },
    { name = 'cracked', kind = 'wall', price = 5, size = 2.4 },
    { name = 'stucco', kind = 'wall', price = 12, size = 2.4 },
    { name = 'concretewall', kind = 'wall', price = 16, size = 2.2 },
    { name = 'brick', kind = 'wall', price = 20, size = 1.25, wide = 2.5 },
    { name = 'brickwhite', kind = 'wall', price = 22, size = 1.25, wide = 2.5 },
    { name = 'brickdark', kind = 'wall', price = 20, size = 1.25, wide = 2.5 },
    { name = 'slats', kind = 'wall', price = 30, size = 1, wide = 2 },
    { name = 'slatsdark', kind = 'wall', price = 32, size = 1, wide = 2 },
    { name = 'paneling', kind = 'wall', price = 24, size = 1.2, wide = 2.4 },
    { name = 'cedar', kind = 'wall', price = 26, size = 1.2, wide = 2.4 },
    { name = 'decopaper', kind = 'wall', price = 20, size = 1.5 },
    { name = 'palmpaper', kind = 'wall', price = 18, size = 1.5 },
    { name = 'subway', kind = 'wall', price = 18, size = 1.2, wide = 2.4 },
    { name = 'tilepink', kind = 'wall', price = 18, size = 1, wide = 2 },
    { name = 'tileblue', kind = 'wall', price = 18, size = 1, wide = 2 },
    { name = 'tilegrey', kind = 'wall', price = 20, size = 1.8 },
    { name = 'zellige', kind = 'wall', price = 26, size = 1, wide = 2 },
    { name = 'marblewall', kind = 'wall', price = 44, size = 2.4 },
}
local homes = {
    { { from = 'oakworn', part = 'floor', area = 22 }, { from = 'cracked', part = 'wall', area = 69 }, { from = 'checkgreen', part = 'wetfloor', area = 10 }, { from = 'subway', part = 'wetwall', area = 26 } }, -- Skid Row Studio
    { { from = 'checkgreen', part = 'floor', area = 22 }, { from = 'mint', part = 'wall', area = 69 }, { from = 'hex', part = 'wetfloor', area = 10 }, { from = 'subway', part = 'wetwall', area = 26 } }, -- Strawberry Studio
    { { from = 'oakworn', part = 'floor', area = 47 }, { from = 'beige', part = 'wall', area = 138 }, { from = 'checker', part = 'wetfloor', area = 21 }, { from = 'subway', part = 'wetwall', area = 39 } }, -- Chamberlain Flat
    { { from = 'carpetgreen', part = 'floor', area = 47 }, { from = 'cream', part = 'wall', area = 114 }, { from = 'paneling', part = 'accent', area = 24 }, { from = 'checkgreen', part = 'wetfloor', area = 21 }, { from = 'tilepink', part = 'wetwall', area = 39 } }, -- Davis Bungalow
    { { from = 'honey', part = 'floor', area = 20 }, { from = 'paneling', part = 'wall', area = 74 }, { from = 'checkgreen', part = 'wetfloor', area = 12 }, { from = 'tilegrey', part = 'wetwall', area = 25 } }, -- El Burro Trailer
    { { from = 'concrete', part = 'floor', area = 39 }, { from = 'concretewall', part = 'wall', area = 79 }, { from = 'slab', part = 'wetfloor', area = 4 }, { from = 'tilegrey', part = 'wetwall', area = 24 } }, -- La Mesa Basement
    { { from = 'whitewash', part = 'floor', area = 47 }, { from = 'plaster', part = 'wall', area = 114 }, { from = 'sky', part = 'accent', area = 24 }, { from = 'hex', part = 'wetfloor', area = 21 }, { from = 'tileblue', part = 'wetwall', area = 39 } }, -- Vespucci Beach Flat
    { { from = 'oak', part = 'floor', area = 22 }, { from = 'plaster', part = 'wall', area = 58 }, { from = 'slats', part = 'accent', area = 11 }, { from = 'slab', part = 'wetfloor', area = 10 }, { from = 'tilegrey', part = 'wetwall', area = 26 } }, -- Little Seoul Studio
    { { from = 'honey', part = 'floor', area = 71 }, { from = 'sage', part = 'wall', area = 212 }, { from = 'hex', part = 'wetfloor', area = 22 }, { from = 'zellige', part = 'wetwall', area = 34 } }, -- Mirror Park Craftsman
    { { from = 'oak', part = 'floor', area = 71 }, { from = 'cream', part = 'wall', area = 178 }, { from = 'mustard', part = 'accent', area = 34 }, { from = 'checker', part = 'wetfloor', area = 22 }, { from = 'subway', part = 'wetwall', area = 34 } }, -- Grove Street Family
    { { from = 'concrete', part = 'floor', area = 84 }, { from = 'brick', part = 'wall', area = 153 }, { from = 'slab', part = 'wetfloor', area = 8 }, { from = 'tilegrey', part = 'wetwall', area = 42 } }, -- Cypress Loft
    { { from = 'oakdark', part = 'floor', area = 84 }, { from = 'brickwhite', part = 'wall', area = 124 }, { from = 'brickdark', part = 'accent', area = 30 }, { from = 'hex', part = 'wetfloor', area = 8 }, { from = 'subway', part = 'wetwall', area = 42 } }, -- Textile City Loft
    { { from = 'herring', part = 'floor', area = 47 }, { from = 'blush', part = 'wall', area = 114 }, { from = 'decopaper', part = 'accent', area = 24 }, { from = 'checker', part = 'wetfloor', area = 21 }, { from = 'zellige', part = 'wetwall', area = 39 } }, -- Del Perro Deco
    { { from = 'saltillo', part = 'floor', area = 71 }, { from = 'stucco', part = 'wall', area = 212 }, { from = 'cement', part = 'wetfloor', area = 22 }, { from = 'tileblue', part = 'wetwall', area = 34 } }, -- Spanish Colonial
    { { from = 'herring', part = 'floor', area = 71 }, { from = 'plaster', part = 'wall', area = 178 }, { from = 'palmpaper', part = 'accent', area = 34 }, { from = 'cement', part = 'wetfloor', area = 22 }, { from = 'subway', part = 'wetwall', area = 34 } }, -- Burton Palms
    { { from = 'honey', part = 'floor', area = 47 }, { from = 'cedar', part = 'wall', area = 138 }, { from = 'slab', part = 'wetfloor', area = 21 }, { from = 'tilegrey', part = 'wetwall', area = 39 } }, -- Paleto Cabin
    { { from = 'terrazzo', part = 'floor', area = 105 }, { from = 'plaster', part = 'wall', area = 240 }, { from = 'slats', part = 'accent', area = 43 }, { from = 'zellige', part = 'wetwall', area = 41 } }, -- Vinewood Mid-Century
    { { from = 'marble', part = 'floor', area = 105 }, { from = 'plaster', part = 'wall', area = 240 }, { from = 'navy', part = 'accent', area = 43 }, { from = 'marblewall', part = 'wetwall', area = 41 } }, -- Rockford Classic
    { { from = 'concrete', part = 'floor', area = 112 }, { from = 'plaster', part = 'wall', area = 230 }, { from = 'concretewall', part = 'accent', area = 34 }, { from = 'slab', part = 'wetfloor', area = 31 }, { from = 'tilegrey', part = 'wetwall', area = 45 } }, -- Vinewood Hills Modern
    { { from = 'nero', part = 'floor', area = 112 }, { from = 'char', part = 'wall', area = 230 }, { from = 'slatsdark', part = 'accent', area = 34 }, { from = 'marblewall', part = 'wetwall', area = 45 } }, -- Eclipse Penthouse
}

local names = {}
for _, item in ipairs(list) do names[item.name] = item end

local finishes = { list = list, homes = homes, names = names }

---@return table? surface of an interior by its own covering
function finishes.surface(interior, from)
    for _, surface in ipairs(homes[interior] or {}) do if surface.from == from then return surface end end
end

-- A covering of one surface is not offered for the others: the game would show its replacement there
function finishes.fits(interior, from, to)
    local surface, item = finishes.surface(interior, from), names[to]
    if not surface or not item or from == to then return false end
    if item.kind ~= (surface.part:find('floor') and 'floor' or 'wall') then return false end
    local _, wide = finishes.textures(from, to)
    return wide or not finishes.surface(interior, to)
end

function finishes.price(interior, from, to) return math.floor(finishes.surface(interior, from).area * names[to].price + 0.5) end

---@return string dictionary, boolean wide the version whose pattern comes out closest to its real size
function finishes.textures(from, to)
    local own, item = names[from].size, names[to]
    local wide = item.wide ~= nil and math.abs(math.log(item.wide / own)) < math.abs(math.log(item.size / own))
    return (wide and 'le_w_' or 'le_t_') .. to, wide
end

return finishes
