-- =============================================
-- dr-franchises | Server: Core Franchise Manager
-- =============================================
local QBCore = exports['qb-core']:GetCoreObject()

local ActiveFranchises = {}  -- Cache: franchiseId -> data
local LocationOwnership = {} -- Cache: locationId -> franchiseId

-- ============ INITIALIZATION ============

local function LoadAllFranchises()
    local results = MySQL.query.await('SELECT * FROM dr_franchises WHERE is_bankrupt = 0')
    if not results then return end

    for _, row in ipairs(results) do
        ActiveFranchises[row.id] = {
            id = row.id,
            owner = row.owner_citizenid,
            type = row.franchise_type,
            name = row.name,
            locationId = row.location_id,
            level = row.level,
            reputation = row.reputation,
            vault = row.money_vault,
            dailyExpenses = row.daily_expenses,
            isOpen = row.is_open == 1,
            customization = row.customization and json.decode(row.customization) or {},
        }
        LocationOwnership[row.location_id] = row.id
    end

    if Config.Debug then
        print(('[dr-franchises] Loaded %d active franchises'):format(#results))
    end
end

CreateThread(function()
    Wait(1000)
    LoadAllFranchises()
end)

-- ============ HELPERS ============

local function GetFranchisesByOwner(citizenid)
    local owned = {}
    for id, data in pairs(ActiveFranchises) do
        if data.owner == citizenid then
            owned[#owned+1] = data
        end
    end
    return owned
end

local function GetFranchiseData(franchiseId)
    return ActiveFranchises[franchiseId]
end

local function IsLocationAvailable(locationId)
    return LocationOwnership[locationId] == nil
end

local function CalculateDailyExpenses(franchise)
    local employees = MySQL.query.await('SELECT salary FROM dr_franchise_employees WHERE franchise_id = ?', { franchise.id })
    local salaryTotal = 0
    for _, emp in ipairs(employees or {}) do
        salaryTotal = salaryTotal + emp.salary
    end

    local loc = Config.Locations[franchise.locationId]
    local rent = loc and loc.rent or 0
    local ftype = Config.FranchiseTypes[franchise.type]
    local baseCost = ftype and ftype.dailyBaseCost or 1000

    return baseCost + salaryTotal + rent
end

local function RecordTransaction(franchiseId, txType, amount, description)
    MySQL.insert('INSERT INTO dr_franchise_transactions (franchise_id, type, amount, description) VALUES (?, ?, ?, ?)',
        { franchiseId, txType, amount, description })
end

local function UpdateFranchiseDB(franchiseId, field, value)
    MySQL.update(('UPDATE dr_franchises SET %s = ? WHERE id = ?'):format(field), { value, franchiseId })
end

-- ============ PURCHASE FRANCHISE ============

lib.callback.register('dr-franchises:server:purchaseFranchise', function(source, franchiseType, locationId, name)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false, 'Jugador no encontrado' end

    local citizenid = Player.PlayerData.citizenid
    local ftype = Config.FranchiseTypes[franchiseType]
    if not ftype then return false, 'Tipo de franquicia no válido' end

    local loc = Config.Locations[locationId]
    if not loc then return false, 'Ubicación no válida' end
    if loc.type ~= franchiseType then return false, 'Esta ubicación no es para este tipo de negocio' end
    if not IsLocationAvailable(locationId) then return false, 'Esta ubicación ya está ocupada' end

    -- Check max franchises per player (3)
    local owned = GetFranchisesByOwner(citizenid)
    if #owned >= 3 then return false, 'Ya tienes el máximo de franquicias (3)' end

    -- Check money
    local price = ftype.buyPrice
    if Player.PlayerData.money.bank < price then
        return false, ('Necesitas $%s en el banco'):format(lib.math.groupdigits(price))
    end

    Player.Functions.RemoveMoney('bank', price, 'franchise-purchase')

    local id = MySQL.insert.await(
        'INSERT INTO dr_franchises (owner_citizenid, franchise_type, name, location_id, daily_expenses) VALUES (?, ?, ?, ?, ?)',
        { citizenid, franchiseType, name, locationId, ftype.dailyBaseCost + (loc.rent or 0) }
    )

    ActiveFranchises[id] = {
        id = id,
        owner = citizenid,
        type = franchiseType,
        name = name,
        locationId = locationId,
        level = 1,
        reputation = 0,
        vault = 0,
        dailyExpenses = ftype.dailyBaseCost + (loc.rent or 0),
        isOpen = true,
        customization = {},
    }
    LocationOwnership[locationId] = id

    RecordTransaction(id, 'purchase', -price, 'Compra de franquicia')

    TriggerClientEvent('dr-franchises:client:refreshBlips', -1)
    TriggerClientEvent('ox_lib:notify', source, {
        title = 'Franquicia Comprada',
        description = ('¡%s es tuyo! Bienvenido al mundo empresarial.'):format(name),
        type = 'success', duration = 8000,
    })

    return true, id
end)

-- ============ SELL FRANCHISE ============

lib.callback.register('dr-franchises:server:sellFranchise', function(source, franchiseId)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false end

    local franchise = GetFranchiseData(franchiseId)
    if not franchise or franchise.owner ~= Player.PlayerData.citizenid then return false, 'No eres dueño de esta franquicia' end

    local ftype = Config.FranchiseTypes[franchise.type]
    local sellPrice = math.floor(ftype.buyPrice * 0.6) + franchise.vault

    Player.Functions.AddMoney('bank', sellPrice, 'franchise-sale')

    MySQL.update('DELETE FROM dr_franchises WHERE id = ?', { franchiseId })
    ActiveFranchises[franchiseId] = nil
    LocationOwnership[franchise.locationId] = nil

    TriggerClientEvent('dr-franchises:client:refreshBlips', -1)
    TriggerClientEvent('ox_lib:notify', source, {
        title = 'Franquicia Vendida',
        description = ('Recibiste $%s por la venta'):format(lib.math.groupdigits(sellPrice)),
        type = 'success',
    })

    return true, sellPrice
end)

-- ============ DEPOSIT / WITHDRAW VAULT ============

lib.callback.register('dr-franchises:server:vaultAction', function(source, franchiseId, action, amount)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false end

    local franchise = GetFranchiseData(franchiseId)
    if not franchise or franchise.owner ~= Player.PlayerData.citizenid then return false, 'Sin permisos' end

    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then return false, 'Cantidad no válida' end

    if action == 'deposit' then
        if Player.PlayerData.money.cash < amount then return false, 'No tienes suficiente efectivo' end
        Player.Functions.RemoveMoney('cash', amount, 'franchise-vault-deposit')
        franchise.vault = franchise.vault + amount
        UpdateFranchiseDB(franchiseId, 'money_vault', franchise.vault)
        RecordTransaction(franchiseId, 'deposit', amount, 'Depósito en caja fuerte')
    elseif action == 'withdraw' then
        if franchise.vault < amount then return false, 'No hay suficiente en la caja fuerte' end
        franchise.vault = franchise.vault - amount
        Player.Functions.AddMoney('cash', amount, 'franchise-vault-withdraw')
        UpdateFranchiseDB(franchiseId, 'money_vault', franchise.vault)
        RecordTransaction(franchiseId, 'withdraw', -amount, 'Retiro de caja fuerte')
    end

    return true, franchise.vault
end)

-- ============ TOGGLE OPEN/CLOSE ============

lib.callback.register('dr-franchises:server:toggleOpen', function(source, franchiseId)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false end

    local franchise = GetFranchiseData(franchiseId)
    if not franchise or franchise.owner ~= Player.PlayerData.citizenid then return false end

    franchise.isOpen = not franchise.isOpen
    UpdateFranchiseDB(franchiseId, 'is_open', franchise.isOpen and 1 or 0)

    TriggerClientEvent('ox_lib:notify', source, {
        title = franchise.isOpen and 'Negocio Abierto' or 'Negocio Cerrado',
        description = franchise.isOpen and '¡Tu negocio está abierto al público!' or 'Tu negocio está cerrado temporalmente',
        type = 'inform',
    })

    return true, franchise.isOpen
end)

-- ============ GET DATA CALLBACKS ============

lib.callback.register('dr-franchises:server:getMyFranchises', function(source)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return {} end
    return GetFranchisesByOwner(Player.PlayerData.citizenid)
end)

lib.callback.register('dr-franchises:server:getFranchiseDetails', function(source, franchiseId)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return nil end

    local franchise = GetFranchiseData(franchiseId)
    if not franchise then return nil end

    -- Get employees
    local employees = MySQL.query.await('SELECT * FROM dr_franchise_employees WHERE franchise_id = ?', { franchiseId }) or {}
    -- Get upgrades
    local upgrades = MySQL.query.await('SELECT * FROM dr_franchise_upgrades WHERE franchise_id = ?', { franchiseId }) or {}
    -- Get recent transactions
    local transactions = MySQL.query.await(
        'SELECT * FROM dr_franchise_transactions WHERE franchise_id = ? ORDER BY created_at DESC LIMIT 20',
        { franchiseId }
    ) or {}
    -- Get active ads
    local ads = MySQL.query.await(
        'SELECT * FROM dr_franchise_ads WHERE franchise_id = ? AND expires_at > NOW()',
        { franchiseId }
    ) or {}
    -- Get reviews
    local reviews = MySQL.query.await(
        'SELECT * FROM dr_franchise_reviews WHERE franchise_id = ? ORDER BY created_at DESC LIMIT 10',
        { franchiseId }
    ) or {}
    -- Calculate average rating
    local avgRating = MySQL.scalar.await(
        'SELECT AVG(rating) FROM dr_franchise_reviews WHERE franchise_id = ?', { franchiseId }
    ) or 0

    -- Get inventory
    local inventory = MySQL.query.await('SELECT * FROM dr_franchise_inventory WHERE franchise_id = ?', { franchiseId }) or {}

    return {
        franchise = franchise,
        employees = employees,
        upgrades = upgrades,
        transactions = transactions,
        ads = ads,
        reviews = reviews,
        avgRating = math.floor(avgRating * 10) / 10,
        inventory = inventory,
        dailyExpenses = CalculateDailyExpenses(franchise),
    }
end)

lib.callback.register('dr-franchises:server:getAvailableLocations', function(source)
    local available = {}
    for locId, loc in pairs(Config.Locations) do
        if IsLocationAvailable(locId) then
            available[#available+1] = {
                id = locId,
                label = loc.label,
                type = loc.type,
                coords = loc.coords,
                rent = loc.rent,
            }
        end
    end
    return available
end)

lib.callback.register('dr-franchises:server:getAllFranchises', function(source)
    local all = {}
    for id, data in pairs(ActiveFranchises) do
        all[#all+1] = {
            id = data.id,
            name = data.name,
            type = data.type,
            locationId = data.locationId,
            isOpen = data.isOpen,
            level = data.level,
        }
    end
    return all
end)

-- ============ EXPORTS ============

exports('GetAllFranchises', function() return ActiveFranchises end)
exports('GetFranchise', GetFranchiseData)
exports('GetFranchisesByOwner', GetFranchisesByOwner)
exports('IsLocationAvailable', IsLocationAvailable)
