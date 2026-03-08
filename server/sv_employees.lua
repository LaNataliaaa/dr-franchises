-- =============================================
-- dr-franchises | Server: Employee Management
-- =============================================
local QBCore = exports['qb-core']:GetCoreObject()

-- ============ HIRE EMPLOYEE ============

lib.callback.register('dr-franchises:server:hireEmployee', function(source, franchiseId, role)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false end

    local franchise = exports['dr-franchises']:GetFranchise(franchiseId)
    if not franchise or franchise.owner ~= Player.PlayerData.citizenid then return false, 'Sin permisos' end

    local ftype = Config.FranchiseTypes[franchise.type]
    if not ftype then return false end

    -- Check max employees
    local currentCount = MySQL.scalar.await('SELECT COUNT(*) FROM dr_franchise_employees WHERE franchise_id = ?', { franchiseId })
    if currentCount >= ftype.maxEmployees then
        return false, ('Máximo de empleados alcanzado (%d/%d)'):format(currentCount, ftype.maxEmployees)
    end

    -- Check role restrictions
    local roleData = Config.Employees.Roles[role]
    if not roleData then return false, 'Rol no válido' end
    if roleData.restrictedTo then
        local allowed = false
        for _, t in ipairs(roleData.restrictedTo) do
            if t == franchise.type then allowed = true break end
        end
        if not allowed then return false, 'Este rol no está disponible para este tipo de negocio' end
    end

    -- Check hire cost
    local cost = Config.Employees.HireCost
    if franchise.vault < cost then
        return false, ('Necesitas $%s en la caja fuerte'):format(lib.math.groupdigits(cost))
    end

    -- Generate NPC name
    local firstNames = Config.Employees.Names.first
    local lastNames = Config.Employees.Names.last
    local npcName = firstNames[math.random(#firstNames)] .. ' ' .. lastNames[math.random(#lastNames)]

    -- Deduct cost from vault
    franchise.vault = franchise.vault - cost
    MySQL.update('UPDATE dr_franchises SET money_vault = ? WHERE id = ?', { franchise.vault, franchiseId })

    local empId = MySQL.insert.await(
        'INSERT INTO dr_franchise_employees (franchise_id, npc_name, role, skill_level, salary, morale) VALUES (?, ?, ?, ?, ?, ?)',
        { franchiseId, npcName, role, 1, roleData.baseSalary, 75 }
    )

    -- Recalculate expenses
    local newExpenses = MySQL.scalar.await(
        'SELECT COALESCE(SUM(salary), 0) FROM dr_franchise_employees WHERE franchise_id = ?', { franchiseId }
    )
    local loc = Config.Locations[franchise.locationId]
    local totalExpenses = (ftype.dailyBaseCost or 1000) + newExpenses + (loc and loc.rent or 0)
    franchise.dailyExpenses = totalExpenses
    MySQL.update('UPDATE dr_franchises SET daily_expenses = ? WHERE id = ?', { totalExpenses, franchiseId })

    MySQL.insert('INSERT INTO dr_franchise_transactions (franchise_id, type, amount, description) VALUES (?, ?, ?, ?)',
        { franchiseId, 'hire', -cost, ('Contratación: %s (%s)'):format(npcName, roleData.label) })

    TriggerClientEvent('ox_lib:notify', source, {
        title = 'Empleado Contratado',
        description = ('%s ha sido contratado como %s'):format(npcName, roleData.label),
        type = 'success',
    })

    return true, { id = empId, npc_name = npcName, role = role, skill_level = 1, salary = roleData.baseSalary, morale = 75 }
end)

-- ============ FIRE EMPLOYEE ============

lib.callback.register('dr-franchises:server:fireEmployee', function(source, franchiseId, employeeId)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false end

    local franchise = exports['dr-franchises']:GetFranchise(franchiseId)
    if not franchise or franchise.owner ~= Player.PlayerData.citizenid then return false end

    local emp = MySQL.single.await('SELECT * FROM dr_franchise_employees WHERE id = ? AND franchise_id = ?', { employeeId, franchiseId })
    if not emp then return false, 'Empleado no encontrado' end

    local penalty = Config.Employees.FirePenalty
    franchise.vault = franchise.vault - penalty
    MySQL.update('UPDATE dr_franchises SET money_vault = ? WHERE id = ?', { franchise.vault, franchiseId })

    MySQL.update('DELETE FROM dr_franchise_employees WHERE id = ?', { employeeId })

    MySQL.insert('INSERT INTO dr_franchise_transactions (franchise_id, type, amount, description) VALUES (?, ?, ?, ?)',
        { franchiseId, 'fire', -penalty, ('Despido: %s (indemnización)'):format(emp.npc_name) })

    TriggerClientEvent('ox_lib:notify', source, {
        title = 'Empleado Despedido',
        description = ('%s ha sido despedido (-$%s indemnización)'):format(emp.npc_name, lib.math.groupdigits(penalty)),
        type = 'warning',
    })

    return true
end)

-- ============ TRAIN EMPLOYEE ============

lib.callback.register('dr-franchises:server:trainEmployee', function(source, franchiseId, employeeId)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false end

    local franchise = exports['dr-franchises']:GetFranchise(franchiseId)
    if not franchise or franchise.owner ~= Player.PlayerData.citizenid then return false end

    local emp = MySQL.single.await('SELECT * FROM dr_franchise_employees WHERE id = ? AND franchise_id = ?', { employeeId, franchiseId })
    if not emp then return false, 'Empleado no encontrado' end
    if emp.skill_level >= Config.Employees.MaxSkillLevel then return false, 'Ya tiene nivel máximo' end

    local cost = Config.Employees.TrainingCostPerLevel * emp.skill_level
    if franchise.vault < cost then return false, 'Fondos insuficientes en caja fuerte' end

    franchise.vault = franchise.vault - cost
    MySQL.update('UPDATE dr_franchises SET money_vault = ? WHERE id = ?', { franchise.vault, franchiseId })

    local newLevel = emp.skill_level + 1
    local roleData = Config.Employees.Roles[emp.role]
    local newSalary = math.floor(roleData.baseSalary * (1 + (newLevel - 1) * 0.15))

    MySQL.update('UPDATE dr_franchise_employees SET skill_level = ?, salary = ? WHERE id = ?',
        { newLevel, newSalary, employeeId })

    MySQL.insert('INSERT INTO dr_franchise_transactions (franchise_id, type, amount, description) VALUES (?, ?, ?, ?)',
        { franchiseId, 'training', -cost, ('Entrenamiento: %s → Nivel %d'):format(emp.npc_name, newLevel) })

    TriggerClientEvent('ox_lib:notify', source, {
        title = 'Empleado Entrenado',
        description = ('%s ahora es nivel %d'):format(emp.npc_name, newLevel),
        type = 'success',
    })

    return true, newLevel
end)

-- ============ BOOST MORALE ============

lib.callback.register('dr-franchises:server:boostMorale', function(source, franchiseId, employeeId)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return false end

    local franchise = exports['dr-franchises']:GetFranchise(franchiseId)
    if not franchise or franchise.owner ~= Player.PlayerData.citizenid then return false end

    local cost = Config.Employees.BonusCost
    if franchise.vault < cost then return false, 'Fondos insuficientes' end

    franchise.vault = franchise.vault - cost
    MySQL.update('UPDATE dr_franchises SET money_vault = ? WHERE id = ?', { franchise.vault, franchiseId })

    local newMorale = MySQL.scalar.await(
        'SELECT LEAST(100, morale + ?) FROM dr_franchise_employees WHERE id = ? AND franchise_id = ?',
        { Config.Employees.MoraleBoostFromBonus, employeeId, franchiseId }
    )
    MySQL.update('UPDATE dr_franchise_employees SET morale = LEAST(100, morale + ?) WHERE id = ? AND franchise_id = ?',
        { Config.Employees.MoraleBoostFromBonus, employeeId, franchiseId })

    MySQL.insert('INSERT INTO dr_franchise_transactions (franchise_id, type, amount, description) VALUES (?, ?, ?, ?)',
        { franchiseId, 'bonus', -cost, 'Bono de moral a empleado' })

    return true, newMorale or 75
end)
