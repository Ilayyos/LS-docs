--[[
    Caitlyn Menu Configuration
    Comprehensive settings for all features and modes

    Sections:
    - Combo Settings
    - Harass Settings
    - Lane Clear Settings
    - Jungle Clear Settings
    - Last Hit Settings
    - Trap (W) Settings
    - Ultimate (R) Settings
    - Anti-Gapcloser Settings
    - Interrupt Settings
    - Drawing Settings
    - Miscellaneous Settings
]]

local Menu = {}

-- Reference to main module
Menu.Caitlyn = nil

-- Menu storage
Menu.Root = nil
Menu.Settings = {}

-- Default configuration values
Menu.Defaults = {
    -- Combo
    combo = {
        useQ = true,
        qOnlyCC = false,
        qMinHitChance = HitChance.High,
        useW = true,
        wOnCC = true,
        wOnImmobile = true,
        useE = true,
        eqCombo = true,
        eqMinDistance = 400,
        eMaxRange = 700,
        useR = false, -- Manual by default
        rExecute = true
    },

    -- Harass
    harass = {
        useQ = true,
        qMinMana = 60,
        qMinHitChance = HitChance.High,
        useE = false,
        eMinMana = 40,
        harassToggle = false
    },

    -- Lane Clear
    laneClear = {
        useQ = true,
        qMinMinions = 3,
        qMinMana = 50,
        useE = false,
        prioritizeCannonWithHeadshot = true
    },

    -- Jungle Clear
    jungleClear = {
        useQ = true,
        useW = true,
        wOnBigMonsters = true,
        useE = false,
        minMana = 30
    },

    -- Last Hit
    lastHit = {
        useQ = true,
        qUnreachableOnly = true,
        qMinMana = 40
    },

    -- Trap Settings (W)
    trap = {
        autoTrap = true,
        trapOnCC = true,
        trapOnTeleport = true,
        trapOnRecall = true,
        trapOnDash = true,
        trapInBrush = true,
        trapZoning = true,
        maxTrapsInArea = 2,
        trapAreaRadius = 300,
        antiTrapWaste = true,
        minTrapDistance = 150
    },

    -- Ultimate Settings (R)
    ultimate = {
        autoR = false,
        rKillsteal = true,
        rMinRange = 1000,
        rMaxRange = 0, -- 0 = use max range
        rCheckCollision = true,
        rBlockableCheck = true,
        rEnemyCountCheck = true,
        rMaxEnemiesNear = 2,
        rNearbyEnemyRange = 1000,
        blockMoveDuringR = true,
        rDamageBuffer = 50, -- Extra damage buffer for execute calculation
        rIndicator = true
    },

    -- Anti-Gapcloser
    antiGapcloser = {
        enabled = true,
        useE = true,
        useW = true,
        onlyDangerous = false,
        targetList = {} -- Per-champion settings
    },

    -- Interrupt
    interrupt = {
        enabled = true,
        useW = true,
        onlyImportant = true,
        targetList = {} -- Per-champion settings
    },

    -- Drawings
    drawings = {
        enabled = true,
        drawQ = true,
        drawQColor = { r = 0, g = 255, b = 255, a = 255 },
        drawW = true,
        drawWColor = { r = 255, g = 255, b = 0, a = 255 },
        drawE = true,
        drawEColor = { r = 255, g = 128, b = 0, a = 255 },
        drawR = true,
        drawRColor = { r = 255, g = 0, b = 0, a = 255 },
        drawRMinimap = true,
        drawTraps = true,
        drawTrapTimer = true,
        drawHeadshotIndicator = true,
        drawHeadshotStacks = true,
        drawRKillable = true,
        drawRDamage = true,
        drawTargetInfo = true,
        drawComboInfo = true,
        onlyWhenReady = true,
        useGlowCircles = true
    },

    -- Miscellaneous
    misc = {
        autoLevelSpells = false,
        levelOrder = { "Q", "E", "W", "Q", "Q", "R", "Q", "E", "Q", "E", "R", "E", "E", "W", "W", "R", "W", "W" },
        skinChanger = false,
        skinId = 0,
        debugMode = false
    }
}

