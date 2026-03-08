-- =============================================
-- dr-franchises | Server: Upgrades & Advertising
-- =============================================
local QBCore = exports['qb-core']:GetCoreObject()

-- ============ PURCHASE UPGRADE ============

lib.callback.register('dr-franchises:server:purchaseUpgrade', function(source, franchiseId, upgradeType)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false end

    local franchise = exports['dr-franchises']:GetFranchise(franchiseId)
    if not franchise or franchise.owner ~= Player.PlayerData.citizenid then return false, 'Sin permisos' end

    local upgrade = Config.Upgrades[upgradeType]
    if not upgrade then return false, 'Mejora no válida' end

    -- Check restriction
    if upgrade.restrictedTo then
        local allowed = false
        for _, t in ipairs(upgrade.restrictedTo) do
            if t == franchise.type then allowed = true break end
        end
        if not allowed then return false, 'Mejora no disponible para este negocio' end
    end

    -- Get current level
    local currentLevel = MySQL.scalar.await(
        'SELECT level FROM dr_franchise_upgrades WHERE franchise_id = ? AND upgrade_type = ?',
        { franchiseId, upgradeType }
    ) or 0

    if currentLevel >= upgrade.maxLevel then return false, 'Nivel máximo alcanzado' end

    local cost = upgrade.costs[currentLevel + 1]
    if not cost then return false, 'Error en costos' end

    if franchise.vault < cost then
        return false, ('Necesitas $%s en la caja fuerte'):format(lib.math.groupdigits(cost))
    end

    franchise.vault = franchise.vault - cost
    MySQL.update('UPDATE dr_franchises SET money_vault = ? WHERE id = ?', { franchise.vault, franchiseId })

    if currentLevel == 0 then
        MySQL.insert('INSERT INTO dr_franchise_upgrades (franchise_id, upgrade_type, level) VALUES (?, ?, 1)',
            { franchiseId, upgradeType })
    else
        MySQL.update('UPDATE dr_franchise_upgrades SET level = level + 1 WHERE franchise_id = ? AND upgrade_type = ?',
            { franchiseId, upgradeType })
    end

    MySQL.insert('INSERT INTO dr_franchise_transactions (franchise_id, type, amount, description) VALUES (?, ?, ?, ?)',
        { franchiseId, 'upgrade', -cost, ('Mejora: %s → Nivel %d'):format(upgrade.label, currentLevel + 1) })

    TriggerClientEvent('ox_lib:notify', source, {
        title = 'Mejora Adquirida',
        description = ('%s mejorado a nivel %d'):format(upgrade.label, currentLevel + 1),
        type = 'success',
    })

    return true, currentLevel + 1
end)

-- ============ LAUNCH AD CAMPAIGN ============

lib.callback.register('dr-franchises:server:launchAd', function(source, franchiseId, adType)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false end

    local franchise = exports['dr-franchises']:GetFranchise(franchiseId)
    if not franchise or franchise.owner ~= Player.PlayerData.citizenid then return false, 'Sin permisos' end

    local ad = Config.Advertising.Types[adType]
    if not ad then return false, 'Tipo de publicidad no válido' end

    -- Check max active ads
    local activeCount = MySQL.scalar.await(
        'SELECT COUNT(*) FROM dr_franchise_ads WHERE franchise_id = ? AND expires_at > NOW()',
        { franchiseId }
    )
    if activeCount >= Config.Advertising.MaxActiveAds then
        return false, ('Máximo de campañas activas alcanzado (%d)'):format(Config.Advertising.MaxActiveAds)
    end

    -- Marketing upgrade bonus
    local marketingLvl = MySQL.scalar.await(
        'SELECT level FROM dr_franchise_upgrades WHERE franchise_id = ? AND upgrade_type = ?',
        { franchiseId, 'marketing' }
    ) or 0
    local discountMult = 1.0 - (marketingLvl * 0.1) -- 10% discount per marketing level
    local cost = math.floor(ad.cost * discountMult)

    if franchise.vault < cost then
        return false, ('Necesitas $%s en la caja fuerte'):format(lib.math.groupdigits(cost))
    end

    franchise.vault = franchise.vault - cost
    MySQL.update('UPDATE dr_franchises SET money_vault = ? WHERE id = ?', { franchise.vault, franchiseId })

    -- Enhanced bonus from marketing upgrade
    local bonusMult = ad.customerBonus + (marketingLvl * 0.05)

    MySQL.insert(
        'INSERT INTO dr_franchise_ads (franchise_id, ad_type, duration_hours, cost, bonus_multiplier, expires_at) VALUES (?, ?, ?, ?, ?, DATE_ADD(NOW(), INTERVAL ? HOUR))',
        { franchiseId, adType, ad.duration, cost, bonusMult, ad.duration }
    )

    MySQL.insert('INSERT INTO dr_franchise_transactions (franchise_id, type, amount, description) VALUES (?, ?, ?, ?)',
        { franchiseId, 'advertising', -cost, ('Publicidad: %s (%dh)'):format(ad.label, ad.duration) })

    -- Reputation boost from advertising
    local repBoost = math.floor(cost / 500)
    franchise.reputation = franchise.reputation + repBoost
    MySQL.update('UPDATE dr_franchises SET reputation = ? WHERE id = ?', { franchise.reputation, franchiseId })

    TriggerClientEvent('ox_lib:notify', source, {
        title = 'Campaña Lanzada',
        description = ('%s activa por %dh (+%d%% clientes)'):format(ad.label, ad.duration, math.floor((bonusMult - 1) * 100)),
        type = 'success',
    })

    return true
end)

