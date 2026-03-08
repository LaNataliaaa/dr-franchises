-- =============================================
-- dr-franchises | Client: Main & Menus
-- =============================================
local QBCore = exports['qb-core']:GetCoreObject()
local PlayerData = {}
local MyFranchises = {}

-- ============ INIT ============

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
    Wait(2000)
    SetupBlips()
    SetupFranchiseOffice()
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
    MyFranchises = {}
end)

AddEventHandler('onResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    PlayerData = QBCore.Functions.GetPlayerData()
    Wait(1000)
    SetupBlips()
    SetupFranchiseOffice()
end)

-- ============ BLIPS ============

local blips = {}

function SetupBlips()
    for _, b in ipairs(blips) do RemoveBlip(b) end
    blips = {}

    -- Franchise office blip
    local officeBlip = AddBlipForCoord(Config.FranchiseOffice.coords)
    SetBlipSprite(officeBlip, Config.FranchiseOffice.blip.sprite)
    SetBlipDisplay(officeBlip, 4)
    SetBlipScale(officeBlip, Config.FranchiseOffice.blip.scale)
    SetBlipColour(officeBlip, Config.FranchiseOffice.blip.color)
    SetBlipAsShortRange(officeBlip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(Config.FranchiseOffice.blip.label)
    EndTextCommandSetBlipName(officeBlip)
    blips[#blips+1] = officeBlip

    -- Active franchise blips
    local allFranchises = lib.callback.await('dr-franchises:server:getAllFranchises', false)
    if allFranchises then
        for _, franchise in ipairs(allFranchises) do
            local loc = Config.Locations[franchise.locationId]
            local ftype = Config.FranchiseTypes[franchise.type]
            if loc and ftype then
                local b = AddBlipForCoord(loc.coords.x, loc.coords.y, loc.coords.z)
                SetBlipSprite(b, ftype.blipSprite)
                SetBlipDisplay(b, 4)
                SetBlipScale(b, 0.7)
                SetBlipColour(b, ftype.blipColor)
                SetBlipAsShortRange(b, true)
                BeginTextCommandSetBlipName('STRING')
                AddTextComponentSubstringPlayerName(franchise.name)
                EndTextCommandSetBlipName(b)
                blips[#blips+1] = b
            end
        end
    end
end

RegisterNetEvent('dr-franchises:client:refreshBlips', function()
    SetupBlips()
end)

-- ============ FRANCHISE OFFICE (BUY) ============

function SetupFranchiseOffice()
    local office = Config.FranchiseOffice
    exports['qb-target']:AddBoxZone('franchise_office', office.coords, 2.0, 2.0, {
        name = 'franchise_office',
        heading = office.heading,
        debugPoly = Config.Debug,
        minZ = office.coords.z - 1.0,
        maxZ = office.coords.z + 2.0,
    }, {
        options = {
            {
                type = 'client',
                event = 'dr-franchises:client:openOffice',
                icon = 'fas fa-building',
                label = 'Oficina de Franquicias',
            },
        },
        distance = 2.5,
    })
end

RegisterNetEvent('dr-franchises:client:openOffice', function()
    local options = {
        {
            title = '🏪 Comprar Franquicia',
            description = 'Explora las franquicias disponibles',
            icon = 'fa-cart-shopping',
            onSelect = function() OpenBuyMenu() end,
        },
        {
            title = '📊 Mis Franquicias',
            description = 'Gestiona tus negocios',
            icon = 'fa-briefcase',
            onSelect = function() OpenMyFranchises() end,
        },
        {
            title = '🏆 Ranking de Negocios',
            description = 'Ve los mejores negocios de la ciudad',
            icon = 'fa-trophy',
            onSelect = function() OpenRanking() end,
        },
    }

    lib.registerContext({
        id = 'franchise_office_menu',
        title = '🏢 Oficina de Franquicias',
        options = options,
    })
    lib.showContext('franchise_office_menu')
end)

-- ============ BUY FRANCHISE ============

function OpenBuyMenu()
    local options = {}

    for typeId, ftype in pairs(Config.FranchiseTypes) do
        options[#options+1] = {
            title = ftype.label,
            description = ('%s\n💰 Precio: $%s | 👥 Max empleados: %d'):format(
                ftype.description,
                lib.math.groupdigits(ftype.buyPrice),
                ftype.maxEmployees
            ),
            icon = ftype.icon,
            onSelect = function()
                OpenLocationSelection(typeId)
            end,
        }
    end

    lib.registerContext({
        id = 'franchise_buy_menu',
        title = '🏪 Comprar Franquicia',
        menu = 'franchise_office_menu',
        options = options,
    })
    lib.showContext('franchise_buy_menu')
end

function OpenLocationSelection(franchiseType)
    local locations = lib.callback.await('dr-franchises:server:getAvailableLocations', false)
    local options = {}

    for _, loc in ipairs(locations or {}) do
        if loc.type == franchiseType then
            options[#options+1] = {
                title = loc.label,
                description = ('📍 Alquiler diario: $%s'):format(lib.math.groupdigits(loc.rent)),
                icon = 'fa-map-pin',
                onSelect = function()
                    local input = lib.inputDialog('Nombre de tu Franquicia', {
                        { type = 'input', label = 'Nombre del Negocio', required = true, min = 3, max = 50 },
                    })
                    if input and input[1] then
                        local success, result = lib.callback.await('dr-franchises:server:purchaseFranchise', false, franchiseType, loc.id, input[1])
                        if not success then
                            lib.notify({ title = 'Error', description = result, type = 'error' })
                        end
                    end
                end,
            }
        end
    end

    if #options == 0 then
        options[#options+1] = {
            title = 'No hay ubicaciones disponibles',
            description = 'Todas las ubicaciones para este tipo están ocupadas',
            icon = 'fa-circle-xmark',
            disabled = true,
        }
    end

    lib.registerContext({
        id = 'franchise_location_menu',
        title = '📍 Seleccionar Ubicación',
        menu = 'franchise_buy_menu',
        options = options,
    })
    lib.showContext('franchise_location_menu')
end

-- ============ MY FRANCHISES ============

function OpenMyFranchises()
    local franchises = lib.callback.await('dr-franchises:server:getMyFranchises', false)
    local options = {}

    if not franchises or #franchises == 0 then
        options[#options+1] = {
            title = 'No tienes franquicias',
            description = 'Compra tu primera franquicia en la oficina',
            icon = 'fa-circle-info',
            disabled = true,
        }
    else
        for _, f in ipairs(franchises) do
            local ftype = Config.FranchiseTypes[f.type]
            local status = f.isOpen and '🟢 Abierto' or '🔴 Cerrado'
            options[#options+1] = {
                title = ('%s %s'):format(f.name, status),
                description = ('Nivel %d | ⭐ Rep: %d | 💰 Caja: $%s'):format(f.level, f.reputation, lib.math.groupdigits(f.vault)),
                icon = ftype and ftype.icon or 'fa-store',
                onSelect = function()
                    OpenFranchiseManagement(f.id)
                end,
            }
        end
    end

    lib.registerContext({
        id = 'my_franchises_menu',
        title = '📊 Mis Franquicias',
        menu = 'franchise_office_menu',
        options = options,
    })
    lib.showContext('my_franchises_menu')
end

-- ============ FRANCHISE MANAGEMENT ============

function OpenFranchiseManagement(franchiseId)
    local data = lib.callback.await('dr-franchises:server:getFranchiseDetails', false, franchiseId)
    if not data then return lib.notify({ title = 'Error', description = 'No se pudo cargar datos', type = 'error' }) end

    local f = data.franchise
    local ftype = Config.FranchiseTypes[f.type]
    local status = f.isOpen and '🟢 Abierto' or '🔴 Cerrado'

    local options = {
        {
            title = status .. ' — Cambiar Estado',
            description = f.isOpen and 'Cerrar el negocio temporalmente' or 'Abrir el negocio al público',
            icon = f.isOpen and 'fa-door-open' or 'fa-door-closed',
            onSelect = function()
                lib.callback.await('dr-franchises:server:toggleOpen', false, franchiseId)
                Wait(300)
                OpenFranchiseManagement(franchiseId)
            end,
        },
        {
            title = ('💰 Caja Fuerte: $%s'):format(lib.math.groupdigits(f.vault)),
            description = ('Gastos diarios: $%s'):format(lib.math.groupdigits(data.dailyExpenses)),
            icon = 'fa-vault',
            onSelect = function() OpenVaultMenu(franchiseId) end,
        },
        {
            title = ('👥 Empleados (%d)'):format(#data.employees),
            description = 'Gestiona tu plantilla',
            icon = 'fa-users',
            onSelect = function() OpenEmployeeMenu(franchiseId, data.employees) end,
        },
        {
            title = ('📦 Inventario (%d items)'):format(#data.inventory),
            description = 'Gestiona el stock de tu negocio',
            icon = 'fa-boxes-stacked',
            onSelect = function() OpenInventoryMenu(franchiseId, data.inventory) end,
        },
        {
            title = '⬆️ Mejoras',
            description = 'Mejora tu negocio',
            icon = 'fa-arrow-up',
            onSelect = function() OpenUpgradeMenu(franchiseId, data.upgrades, f.type) end,
        },
        {
            title = ('📢 Publicidad (%d activas)'):format(#data.ads),
            description = 'Lanza campañas publicitarias',
            icon = 'fa-bullhorn',
            onSelect = function() OpenAdMenu(franchiseId) end,
        },
        {
            title = ('⭐ Reseñas (%.1f/5.0 — %d reseñas)'):format(data.avgRating, #data.reviews),
            description = 'Ve lo que dicen tus clientes',
            icon = 'fa-star',
            onSelect = function() OpenReviewsMenu(franchiseId, data.reviews, data.avgRating) end,
        },
        {
            title = '📈 Panel de Control',
            description = 'Estadísticas y transacciones',
            icon = 'fa-chart-line',
            onSelect = function()
                SendNUIMessage({
                    action = 'openDashboard',
                    franchise = f,
                    transactions = data.transactions,
                    employees = data.employees,
                    avgRating = data.avgRating,
                })
                SetNuiFocus(true, true)
            end,
        },
        {
            title = '💸 Vender Franquicia',
            description = ('Recibe ~$%s (60%% + caja fuerte)'):format(lib.math.groupdigits(math.floor(ftype.buyPrice * 0.6) + f.vault)),
            icon = 'fa-hand-holding-dollar',
            onSelect = function()
                local confirm = lib.alertDialog({
                    header = '¿Vender franquicia?',
                    content = ('¿Estás seguro de vender **%s**? Esta acción no se puede deshacer.'):format(f.name),
                    centered = true,
                    cancel = true,
                })
                if confirm == 'confirm' then
                    lib.callback.await('dr-franchises:server:sellFranchise', false, franchiseId)
                end
            end,
        },
    }

    lib.registerContext({
        id = 'franchise_manage_' .. franchiseId,
        title = ('🏢 %s (Nivel %d)'):format(f.name, f.level),
        menu = 'my_franchises_menu',
        options = options,
    })
    lib.showContext('franchise_manage_' .. franchiseId)
end

-- ============ VAULT MENU ============

function OpenVaultMenu(franchiseId)
    local options = {
        {
            title = '💵 Depositar Efectivo',
            icon = 'fa-arrow-down',
            onSelect = function()
                local input = lib.inputDialog('Depositar en Caja Fuerte', {
                    { type = 'number', label = 'Cantidad ($)', min = 1 },
                })
                if input and input[1] then
                    local ok, newVault = lib.callback.await('dr-franchises:server:vaultAction', false, franchiseId, 'deposit', input[1])
                    if not ok then lib.notify({ title = 'Error', description = newVault, type = 'error' }) end
                end
            end,
        },
        {
            title = '💰 Retirar Efectivo',
            icon = 'fa-arrow-up',
            onSelect = function()
                local input = lib.inputDialog('Retirar de Caja Fuerte', {
                    { type = 'number', label = 'Cantidad ($)', min = 1 },
                })
                if input and input[1] then
                    local ok, newVault = lib.callback.await('dr-franchises:server:vaultAction', false, franchiseId, 'withdraw', input[1])
                    if not ok then lib.notify({ title = 'Error', description = newVault, type = 'error' }) end
                end
            end,
        },
    }

    lib.registerContext({
        id = 'franchise_vault_' .. franchiseId,
        title = '💰 Caja Fuerte',
        menu = 'franchise_manage_' .. franchiseId,
        options = options,
    })
    lib.showContext('franchise_vault_' .. franchiseId)
end

-- ============ EMPLOYEE MENU ============

function OpenEmployeeMenu(franchiseId, employees)
    local options = {
        {
            title = '➕ Contratar Empleado',
            description = ('Costo: $%s'):format(lib.math.groupdigits(Config.Employees.HireCost)),
            icon = 'fa-user-plus',
            onSelect = function() OpenHireMenu(franchiseId) end,
        },
    }

    for _, emp in ipairs(employees) do
        local roleData = Config.Employees.Roles[emp.role]
        local moralLabel = 'Normal'
        local moralColor = '#ffcc00'
        for _, ml in ipairs(Config.Employees.MoraleLevels) do
            if emp.morale >= ml.min and emp.morale <= ml.max then
                moralLabel = ml.label
                moralColor = ml.color
                break
            end
        end

        options[#options+1] = {
            title = ('%s — %s'):format(emp.npc_name, roleData and roleData.label or emp.role),
            description = ('Nivel %d | 💰 $%s/día | Moral: %s (%d%%)'):format(
                emp.skill_level, lib.math.groupdigits(emp.salary), moralLabel, emp.morale
            ),
            icon = 'fa-user',
            onSelect = function() OpenEmployeeActions(franchiseId, emp) end,
        }
    end

    lib.registerContext({
        id = 'franchise_employees_' .. franchiseId,
        title = '👥 Empleados',
        menu = 'franchise_manage_' .. franchiseId,
        options = options,
    })
    lib.showContext('franchise_employees_' .. franchiseId)
end

function OpenHireMenu(franchiseId)
    local franchise = lib.callback.await('dr-franchises:server:getFranchiseDetails', false, franchiseId)
    if not franchise then return end

    local options = {}
    for roleId, role in pairs(Config.Employees.Roles) do
        local restricted = false
        if role.restrictedTo then
            restricted = true
            for _, t in ipairs(role.restrictedTo) do
                if t == franchise.franchise.type then restricted = false break end
            end
        end

        if not restricted then
            options[#options+1] = {
                title = role.label,
                description = ('Salario base: $%s/día | Efecto: %s'):format(lib.math.groupdigits(role.baseSalary), role.effect),
                icon = 'fa-user-plus',
                onSelect = function()
                    local ok, result = lib.callback.await('dr-franchises:server:hireEmployee', false, franchiseId, roleId)
                    if not ok then lib.notify({ title = 'Error', description = result, type = 'error' }) end
                end,
            }
        end
    end

    lib.registerContext({
        id = 'franchise_hire_' .. franchiseId,
        title = '➕ Contratar Empleado',
        menu = 'franchise_employees_' .. franchiseId,
        options = options,
    })
    lib.showContext('franchise_hire_' .. franchiseId)
end

function OpenEmployeeActions(franchiseId, emp)
    local options = {
        {
            title = '📚 Entrenar',
            description = ('Costo: $%s — Sube a nivel %d'):format(
                lib.math.groupdigits(Config.Employees.TrainingCostPerLevel * emp.skill_level),
                emp.skill_level + 1
            ),
            icon = 'fa-graduation-cap',
            onSelect = function()
                local ok, result = lib.callback.await('dr-franchises:server:trainEmployee', false, franchiseId, emp.id)
                if not ok then lib.notify({ title = 'Error', description = result, type = 'error' }) end
            end,
        },
        {
            title = '🎁 Dar Bono (Moral)',
            description = ('Costo: $%s — +%d%% moral'):format(
                lib.math.groupdigits(Config.Employees.BonusCost),
                Config.Employees.MoraleBoostFromBonus
            ),
            icon = 'fa-gift',
            onSelect = function()
                local ok = lib.callback.await('dr-franchises:server:boostMorale', false, franchiseId, emp.id)
                if not ok then lib.notify({ title = 'Error', description = 'Fondos insuficientes', type = 'error' }) end
            end,
        },
        {
            title = '🚫 Despedir',
            description = ('Indemnización: $%s'):format(lib.math.groupdigits(Config.Employees.FirePenalty)),
            icon = 'fa-user-minus',
            onSelect = function()
                local confirm = lib.alertDialog({
                    header = '¿Despedir empleado?',
                    content = ('¿Despedir a **%s**? Pagarás $%s de indemnización.'):format(emp.npc_name, lib.math.groupdigits(Config.Employees.FirePenalty)),
                    centered = true,
                    cancel = true,
                })
                if confirm == 'confirm' then
                    lib.callback.await('dr-franchises:server:fireEmployee', false, franchiseId, emp.id)
                end
            end,
        },
    }

    lib.registerContext({
        id = 'franchise_emp_actions_' .. emp.id,
        title = ('👤 %s'):format(emp.npc_name),
        menu = 'franchise_employees_' .. franchiseId,
        options = options,
    })
    lib.showContext('franchise_emp_actions_' .. emp.id)
end

-- ============ INVENTORY MENU ============

function OpenInventoryMenu(franchiseId, inventory)
    local options = {
        {
            title = '📥 Añadir Stock',
            description = 'Transfiere items de tu inventario al negocio',
            icon = 'fa-plus',
            onSelect = function()
                local input = lib.inputDialog('Añadir Stock', {
                    { type = 'input', label = 'Nombre del Item', required = true },
                    { type = 'number', label = 'Cantidad', min = 1 },
                })
                if input and input[1] and input[2] then
                    local ok, msg = lib.callback.await('dr-franchises:server:restockItem', false, franchiseId, input[1], input[2])
                    if not ok then lib.notify({ title = 'Error', description = msg, type = 'error' }) end
                end
            end,
        },
    }

    for _, item in ipairs(inventory) do
        options[#options+1] = {
            title = ('%s x%d'):format(item.item_name, item.quantity),
            description = ('Precio venta: $%s'):format(lib.math.groupdigits(item.sell_price)),
            icon = 'fa-box',
            onSelect = function()
                local input = lib.inputDialog('Cambiar Precio', {
                    { type = 'number', label = 'Nuevo precio de venta ($)', default = item.sell_price, min = 1 },
                })
                if input and input[1] then
                    lib.callback.await('dr-franchises:server:setItemPrice', false, franchiseId, item.item_name, input[1])
                    lib.notify({ title = 'Precio Actualizado', type = 'success' })
                end
            end,
        }
    end

    lib.registerContext({
        id = 'franchise_inventory_' .. franchiseId,
        title = '📦 Inventario',
        menu = 'franchise_manage_' .. franchiseId,
        options = options,
    })
    lib.showContext('franchise_inventory_' .. franchiseId)
end

-- ============ UPGRADE MENU ============

function OpenUpgradeMenu(franchiseId, currentUpgrades, franchiseType)
    local upgradeMap = {}
    for _, u in ipairs(currentUpgrades) do
        upgradeMap[u.upgrade_type] = u.level
    end

    local options = {}
    for upgradeId, upgrade in pairs(Config.Upgrades) do
        local restricted = false
        if upgrade.restrictedTo then
            restricted = true
            for _, t in ipairs(upgrade.restrictedTo) do
                if t == franchiseType then restricted = false break end
            end
        end

        if not restricted then
            local currentLvl = upgradeMap[upgradeId] or 0
            local nextCost = upgrade.costs[currentLvl + 1]

            options[#options+1] = {
                title = ('%s (Nivel %d/%d)'):format(upgrade.label, currentLvl, upgrade.maxLevel),
                description = nextCost and ('Siguiente nivel: $%s — %s'):format(lib.math.groupdigits(nextCost), upgrade.description)
                    or '✅ Nivel máximo alcanzado',
                icon = upgrade.icon,
                disabled = not nextCost,
                onSelect = nextCost and function()
                    local ok, result = lib.callback.await('dr-franchises:server:purchaseUpgrade', false, franchiseId, upgradeId)
                    if not ok then lib.notify({ title = 'Error', description = result, type = 'error' }) end
                end or nil,
            }
        end
    end

    lib.registerContext({
        id = 'franchise_upgrades_' .. franchiseId,
        title = '⬆️ Mejoras',
        menu = 'franchise_manage_' .. franchiseId,
        options = options,
    })
    lib.showContext('franchise_upgrades_' .. franchiseId)
end

-- ============ ADVERTISING MENU ============

function OpenAdMenu(franchiseId)
    local options = {}

    for adId, ad in pairs(Config.Advertising.Types) do
        options[#options+1] = {
            title = ad.label,
            description = ('$%s | %dh | +%d%% clientes'):format(
                lib.math.groupdigits(ad.cost), ad.duration, math.floor((ad.customerBonus - 1) * 100)
            ),
            icon = ad.icon,
            onSelect = function()
                local ok, msg = lib.callback.await('dr-franchises:server:launchAd', false, franchiseId, adId)
                if not ok then lib.notify({ title = 'Error', description = msg, type = 'error' }) end
            end,
        }
    end

    lib.registerContext({
        id = 'franchise_ads_' .. franchiseId,
        title = '📢 Publicidad',
        menu = 'franchise_manage_' .. franchiseId,
        options = options,
    })
    lib.showContext('franchise_ads_' .. franchiseId)
end

-- ============ REVIEWS MENU ============

function OpenReviewsMenu(franchiseId, reviews, avgRating)
    local options = {
        {
            title = ('Valoración Media: %.1f / 5.0 ⭐'):format(avgRating),
            icon = 'fa-star',
            disabled = true,
        },
    }

    for _, review in ipairs(reviews) do
        local stars = string.rep('⭐', review.rating)
        options[#options+1] = {
            title = stars,
            description = review.comment or 'Sin comentario',
            icon = review.npc_reviewer == 1 and 'fa-robot' or 'fa-user',
            disabled = true,
        }
    end

    lib.registerContext({
        id = 'franchise_reviews_' .. franchiseId,
        title = '⭐ Reseñas',
        menu = 'franchise_manage_' .. franchiseId,
        options = options,
    })
    lib.showContext('franchise_reviews_' .. franchiseId)
end

-- ============ RANKING ============

function OpenRanking()
    local ranking = lib.callback.await('dr-franchises:server:getRanking', false)
    local options = {}

    for i, r in ipairs(ranking or {}) do
        local ftype = Config.FranchiseTypes[r.franchise_type]
        options[#options+1] = {
            title = ('#%d — %s'):format(i, r.name),
            description = ('Tipo: %s | Nivel %d | ⭐ %.1f (%d reseñas) | Rep: %d'):format(
                ftype and ftype.label or r.franchise_type, r.level,
                r.avg_rating or 0, r.review_count or 0, r.reputation
            ),
            icon = i <= 3 and 'fa-trophy' or (ftype and ftype.icon or 'fa-store'),
            disabled = true,
        }
    end

    if #options == 0 then
        options[#options+1] = { title = 'No hay franquicias activas', icon = 'fa-circle-info', disabled = true }
    end

    lib.registerContext({
        id = 'franchise_ranking',
        title = '🏆 Ranking de Negocios',
        menu = 'franchise_office_menu',
        options = options,
    })
    lib.showContext('franchise_ranking')
end

-- ============ NUI CALLBACK ============

RegisterNUICallback('closeDashboard', function(_, cb)
    SetNuiFocus(false, false)
    cb('ok')
end)
