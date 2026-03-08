# 🏢 dr-franchises — Dynamic Franchise System

> **Complete franchise management system for QBCore FiveM servers**

[🇪🇸 Español](#-español) | [🇬🇧 English](#-english)

---

## 🇬🇧 English

### Features
- **8 Franchise Types**: Restaurant, Mechanic, 24/7 Store, Clothing, Electronics, Pharmacy, Nightclub, Gas Station
- **NPC Employees**: Hire, train, manage morale — unhappy employees may quit!
- **Customer Simulation**: NPCs visit your business based on time, location, reputation, and advertising
- **Upgrade System**: Interior, Equipment, Storage, Security, Marketing, VIP Area
- **Advertising Campaigns**: Flyers, Social Media, Radio, TV, Celebrity endorsements
- **Competition**: Nearby businesses of the same type reduce your customer flow
- **Bankruptcy System**: Manage your finances or lose everything
- **Review System**: NPC customers leave ratings and comments
- **Business Ranking**: City-wide leaderboard of the best franchises
- **NUI Dashboard**: Visual stats panel with transaction history

### Dependencies
- [qb-core](https://github.com/qbcore-framework/qb-core)
- [ox_lib](https://github.com/overextended/ox_lib)
- [oxmysql](https://github.com/overextended/oxmysql)
- [qb-target](https://github.com/qbcore-framework/qb-target)

### Installation
1. Copy `dr-franchises` to your `resources` folder
2. Run `install.sql` in your database
3. Add `ensure dr-franchises` to your `server.cfg`

### Database Tables
| Table | Purpose |
|-------|---------|
| `dr_franchises` | Main franchise data |
| `dr_franchise_employees` | NPC employee records |
| `dr_franchise_inventory` | Business stock/inventory |
| `dr_franchise_upgrades` | Purchased upgrades |
| `dr_franchise_transactions` | Financial history |
| `dr_franchise_ads` | Active ad campaigns |
| `dr_franchise_reviews` | Customer reviews |

---

## 🇪🇸 Español

### Características
- **8 Tipos de Franquicia**: Restaurante, Taller, Tienda 24/7, Ropa, Electrónica, Farmacia, Club Nocturno, Gasolinera
- **Empleados NPC**: Contrata, entrena, gestiona moral — ¡los empleados descontentos pueden renunciar!
- **Simulación de Clientes**: Los NPCs visitan tu negocio según hora, ubicación, reputación y publicidad
- **Sistema de Mejoras**: Interior, Equipamiento, Almacén, Seguridad, Marketing, Zona VIP
- **Campañas Publicitarias**: Folletos, Redes Sociales, Radio, TV, Influencers
- **Competencia**: Negocios cercanos del mismo tipo reducen tu flujo de clientes
- **Sistema de Bancarrota**: Gestiona tus finanzas o piérdelo todo
- **Sistema de Reseñas**: Los clientes NPC dejan valoraciones y comentarios
- **Ranking de Negocios**: Tabla de clasificación de los mejores negocios
- **Panel NUI**: Dashboard visual con estadísticas e historial

### Dependencias
- [qb-core](https://github.com/qbcore-framework/qb-core)
- [ox_lib](https://github.com/overextended/ox_lib)
- [oxmysql](https://github.com/overextended/oxmysql)
- [qb-target](https://github.com/qbcore-framework/qb-target)

### Instalación
1. Copia `dr-franchises` a tu carpeta `resources`
2. Ejecuta `install.sql` en tu base de datos
3. Añade `ensure dr-franchises` a tu `server.cfg`

---

## 📄 License
MIT — Free to use, modify, and distribute.