-- Initialize menu
function Menu:Initialize(caitlyn)
    self.Caitlyn = caitlyn
    self.Settings = self:DeepCopy(self.Defaults)
    self:CreateMenu()
end

-- Deep copy utility for defaults
function Menu:DeepCopy(orig)
    local copy
    if type(orig) == 'table' then
        copy = {}
        for k, v in pairs(orig) do
            copy[k] = self:DeepCopy(v)
        end
    else
        copy = orig
    end
    return copy
end

-- Create the complete menu structure
function Menu:CreateMenu()
    self.Root = UI.Menu("caitlyn", "Caitlyn - Sheriff of Piltover")

    self:CreateComboMenu()
    self:CreateHarassMenu()
    self:CreateLaneClearMenu()
    self:CreateJungleClearMenu()
    self:CreateLastHitMenu()
    self:CreateTrapMenu()
    self:CreateUltimateMenu()
    self:CreateAntiGapcloserMenu()
    self:CreateInterruptMenu()
    self:CreateDrawingsMenu()
    self:CreateMiscMenu()
end

-- Combo settings menu
function Menu:CreateComboMenu()
    local combo = self.Root:Menu("combo", "Combo Settings")

    combo:Header("qHeader", "-- Q: Piltover Peacemaker --")
    combo:Checkbox("useQ", "Use Q in Combo", self.Defaults.combo.useQ)
    combo:Checkbox("qOnlyCC", "Only Q on CC'd Targets", self.Defaults.combo.qOnlyCC)
    combo:Dropdown("qMinHitChance", "Q Minimum Hit Chance", 2, {
        "Low", "Medium", "High", "Very High", "Immobile"
    })

    combo:Header("wHeader", "-- W: Yordle Snap Trap --")
    combo:Checkbox("useW", "Use W in Combo", self.Defaults.combo.useW)
    combo:Checkbox("wOnCC", "W on CC'd Targets", self.Defaults.combo.wOnCC)
    combo:Checkbox("wOnImmobile", "W on Immobile Targets", self.Defaults.combo.wOnImmobile)

    combo:Header("eHeader", "-- E: 90 Caliber Net --")
    combo:Checkbox("useE", "Use E in Combo", self.Defaults.combo.useE)
    combo:Checkbox("eqCombo", "Use E-Q Combo", self.Defaults.combo.eqCombo)
    combo:Slider("eqMinDistance", "Min Distance for E-Q Combo", self.Defaults.combo.eqMinDistance, 200, 700, 50)
    combo:Slider("eMaxRange", "Max E Range", self.Defaults.combo.eMaxRange, 300, 750, 50)

    combo:Header("rHeader", "-- R: Ace in the Hole --")
    combo:Checkbox("useR", "Use R in Combo (Manual)", self.Defaults.combo.useR)
    combo:Checkbox("rExecute", "R to Execute Low HP Targets", self.Defaults.combo.rExecute)

    combo:Header("targetHeader", "-- Target Settings --")
    combo:Checkbox("focusHeadshotTarget", "Prioritize Headshot Targets", true)
    combo:Checkbox("focusTrappedTarget", "Prioritize Trapped Targets", true)
end