-- ============ INVENTORY MANAGEMENT ============

lib.callback.register('dr-franchises:server:restockItem', function(source, franchiseId, itemName, quantity)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false end

    local franchise = exports['dr-franchises']:GetFranchise(franchiseId)
    if not franchise or franchise.owner ~= Player.PlayerData.citizenid then return false end

    quantity = math.floor(tonumber(quantity) or 0)
    if quantity <= 0 then return false, 'Cantidad no válida' end

    -- Check storage capacity
    local storageLvl = MySQL.scalar.await(
        'SELECT level FROM dr_franchise_upgrades WHERE franchise_id = ? AND upgrade_type = ?',
        { franchiseId, 'storage' }
    ) or 0
    local maxStorage = 100 + (storageLvl * 50) -- base 100 + 50 per level

    local currentTotal = MySQL.scalar.await(
        'SELECT COALESCE(SUM(quantity), 0) FROM dr_franchise_inventory WHERE franchise_id = ?',
        { franchiseId }
    )

    if currentTotal + quantity > maxStorage then
        return false, ('Almacén lleno (%d/%d). Mejora tu almacén.'):format(currentTotal, maxStorage)
    end

    -- Check if player has items
    local hasItem = exports['qb-inventory']:HasItem(source, itemName, quantity)
    if not hasItem then return false, 'No tienes suficientes items' end

    exports['qb-inventory']:RemoveItem(source, itemName, quantity)

    MySQL.query(
        'INSERT INTO dr_franchise_inventory (franchise_id, item_name, quantity, last_restock) VALUES (?, ?, ?, NOW()) ON DUPLICATE KEY UPDATE quantity = quantity + ?, last_restock = NOW()',
        { franchiseId, itemName, quantity, quantity }
    )

    TriggerClientEvent('ox_lib:notify', source, {
        title = 'Stock Añadido',
        description = ('+%d %s en inventario'):format(quantity, itemName),
        type = 'success',
    })

    return true
end)

-- ============ SET PRICES ============

lib.callback.register('dr-franchises:server:setItemPrice', function(source, franchiseId, itemName, sellPrice)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false end

    local franchise = exports['dr-franchises']:GetFranchise(franchiseId)
    if not franchise or franchise.owner ~= Player.PlayerData.citizenid then return false end

    sellPrice = math.floor(tonumber(sellPrice) or 0)
    if sellPrice <= 0 then return false, 'Precio no válido' end

    MySQL.update('UPDATE dr_franchise_inventory SET sell_price = ? WHERE franchise_id = ? AND item_name = ?',
        { sellPrice, franchiseId, itemName })

    return true
end)

-- ============ RANKING ============

lib.callback.register('dr-franchises:server:getRanking', function(source)
    local results = MySQL.query.await(
        'SELECT f.id, f.name, f.franchise_type, f.level, f.reputation, f.owner_citizenid, ' ..
        'COALESCE(AVG(r.rating), 0) as avg_rating, COUNT(r.id) as review_count ' ..
        'FROM dr_franchises f LEFT JOIN dr_franchise_reviews r ON f.id = r.franchise_id ' ..
        'WHERE f.is_bankrupt = 0 GROUP BY f.id ORDER BY f.reputation DESC LIMIT 20'
    )
    return results or {}
end)
