-- =============================================
-- dr-franchises | Server: Simulation Engine
-- (NPC customers, income, expenses, bankruptcy)
-- =============================================
local QBCore = exports['qb-core']:GetCoreObject()

-- ============ NPC CUSTOMER SIMULATION ============

local function GetCurrentHour()
    return tonumber(os.date('%H'))
end

local function IsPeakHour(hour)
    for _, h in ipairs(Config.NpcCustomers.PeakHours) do
        if h == hour then return true end
    end
    return false
end

local function GetAdBonus(franchiseId)
    local ads = MySQL.query.await(
        'SELECT bonus_multiplier FROM dr_franchise_ads WHERE franchise_id = ? AND expires_at > NOW()',
        { franchiseId }
    )
    local bonus = 1.0
    for _, ad in ipairs(ads or {}) do
        bonus = bonus * ad.bonus_multiplier
    end
    return math.min(bonus, 3.0)
end

local function GetUpgradeLevel(franchiseId, upgradeType)
    local result = MySQL.scalar.await(
        'SELECT level FROM dr_franchise_upgrades WHERE franchise_id = ? AND upgrade_type = ?',
        { franchiseId, upgradeType }
    )
    return result or 0
end

local function GetEmployeeEfficiency(franchiseId)
    local employees = MySQL.query.await('SELECT role, skill_level, morale FROM dr_franchise_employees WHERE franchise_id = ?', { franchiseId })
    local efficiency = 1.0
    for _, emp in ipairs(employees or {}) do
        local roleData = Config.Employees.Roles[emp.role]
        if roleData then
            local moraleData
            for _, ml in ipairs(Config.Employees.MoraleLevels) do
                if emp.morale >= ml.min and emp.morale <= ml.max then
                    moraleData = ml
                    break
                end
            end
            local prodMult = moraleData and moraleData.productivityMult or 1.0
            efficiency = efficiency + (roleData.effectBonus * emp.skill_level * prodMult)
        end
    end
    return efficiency
end

local function GetCompetitionPenalty(franchise)
    if not Config.Competition.Enabled then return 1.0 end

    local loc = Config.Locations[franchise.locationId]
    if not loc then return 1.0 end

    local competitors = 0
    local allFranchises = exports['dr-franchises']:GetAllFranchises()
    for id, other in pairs(allFranchises) do
        if id ~= franchise.id and other.type == franchise.type and other.isOpen then
            local otherLoc = Config.Locations[other.locationId]
            if otherLoc then
                local dist = #(vector3(loc.coords.x, loc.coords.y, loc.coords.z) - vector3(otherLoc.coords.x, otherLoc.coords.y, otherLoc.coords.z))
                if dist < Config.Competition.SameCategoryRadius then
                    competitors = competitors + 1
                end
            end
        end
    end

    local penalty = competitors * Config.Competition.CompetitionPenalty
    return math.max(1.0 - math.min(penalty, Config.Competition.MaxPenalty), 0.5)
end

local function SimulateCustomers(franchise)
    if not franchise.isOpen then return 0, 0 end

    local hour = GetCurrentHour()
    local baseCustomers = Config.NpcCustomers.BasePerHour

    -- Time multiplier
    local timeMult = 1.0
    if IsPeakHour(hour) then
        timeMult = Config.NpcCustomers.PeakMultiplier
    elseif hour >= 0 and hour <= 6 then
        timeMult = Config.NpcCustomers.NightMultiplier
        -- Nightclubs are opposite
        if franchise.type == 'nightclub' then timeMult = Config.NpcCustomers.PeakMultiplier end
    end

    -- Level bonus
    local levelMult = 1.0 + (franchise.level - 1) * 0.1

    -- Ads bonus
    local adBonus = GetAdBonus(franchise.id)

    -- Interior upgrade
    local interiorLvl = GetUpgradeLevel(franchise.id, 'interior')
    local interiorBonus = 1.0 + (interiorLvl * 0.1)

    -- Employee efficiency
    local empEfficiency = GetEmployeeEfficiency(franchise.id)

    -- Competition
    local compMult = GetCompetitionPenalty(franchise)

    -- Reputation bonus
    local repBonus = 1.0 + (franchise.reputation / 1000)

    local totalCustomers = math.floor(baseCustomers * timeMult * levelMult * adBonus * interiorBonus * empEfficiency * compMult * repBonus + 0.5)
    totalCustomers = math.max(totalCustomers, 0)

    -- Calculate income
    local income = 0
    for i = 1, totalCustomers do
        local spend = math.random(Config.NpcCustomers.SpendMin, Config.NpcCustomers.SpendMax)
        -- VIP area bonus
        local vipLvl = GetUpgradeLevel(franchise.id, 'vip_area')
        if vipLvl > 0 and math.random() < 0.2 then
            local vipUpgrade = Config.Upgrades['vip_area']
            spend = math.floor(spend * (1 + vipLvl * vipUpgrade.effects[1].value) * 1.5)
        end
        income = income + spend
    end

    return totalCustomers, income