-- Harass settings menu
function Menu:CreateHarassMenu()
    local harass = self.Root:Menu("harass", "Harass Settings")

    harass:Header("qHeader", "-- Q: Piltover Peacemaker --")
    harass:Checkbox("useQ", "Use Q in Harass", self.Defaults.harass.useQ)
    harass:Slider("qMinMana", "Q Min Mana %", self.Defaults.harass.qMinMana, 0, 100, 5)
    harass:Dropdown("qMinHitChance", "Q Minimum Hit Chance", 2, {
        "Low", "Medium", "High", "Very High", "Immobile"
    })

    harass:Header("eHeader", "-- E: 90 Caliber Net --")
    harass:Checkbox("useE", "Use E in Harass", self.Defaults.harass.useE)
    harass:Slider("eMinMana", "E Min Mana %", self.Defaults.harass.eMinMana, 0, 100, 5)

    harass:Header("toggleHeader", "-- Toggle Settings --")
    harass:Keybind("harassToggle", "Harass Toggle Key", string.byte("H"), true)

    -- Per-champion harass settings
    harass:Header("champHeader", "-- Champion Settings --")
    local enemies = ObjectManager:GetEnemyHeroes()
    for _, enemy in ipairs(enemies) do
        harass:Checkbox("harass_" .. enemy.charName, "Harass: " .. enemy.charName, true)
    end
end

-- Lane clear settings menu
function Menu:CreateLaneClearMenu()
    local laneClear = self.Root:Menu("laneClear", "Lane Clear Settings")

    laneClear:Header("qHeader", "-- Q: Piltover Peacemaker --")
    laneClear:Checkbox("useQ", "Use Q in Lane Clear", self.Defaults.laneClear.useQ)
    laneClear:Slider("qMinMinions", "Q Min Minions", self.Defaults.laneClear.qMinMinions, 1, 7, 1)
    laneClear:Slider("qMinMana", "Q Min Mana %", self.Defaults.laneClear.qMinMana, 0, 100, 5)

    laneClear:Header("eHeader", "-- E: 90 Caliber Net --")
    laneClear:Checkbox("useE", "Use E in Lane Clear", self.Defaults.laneClear.useE)

    laneClear:Header("passiveHeader", "-- Passive Settings --")
    laneClear:Checkbox("prioritizeCannonWithHeadshot", "Prioritize Cannon with Headshot",
        self.Defaults.laneClear.prioritizeCannonWithHeadshot)
end

-- Jungle clear settings menu
function Menu:CreateJungleClearMenu()
    local jungleClear = self.Root:Menu("jungleClear", "Jungle Clear Settings")

    jungleClear:Header("qHeader", "-- Q: Piltover Peacemaker --")
    jungleClear:Checkbox("useQ", "Use Q on Jungle Camps", self.Defaults.jungleClear.useQ)

    jungleClear:Header("wHeader", "-- W: Yordle Snap Trap --")
    jungleClear:Checkbox("useW", "Use W on Jungle Camps", self.Defaults.jungleClear.useW)
    jungleClear:Checkbox("wOnBigMonsters", "W Only on Big Monsters", self.Defaults.jungleClear.wOnBigMonsters)

    jungleClear:Header("eHeader", "-- E: 90 Caliber Net --")
    jungleClear:Checkbox("useE", "Use E on Jungle Camps", self.Defaults.jungleClear.useE)

    jungleClear:Header("manaHeader", "-- Mana Settings --")
    jungleClear:Slider("minMana", "Min Mana %", self.Defaults.jungleClear.minMana, 0, 100, 5)
end

-- Last hit settings menu
function Menu:CreateLastHitMenu()
    local lastHit = self.Root:Menu("lastHit", "Last Hit Settings")

    lastHit:Header("qHeader", "-- Q: Piltover Peacemaker --")
    lastHit:Checkbox("useQ", "Use Q to Last Hit", self.Defaults.lastHit.useQ)
    lastHit:Checkbox("qUnreachableOnly", "Only on Unreachable Minions", self.Defaults.lastHit.qUnreachableOnly)
    lastHit:Slider("qMinMana", "Q Min Mana %", self.Defaults.lastHit.qMinMana, 0, 100, 5)
end

