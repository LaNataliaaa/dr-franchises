Config.Employees = {
    Roles = {
        ['cashier'] = {
            label = 'Cajero/a',
            baseSalary = 500,
            skillMultiplier = 1.0,
            effect = 'sales_speed',
            effectBonus = 0.1, -- +10% velocidad ventas por nivel
        },
        ['manager'] = {
            label = 'Gerente',
            baseSalary = 1200,
            skillMultiplier = 1.5,
            effect = 'all_efficiency',
            effectBonus = 0.05,
        },
        ['security'] = {
            label = 'Seguridad',
            baseSalary = 800,
            skillMultiplier = 1.2,
            effect = 'robbery_protection',
            effectBonus = 0.15,
        },
        ['cleaner'] = {
            label = 'Limpieza',
            baseSalary = 400,
            skillMultiplier = 0.8,
            effect = 'reputation_decay',
            effectBonus = -0.1, -- reduce decaimiento de reputación
        },
        ['chef'] = {
            label = 'Chef',
            baseSalary = 900,
            skillMultiplier = 1.3,
            effect = 'product_quality',
            effectBonus = 0.12,
            restrictedTo = {'restaurant', 'nightclub'},
        },
        ['technician'] = {
            label = 'Técnico',
            baseSalary = 1000,
            skillMultiplier = 1.4,
            effect = 'repair_quality',
            effectBonus = 0.15,
            restrictedTo = {'mechanic', 'electronics'},
        },
    },

    -- Nombres NPC aleatorios
    Names = {
        first = {
            'Carlos', 'María', 'Juan', 'Ana', 'Pedro', 'Laura', 'Miguel', 'Sofía',
            'Diego', 'Valentina', 'Andrés', 'Camila', 'Luis', 'Isabella', 'José',
            'Daniela', 'Fernando', 'Lucía', 'Roberto', 'Elena', 'Alejandro', 'Paula',
            'Ricardo', 'Natalia', 'Gabriel', 'Carmen', 'Santiago', 'Rosa', 'Marcos', 'Eva',
        },
        last = {
            'García', 'Rodríguez', 'Martínez', 'López', 'González', 'Hernández',
            'Pérez', 'Sánchez', 'Ramírez', 'Torres', 'Flores', 'Rivera', 'Gómez',
            'Díaz', 'Cruz', 'Morales', 'Ortiz', 'Reyes', 'Gutiérrez', 'Ruiz',
        },
    },

    -- Moral y su impacto
    MoraleLevels = {
        { min = 0, max = 20, label = 'Muy Baja', color = '#ff0000', productivityMult = 0.5, quitChance = 0.15 },
        { min = 21, max = 40, label = 'Baja', color = '#ff6600', productivityMult = 0.7, quitChance = 0.08 },
        { min = 41, max = 60, label = 'Normal', color = '#ffcc00', productivityMult = 1.0, quitChance = 0.02 },
        { min = 61, max = 80, label = 'Alta', color = '#66cc00', productivityMult = 1.15, quitChance = 0.0 },
        { min = 81, max = 100, label = 'Excelente', color = '#00ff00', productivityMult = 1.3, quitChance = 0.0 },
    },

    HireCost = 2000,
    FirePenalty = 5000,
    MaxSkillLevel = 10,
    TrainingCostPerLevel = 1500,
    MoraleDecayPerDay = 3,
    MoraleBoostFromBonus = 15,
    BonusCost = 1000,
}

Config.Upgrades = {
    ['interior'] = {
        label = 'Mejora de Interior',
        icon = 'fa-couch',
        maxLevel = 5,
        costs = { 15000, 30000, 60000, 120000, 250000 },
        effects = {
            { type = 'customer_attraction', value = 0.1 },
        },
        description = 'Mejora el aspecto del local para atraer más clientes',
    },
    ['equipment'] = {
        label = 'Equipamiento',
        icon = 'fa-gears',
        maxLevel = 5,
        costs = { 20000, 45000, 90000, 180000, 350000 },
        effects = {
            { type = 'production_speed', value = 0.15 },
        },
        description = 'Mejor equipamiento para producir más rápido',
    },
    ['storage'] = {
        label = 'Almacén',
        icon = 'fa-warehouse',
        maxLevel = 5,
        costs = { 10000, 25000, 50000, 100000, 200000 },
        effects = {
            { type = 'max_inventory', value = 50 },
        },
        description = 'Amplía la capacidad de almacenamiento',
    },
    ['security_system'] = {
        label = 'Sistema de Seguridad',
        icon = 'fa-shield-halved',
        maxLevel = 3,
        costs = { 25000, 75000, 200000 },
        effects = {
            { type = 'robbery_protection', value = 0.25 },
        },
        description = 'Protege tu negocio contra robos',
    },
    ['marketing'] = {
        label = 'Marketing Digital',
        icon = 'fa-bullhorn',
        maxLevel = 3,
        costs = { 15000, 40000, 100000 },
        effects = {
            { type = 'ad_effectiveness', value = 0.2 },
        },
        description = 'Mejora la efectividad de tus campañas publicitarias',
    },
    ['vip_area'] = {
        label = 'Zona VIP',
        icon = 'fa-crown',
        maxLevel = 3,
        costs = { 50000, 150000, 400000 },
        effects = {
            { type = 'premium_income', value = 0.2 },
        },
        description = 'Añade una zona VIP con ingresos premium',
        restrictedTo = {'restaurant', 'nightclub'},
    },
}

Config.Advertising = {
    Types = {
        ['flyers'] = {
            label = 'Folletos',
            icon = 'fa-newspaper',
            cost = 2000,
            duration = 12,
            customerBonus = 1.1,
            description = 'Reparte folletos por la zona (+10% clientes, 12h)',
        },
        ['social_media'] = {
            label = 'Redes Sociales',
            icon = 'fa-hashtag',
            cost = 5000,
            duration = 24,
            customerBonus = 1.25,
            description = 'Campaña en redes sociales (+25% clientes, 24h)',
        },
        ['radio'] = {
            label = 'Anuncio de Radio',
            icon = 'fa-radio',
            cost = 15000,
            duration = 48,
            customerBonus = 1.4,
            description = 'Anuncio en la radio local (+40% clientes, 48h)',
        },
        ['tv'] = {
            label = 'Anuncio de TV',
            icon = 'fa-tv',
            cost = 40000,
            duration = 72,
            customerBonus = 1.6,
            description = 'Spot publicitario en televisión (+60% clientes, 72h)',
        },
        ['celebrity'] = {
            label = 'Influencer / Celebridad',
            icon = 'fa-star',
            cost = 80000,
            duration = 48,
            customerBonus = 2.0,
            description = 'Un influencer promociona tu negocio (+100% clientes, 48h)',
        },
    },
    MaxActiveAds = 3,
}

Config.Competition = {
    Enabled = true,
    SameCategoryRadius = 500.0,
    CompetitionPenalty = 0.05,
    MaxPenalty = 0.25,
    PriceWarThreshold = 0.15,
    RankingUpdateInterval = 30,
}

Config.Bankruptcy = {
    Enabled = true,
    DebtThreshold = -50000,
    WarningThreshold = -20000,
    GracePeriodDays = 3,
    SeizureEnabled = true,
    RecoveryLoanMax = 100000,
    RecoveryLoanInterest = 0.15,
}

Config.NpcCustomers = {
    BasePerHour = 5,
    PeakHours = { 12, 13, 18, 19, 20, 21 },
    PeakMultiplier = 2.0,
    NightMultiplier = 0.3,
    SpendMin = 50,
    SpendMax = 500,
    ReviewChance = 0.1,
}