end

-- ============ REVIEW GENERATION ============

local function GenerateNpcReview(franchise, customers)
    if customers <= 0 then return end
    if math.random() > Config.NpcCustomers.ReviewChance then return end

    local baseRating = 3
    -- Level improves rating
    if franchise.level >= 5 then baseRating = baseRating + 1 end
    if franchise.level >= 8 then baseRating = baseRating + 1 end
    -- Reputation improves rating
    if franchise.reputation > 200 then baseRating = math.min(baseRating + 1, 5) end

    local rating = math.max(1, math.min(5, baseRating + math.random(-1, 1)))

    local comments = {
        [1] = {'Pésimo servicio.', 'No vuelvo nunca.', 'Decepcionante.'},
        [2] = {'Podría mejorar mucho.', 'No me convenció.', 'Esperaba más.'},
        [3] = {'Aceptable.', 'Normal, nada especial.', 'Cumple su función.'},
        [4] = {'Muy buen servicio.', '¡Me gustó mucho!', 'Volveré seguro.'},
        [5] = {'¡Increíble experiencia!', '¡El mejor de la ciudad!', '10/10, totalmente recomendado.'},
    }

    local commentList = comments[rating] or comments[3]
    local comment = commentList[math.random(#commentList)]

    MySQL.insert('INSERT INTO dr_franchise_reviews (franchise_id, npc_reviewer, rating, comment) VALUES (?, 1, ?, ?)',
        { franchise.id, rating, comment })

    -- Reputation impact
    local repChange = (rating - 3) * 5
    franchise.reputation = math.max(0, franchise.reputation + repChange)
    MySQL.update('UPDATE dr_franchises SET reputation = ? WHERE id = ?', { franchise.reputation, franchise.id })
end

-- ============ MORALE DECAY ============

local function ProcessMoraleDecay()
    MySQL.update(
        'UPDATE dr_franchise_employees SET morale = GREATEST(0, morale - ?)',
        { Config.Employees.MoraleDecayPerDay }
    )

    -- Check for employees quitting
    local unhappy = MySQL.query.await('SELECT e.*, f.owner_citizenid FROM dr_franchise_employees e JOIN dr_franchises f ON e.franchise_id = f.id WHERE e.morale <= 20')
    for _, emp in ipairs(unhappy or {}) do
        local moraleData
        for _, ml in ipairs(Config.Employees.MoraleLevels) do
            if emp.morale >= ml.min and emp.morale <= ml.max then
                moraleData = ml
                break
            end
        end
        if moraleData and math.random() < moraleData.quitChance then
            MySQL.update('DELETE FROM dr_franchise_employees WHERE id = ?', { emp.id })
            MySQL.insert('INSERT INTO dr_franchise_transactions (franchise_id, type, amount, description) VALUES (?, ?, ?, ?)',
                { emp.franchise_id, 'quit', 0, ('%s ha renunciado (moral baja)'):format(emp.npc_name) })

            local ownerSrc = QBCore.Functions.GetPlayerByCitizenId(emp.owner_citizenid)
            if ownerSrc then
                TriggerClientEvent('ox_lib:notify', ownerSrc.PlayerData.source, {
                    title = '⚠️ Empleado Renunció',
                    description = ('%s ha renunciado por baja moral'):format(emp.npc_name),
                    type = 'error', duration = 10000,
                })
            end
        end
    end
end

-- ============ DAILY EXPENSES ============

local function ProcessDailyExpenses()
    local allFranchises = exports['dr-franchises']:GetAllFranchises()

    for id, franchise in pairs(allFranchises) do
        local expenses = franchise.dailyExpenses or 0
        franchise.vault = franchise.vault - expenses
        MySQL.update('UPDATE dr_franchises SET money_vault = ? WHERE id = ?', { franchise.vault, id })

        MySQL.insert('INSERT INTO dr_franchise_transactions (franchise_id, type, amount, description) VALUES (?, ?, ?, ?)',
            { id, 'expenses', -expenses, 'Gastos diarios (alquiler, salarios, mantenimiento)' })

        -- Bankruptcy check
        if Config.Bankruptcy.Enabled and franchise.vault < Config.Bankruptcy.DebtThreshold then
            MySQL.update('UPDATE dr_franchises SET is_bankrupt = 1, is_open = 0 WHERE id = ?', { id })
            franchise.isOpen = false

            local ownerSrc = QBCore.Functions.GetPlayerByCitizenId(franchise.owner)
            if ownerSrc then
                TriggerClientEvent('ox_lib:notify', ownerSrc.PlayerData.source, {
                    title = '💀 BANCARROTA',
                    description = ('¡%s ha quebrado! Deuda: $%s'):format(franchise.name, lib.math.groupdigits(math.abs(franchise.vault))),
                    type = 'error', duration = 15000,
                })
            end
        elseif Config.Bankruptcy.Enabled and franchise.vault < Config.Bankruptcy.WarningThreshold then
            local ownerSrc = QBCore.Functions.GetPlayerByCitizenId(franchise.owner)
            if ownerSrc then
                TriggerClientEvent('ox_lib:notify', ownerSrc.PlayerData.source, {
                    title = '⚠️ Deudas',
                    description = ('¡%s tiene deudas! Saldo: $%s'):format(franchise.name, lib.math.groupdigits(franchise.vault)),
                    type = 'warning', duration = 10000,
                })
            end
        end
    end
end

-- ============ HOURLY SIMULATION LOOP ============

CreateThread(function()
    Wait(5000) -- wait for franchise data to load

    while true do
        Wait(1000 * 60 * 5) -- Every 5 minutes (simulates 1 game hour)

        local allFranchises = exports['dr-franchises']:GetAllFranchises()
        for id, franchise in pairs(allFranchises) do
            local customers, income = SimulateCustomers(franchise)

            if income > 0 then
                franchise.vault = franchise.vault + income
                MySQL.update('UPDATE dr_franchises SET money_vault = ? WHERE id = ?', { franchise.vault, id })

                MySQL.insert('INSERT INTO dr_franchise_transactions (franchise_id, type, amount, description) VALUES (?, ?, ?, ?)',
                    { id, 'income', income, ('%d clientes atendidos'):format(customers) })
            end

            GenerateNpcReview(franchise, customers)

            -- Level up check (every 500 rep = 1 level)
            local newLevel = math.min(10, 1 + math.floor(franchise.reputation / 500))
            if newLevel > franchise.level then
                franchise.level = newLevel
                MySQL.update('UPDATE dr_franchises SET level = ? WHERE id = ?', { newLevel, id })

                local ownerSrc = QBCore.Functions.GetPlayerByCitizenId(franchise.owner)
                if ownerSrc then
                    TriggerClientEvent('ox_lib:notify', ownerSrc.PlayerData.source, {
                        title = '⬆️ ¡Nivel Subido!',
                        description = ('%s ahora es nivel %d'):format(franchise.name, newLevel),
                        type = 'success', duration = 10000,
                    })
                end
            end
        end
    end
end)

-- Daily tasks (expenses + morale decay) — every 60 minutes
CreateThread(function()
    Wait(10000)
    while true do
        Wait(1000 * 60 * 60) -- 1 hour
        ProcessDailyExpenses()
        ProcessMoraleDecay()
    end
end)