-- Trap settings menu
function Menu:CreateTrapMenu()
    local trap = self.Root:Menu("trap", "Trap Settings (W)")

    trap:Header("autoHeader", "-- Auto Trap --")
    trap:Checkbox("autoTrap", "Enable Auto Trap", self.Defaults.trap.autoTrap)
    trap:Checkbox("trapOnCC", "Trap on CC'd Enemies", self.Defaults.trap.trapOnCC)
    trap:Checkbox("trapOnTeleport", "Trap on Teleport", self.Defaults.trap.trapOnTeleport)
    trap:Checkbox("trapOnRecall", "Trap on Enemy Recall", self.Defaults.trap.trapOnRecall)
    trap:Checkbox("trapOnDash", "Trap at Dash End Position", self.Defaults.trap.trapOnDash)

    trap:Header("strategicHeader", "-- Strategic Trapping --")
    trap:Checkbox("trapInBrush", "Place Traps in Brushes", self.Defaults.trap.trapInBrush)
    trap:Checkbox("trapZoning", "Zone Denial Trapping", self.Defaults.trap.trapZoning)
    trap:Slider("maxTrapsInArea", "Max Traps in Area", self.Defaults.trap.maxTrapsInArea, 1, 5, 1)
    trap:Slider("trapAreaRadius", "Trap Area Radius", self.Defaults.trap.trapAreaRadius, 100, 500, 25)

    trap:Header("safetyHeader", "-- Safety Settings --")
    trap:Checkbox("antiTrapWaste", "Anti-Trap Waste", self.Defaults.trap.antiTrapWaste)
    trap:Slider("minTrapDistance", "Min Distance Between Traps", self.Defaults.trap.minTrapDistance, 50, 300, 25)

    -- CC Types to trap
    trap:Header("ccHeader", "-- CC Types to Trap --")
    trap:Checkbox("trapOnStun", "Trap on Stun", true)
    trap:Checkbox("trapOnSnare", "Trap on Snare/Root", true)
    trap:Checkbox("trapOnKnockup", "Trap on Knockup", true)
    trap:Checkbox("trapOnSuppression", "Trap on Suppression", true)
    trap:Checkbox("trapOnCharm", "Trap on Charm", true)
    trap:Checkbox("trapOnFear", "Trap on Fear", true)
    trap:Checkbox("trapOnTaunt", "Trap on Taunt", true)
    trap:Checkbox("trapOnSleep", "Trap on Sleep", true)

    -- Per-champion trap settings
    trap:Header("champHeader", "-- Champion Settings --")
    local enemies = ObjectManager:GetEnemyHeroes()
    for _, enemy in ipairs(enemies) do
        trap:Checkbox("trap_" .. enemy.charName, "Trap: " .. enemy.charName, true)
    end
end

-- Ultimate settings menu
function Menu:CreateUltimateMenu()
    local ult = self.Root:Menu("ultimate", "Ultimate Settings (R)")

    ult:Header("executeHeader", "-- Execute Settings --")
    ult:Checkbox("autoR", "Auto R Kill Secure", self.Defaults.ultimate.autoR)
    ult:Checkbox("rKillsteal", "R Killsteal", self.Defaults.ultimate.rKillsteal)
    ult:Slider("rDamageBuffer", "Damage Buffer (Extra HP)", self.Defaults.ultimate.rDamageBuffer, 0, 200, 10)

    ult:Header("rangeHeader", "-- Range Settings --")
    ult:Slider("rMinRange", "R Min Range", self.Defaults.ultimate.rMinRange, 500, 2000, 100)
    ult:Slider("rMaxRange", "R Max Range (0 = Max)", self.Defaults.ultimate.rMaxRange, 0, 4500, 100)

    ult:Header("safetyHeader", "-- Safety Checks --")
    ult:Checkbox("rCheckCollision", "Check for Allies Blocking", self.Defaults.ultimate.rCheckCollision)
    ult:Checkbox("rBlockableCheck", "Check for Blockable Skills", self.Defaults.ultimate.rBlockableCheck)
    ult:Checkbox("rEnemyCountCheck", "Check Nearby Enemies", self.Defaults.ultimate.rEnemyCountCheck)
    ult:Slider("rMaxEnemiesNear", "Max Enemies Near Target", self.Defaults.ultimate.rMaxEnemiesNear, 0, 4, 1)
    ult:Slider("rNearbyEnemyRange", "Nearby Enemy Range", self.Defaults.ultimate.rNearbyEnemyRange, 500, 2000, 100)

    ult:Header("channelHeader", "-- Channel Settings --")
    ult:Checkbox("blockMoveDuringR", "Block Movement During R", self.Defaults.ultimate.blockMoveDuringR)

    ult:Header("indicatorHeader", "-- Indicator Settings --")
    ult:Checkbox("rIndicator", "Show R Killable Indicator", self.Defaults.ultimate.rIndicator)

    -- Per-champion R settings
    ult:Header("champHeader", "-- Champion Settings --")
    local enemies = ObjectManager:GetEnemyHeroes()
    for _, enemy in ipairs(enemies) do
        ult:Checkbox("r_" .. enemy.charName, "R Target: " .. enemy.charName, true)
    end

    -- Blockable ability champions
    ult:Header("blockHeader", "-- Champions with Blocking Abilities --")
    local blockingChamps = { "Braum", "Yasuo", "Yone", "Samira", "Pantheon", "Fiora" }
    for _, champ in ipairs(blockingChamps) do
        ult:Checkbox("rBlock_" .. champ, "Check: " .. champ .. " Block", true)
    end
end

-- Anti-gapcloser settings menu
function Menu:CreateAntiGapcloserMenu()
    local antiGap = self.Root:Menu("antiGapcloser", "Anti-Gapcloser Settings")

    antiGap:Header("generalHeader", "-- General Settings --")
    antiGap:Checkbox("enabled", "Enable Anti-Gapcloser", self.Defaults.antiGapcloser.enabled)
    antiGap:Checkbox("useE", "Use E (90 Caliber Net)", self.Defaults.antiGapcloser.useE)
    antiGap:Checkbox("useW", "Use W (Yordle Snap Trap)", self.Defaults.antiGapcloser.useW)
    antiGap:Checkbox("onlyDangerous", "Only on Dangerous Dashes", self.Defaults.antiGapcloser.onlyDangerous)

    -- Per-champion gapcloser settings
    antiGap:Header("champHeader", "-- Champion Settings --")
    local gapcloserChamps = {
        "Aatrox", "Ahri", "Akali", "Alistar", "Amumu", "Camille", "Diana", "Ekko",
        "Elise", "Evelynn", "Fiora", "Fizz", "Galio", "Gnar", "Gragas", "Hecarim",
        "Illaoi", "Irelia", "JarvanIV", "Jax", "Jayce", "Kayn", "Khazix", "Kled",
        "LeeSin", "Leona", "Lucian", "Malphite", "Maokai", "MasterYi", "MonkeyKing",
        "Nautilus", "Nidalee", "Nocturne", "Olaf", "Ornn", "Pantheon", "Poppy",
        "Pyke", "Qiyana", "Rakan", "RekSai", "Rell", "Renekton", "Rengar", "Riven",
        "Sejuani", "Sett", "Shaco", "Shen", "Shyvana", "Sylas", "Talon", "Thresh",
        "Tristana", "Tryndamere", "Udyr", "Urgot", "Vi", "Viego", "Volibear",
        "Warwick", "XinZhao", "Yasuo", "Yone", "Zac", "Zed"
    }

    for _, champ in ipairs(gapcloserChamps) do
        if ObjectManager:GetEnemyByCharName(champ) then
            antiGap:Checkbox("antiGap_" .. champ, champ, true)
        end
    end
end

-- Interrupt settings menu
function Menu:CreateInterruptMenu()
    local interrupt = self.Root:Menu("interrupt", "Interrupt Settings")

    interrupt:Header("generalHeader", "-- General Settings --")
    interrupt:Checkbox("enabled", "Enable Interrupter", self.Defaults.interrupt.enabled)
    interrupt:Checkbox("useW", "Use W to Interrupt", self.Defaults.interrupt.useW)
    interrupt:Checkbox("onlyImportant", "Only Important Channels", self.Defaults.interrupt.onlyImportant)

    -- Dangerous channel spells to interrupt
    interrupt:Header("spellHeader", "-- Interruptable Spells --")
    local interruptSpells = {
        { champ = "Caitlyn", spell = "R", name = "Ace in the Hole" },
        { champ = "Fiddlesticks", spell = "W", name = "Bountiful Harvest" },
        { champ = "Fiddlesticks", spell = "R", name = "Crowstorm" },
        { champ = "Galio", spell = "R", name = "Hero's Entrance" },
        { champ = "Janna", spell = "R", name = "Monsoon" },
        { champ = "Jhin", spell = "R", name = "Curtain Call" },
        { champ = "Karthus", spell = "R", name = "Requiem" },
        { champ = "Katarina", spell = "R", name = "Death Lotus" },
        { champ = "Lucian", spell = "R", name = "The Culling" },
        { champ = "Malzahar", spell = "R", name = "Nether Grasp" },
        { champ = "MasterYi", spell = "W", name = "Meditate" },
        { champ = "MissFortune", spell = "R", name = "Bullet Time" },
        { champ = "Nunu", spell = "R", name = "Absolute Zero" },
        { champ = "Pantheon", spell = "R", name = "Grand Starfall" },
        { champ = "Shen", spell = "R", name = "Stand United" },
        { champ = "TwistedFate", spell = "R", name = "Destiny" },
        { champ = "Velkoz", spell = "R", name = "Lifeform Disintegration Ray" },
        { champ = "Warwick", spell = "R", name = "Infinite Duress" },
        { champ = "Xerath", spell = "R", name = "Rite of the Arcane" }
    }

    for _, spell in ipairs(interruptSpells) do
        if ObjectManager:GetEnemyByCharName(spell.champ) then
            interrupt:Checkbox("int_" .. spell.champ .. "_" .. spell.spell,
                spell.champ .. " " .. spell.spell .. ": " .. spell.name, true)
        end
    end
end

-- Drawings settings menu
function Menu:CreateDrawingsMenu()
    local draw = self.Root:Menu("drawings", "Drawing Settings")

    draw:Header("generalHeader", "-- General Settings --")
    draw:Checkbox("enabled", "Enable Drawings", self.Defaults.drawings.enabled)
    draw:Checkbox("onlyWhenReady", "Only Draw When Ready", self.Defaults.drawings.onlyWhenReady)
    draw:Checkbox("useGlowCircles", "Use Glow Circles", self.Defaults.drawings.useGlowCircles)

    draw:Header("rangeHeader", "-- Range Drawings --")
    draw:Checkbox("drawQ", "Draw Q Range", self.Defaults.drawings.drawQ)
    draw:ColorPicker("drawQColor", "Q Color", 0, 255, 255, 255)
    draw:Checkbox("drawW", "Draw W Range", self.Defaults.drawings.drawW)
    draw:ColorPicker("drawWColor", "W Color", 255, 255, 0, 255)
    draw:Checkbox("drawE", "Draw E Range", self.Defaults.drawings.drawE)
    draw:ColorPicker("drawEColor", "E Color", 255, 128, 0, 255)
    draw:Checkbox("drawR", "Draw R Range", self.Defaults.drawings.drawR)
    draw:ColorPicker("drawRColor", "R Color", 255, 0, 0, 255)
    draw:Checkbox("drawRMinimap", "Draw R Range on Minimap", self.Defaults.drawings.drawRMinimap)

    draw:Header("trapHeader", "-- Trap Drawings --")
    draw:Checkbox("drawTraps", "Draw Active Traps", self.Defaults.drawings.drawTraps)
    draw:Checkbox("drawTrapTimer", "Draw Trap Timer", self.Defaults.drawings.drawTrapTimer)

    draw:Header("passiveHeader", "-- Passive Drawings --")
    draw:Checkbox("drawHeadshotIndicator", "Draw Headshot Ready Indicator", self.Defaults.drawings.drawHeadshotIndicator)
    draw:Checkbox("drawHeadshotStacks", "Draw Headshot Stacks", self.Defaults.drawings.drawHeadshotStacks)

    draw:Header("damageHeader", "-- Damage Drawings --")
    draw:Checkbox("drawRKillable", "Draw R Killable on Enemy", self.Defaults.drawings.drawRKillable)
    draw:Checkbox("drawRDamage", "Draw R Damage on Health Bar", self.Defaults.drawings.drawRDamage)

    draw:Header("infoHeader", "-- Info Drawings --")
    draw:Checkbox("drawTargetInfo", "Draw Target Info", self.Defaults.drawings.drawTargetInfo)
    draw:Checkbox("drawComboInfo", "Draw Combo Info", self.Defaults.drawings.drawComboInfo)
end

-- Miscellaneous settings menu
function Menu:CreateMiscMenu()
    local misc = self.Root:Menu("misc", "Miscellaneous Settings")

    misc:Header("autoHeader", "-- Auto Level --")
    misc:Checkbox("autoLevelSpells", "Auto Level Spells", self.Defaults.misc.autoLevelSpells)
    misc:Dropdown("levelPriority", "Level Priority", 0, {
        "Q > E > W (Standard)",
        "Q > W > E (Trap Focus)",
        "E > Q > W (Kiting)"
    })

    misc:Header("skinHeader", "-- Skin Changer --")
    misc:Checkbox("skinChanger", "Enable Skin Changer", self.Defaults.misc.skinChanger)
    misc:Dropdown("skinId", "Skin", 0, {
        "Default",
        "Resistance Caitlyn",
        "Sheriff Caitlyn",
        "Safari Caitlyn",
        "Arctic Warfare Caitlyn",
        "Officer Caitlyn",
        "Headhunter Caitlyn",
        "Lunar Wraith Caitlyn",
        "Pool Party Caitlyn",
        "Pulsefire Caitlyn",
        "Arcade Caitlyn",
        "Battle Academia Caitlyn",
        "Prestige Battle Academia Caitlyn",
        "Withered Rose Caitlyn",
        "Snow Moon Caitlyn",
        "DRX Caitlyn"
    })

    misc:Header("debugHeader", "-- Debug --")
    misc:Checkbox("debugMode", "Debug Mode", self.Defaults.misc.debugMode)
end

-- Get menu value utility functions
function Menu:IsEnabled(category, key)
    local menu = self.Root:Get(category)
    if menu then
        local item = menu:Get(key)
        if item then
            return item:Value()
        end
    end
    return false
end

function Menu:GetValue(category, key)
    local menu = self.Root:Get(category)
    if menu then
        local item = menu:Get(key)
        if item then
            return item:Value()
        end
    end
    return nil
end

function Menu:GetColor(category, key)
    local menu = self.Root:Get(category)
    if menu then
        local item = menu:Get(key)
        if item then
            local c = item:Value()
            return ColorData(c.r, c.g, c.b, c.a)
        end
    end
    return ColorData(255, 255, 255, 255)
end

function Menu:GetHitChance(category, key)
    local value = self:GetValue(category, key)
    local hitChances = {
        [0] = HitChance.Low,
        [1] = HitChance.Medium,
        [2] = HitChance.High,
        [3] = HitChance.VeryHigh,
        [4] = HitChance.Immobile
    }
    return hitChances[value] or HitChance.High
end

function Menu:IsChampionEnabled(category, prefix, charName)
    return self:IsEnabled(category, prefix .. charName)
end

return Menu
