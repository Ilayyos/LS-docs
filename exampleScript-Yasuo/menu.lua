--[[
    Yasuo Menu Configuration
    "Press Spacebar to Win" Settings

    Sections:
    - Combo Settings (The Outplay Engine)
    - Harass Settings
    - Lane Clear Settings
    - Jungle Clear Settings
    - Wind Wall Settings (Auto-Block)
    - Ultimate Settings (Instant R)
    - Dashing Settings (E Path Logic)
    - Advanced Combos (Airblade, Keyblade, Beyblade)
    - Drawing Settings
    - Miscellaneous Settings
]]

local Menu = {}

-- Reference to main module
Menu.Yasuo = nil

-- Menu storage
Menu.Root = nil
Menu.Settings = {}

-- Default configuration values - OPTIMIZED FOR WINNING
Menu.Defaults = {
    -- Combo (Spacebar = Win)
    combo = {
        useQ = true,
        useQ3 = true,
        useE = true,
        useR = true,
        eGapclose = true,
        eThroughMinions = true,
        qStackPriority = true,
        autoStackQ = true,
        eqCombo = true,
        beybladeCombo = true,
        airbladeCombo = true,
        keybladeCombo = true,
        smartTargeting = true,
        diveUnderTurret = false,
        maxEToDive = 2
    },

    -- Harass
    harass = {
        useQ = true,
        useQ3 = true,
        useE = true,
        eOnlyToGapclose = true,
        autoHarassToggle = false
    },

    -- Lane Clear
    laneClear = {
        useQ = true,
        useE = true,
        useEQ = true,
        qMinMinions = 2,
        smartClear = true,
        keepTornadoForHeroes = true,
        prioritizeCannonCS = true
    },

    -- Jungle Clear
    jungleClear = {
        useQ = true,
        useE = true,
        eAround = true
    },

    -- Wind Wall (THE MAGIC)
    windwall = {
        autoBlock = true,
        blockDangerous = true,
        blockUltimate = true,
        blockCC = true,
        blockHighDamage = true,
        blockForAllies = true,
        allyBlockRange = 400,
        reactionTime = 0, -- 0ms = instant (frame perfect)
        smartAngle = true,
        saveForImportant = true,
        minDamageToBlock = 100
    },

    -- Ultimate (Instant R on ANY airborne)
    ultimate = {
        instantR = true,
        minAirborneTime = 0.15, -- Minimum airborne time remaining
        useRInCombo = true,
        rMinTargets = 1,
        rMaxTargets = 5,
        prioritizeMultiR = true,
        rUnderTurret = true,
        rKillSecure = true,
        extendAirborne = true, -- Use R to extend airborne duration
        waitForMaxTargets = false,
        maxWaitTime = 0.3 -- Max time to wait for more targets
    },

    -- Dashing (E Logic)
    dashing = {
        smartPathing = true,
        useMinionsToGapclose = true,
        dashTowardsCursor = true,
        avoidTurrets = true,
        maxDashesToTarget = 4,
        optimizePath = true,
        predictEnemyMovement = true,
        dashThroughWalls = true,
        keepEForEscape = false,
        eToLastHit = true,
        eStackDamage = true
    },

    -- Advanced Combos
    advanced = {
        enableAirblade = true,
        enableKeyblade = true,
        enableBeyblade = true,
        flashKeybladeKey = string.byte("T"),
        autoDetectComboOpportunity = true,
        showComboIndicator = true
    },

    -- Drawings
    drawings = {
        enabled = true,
        drawQ = true,
        drawQColor = { r = 255, g = 255, b = 255, a = 255 },
        drawQ3 = true,
        drawQ3Color = { r = 0, g = 200, b = 255, a = 255 },
        drawE = true,
        drawEColor = { r = 255, g = 150, b = 0, a = 255 },
        drawETargets = true,
        drawEPath = true,
        drawR = true,
        drawRColor = { r = 255, g = 0, b = 100, a = 255 },
        drawWindWall = true,
        drawProjectiles = true,
        drawAirborneTargets = true,
        drawComboInfo = true,
        drawQStacks = true,
        drawDashPath = true,
        drawKillable = true,
        onlyWhenReady = false,
        useGlowCircles = true
    },

    -- Miscellaneous
    misc = {
        autoLevelSpells = false,
        levelOrder = "Q", -- Q > E > W
        skinChanger = false,
        skinId = 0,
        debugMode = false,
        showDPS = true,
        showComboTips = true
    }
}

-- Dangerous spells database for auto Wind Wall
Menu.DangerousSpells = {
    -- Format: { champion, slot, name, danger_level (1-5), is_ultimate, is_cc }
    { "Ahri", SpellSlot.E, "AhriSeduce", 4, false, true },
    { "Ashe", SpellSlot.R, "EnchantedCrystalArrow", 5, true, true },
    { "Blitzcrank", SpellSlot.Q, "RocketGrab", 5, false, true },
    { "Brand", SpellSlot.R, "BrandR", 4, true, false },
    { "Caitlyn", SpellSlot.R, "CaitlynAceintheHole", 5, true, false },
    { "Draven", SpellSlot.R, "DravenRCast", 5, true, false },
    { "Elise", SpellSlot.E, "EliseHumanE", 4, false, true },
    { "Ezreal", SpellSlot.R, "EzrealTrueshotBarrage", 4, true, false },
    { "Fizz", SpellSlot.R, "FizzR", 5, true, true },
    { "Gragas", SpellSlot.R, "GragasR", 4, true, true },
    { "Graves", SpellSlot.R, "GravesChargeShot", 4, true, false },
    { "Jhin", SpellSlot.W, "JhinW", 3, false, true },
    { "Jhin", SpellSlot.R, "JhinRShot", 4, true, false },
    { "Jinx", SpellSlot.W, "JinxW", 3, false, true },
    { "Jinx", SpellSlot.R, "JinxR", 5, true, false },
    { "Karma", SpellSlot.Q, "KarmaQ", 3, false, false },
    { "Kennen", SpellSlot.Q, "KennenShurikenHurlMissile1", 3, false, true },
    { "KogMaw", SpellSlot.R, "KogMawLivingArtillery", 3, true, false },
    { "LeeSin", SpellSlot.Q, "BlindMonkQOne", 4, false, false },
    { "Lissandra", SpellSlot.Q, "LissandraQ", 3, false, true },
    { "Lucian", SpellSlot.Q, "LucianQ", 3, false, false },
    { "Lux", SpellSlot.Q, "LuxLightBinding", 4, false, true },
    { "Lux", SpellSlot.R, "LuxMaliceCannon", 4, true, false },
    { "MissFortune", SpellSlot.R, "MissFortuneBulletTime", 5, true, false },
    { "Morgana", SpellSlot.Q, "MorganaQ", 5, false, true },
    { "Nami", SpellSlot.Q, "NamiQ", 4, false, true },
    { "Nautilus", SpellSlot.Q, "NautilusAnchorDrag", 4, false, true },
    { "Nidalee", SpellSlot.Q, "JavelinToss", 4, false, false },
    { "Sejuani", SpellSlot.R, "SejuaniGlacialPrisonCast", 5, true, true },
    { "Sivir", SpellSlot.Q, "SivirQ", 3, false, false },
    { "Sona", SpellSlot.R, "SonaR", 5, true, true },
    { "Syndra", SpellSlot.E, "SyndraE", 4, false, true },
    { "Thresh", SpellSlot.Q, "ThreshQ", 5, false, true },
    { "TwistedFate", SpellSlot.Q, "WildCards", 3, false, false },
    { "Varus", SpellSlot.Q, "VarusQ", 3, false, false },
    { "Varus", SpellSlot.R, "VarusR", 5, true, true },
    { "Veigar", SpellSlot.R, "VeigarR", 5, true, false },
    { "Velkoz", SpellSlot.Q, "VelkozQ", 3, false, false },
    { "Viktor", SpellSlot.E, "ViktorDeathRay", 3, false, false },
    { "Xerath", SpellSlot.E, "XerathMageSpear", 4, false, true },
    { "Zed", SpellSlot.Q, "ZedQ", 3, false, false },
    { "Ziggs", SpellSlot.Q, "ZiggsQ", 3, false, false },
    { "Ziggs", SpellSlot.R, "ZiggsR", 4, true, false },
    { "Zyra", SpellSlot.E, "ZyraE", 4, false, true },
    { "Zoe", SpellSlot.Q, "ZoeQ", 4, false, false },
    { "Zoe", SpellSlot.E, "ZoeE", 5, false, true },
    { "Pyke", SpellSlot.Q, "PykeQMelee", 4, false, true },
    { "Samira", SpellSlot.R, "SamiraR", 5, true, false },
    { "Senna", SpellSlot.W, "SennaW", 4, false, true },
    { "Senna", SpellSlot.R, "SennaR", 4, true, false },
    { "Seraphine", SpellSlot.R, "SeraphineR", 5, true, true },
    { "Yone", SpellSlot.Q, "YoneQ3", 4, false, true }
}

-- Initialize menu
function Menu:Initialize(yasuo)
    self.Yasuo = yasuo
    self.Settings = self:DeepCopy(self.Defaults)
    self:CreateMenu()
end

-- Deep copy utility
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
    self.Root = UI.Menu("yasuo", "Yasuo - The Outplay Machine")

    self.Root:Header("mainHeader", "=== PRESS SPACEBAR TO WIN ===")
    self.Root:Separator()

    self:CreateComboMenu()
    self:CreateHarassMenu()
    self:CreateLaneClearMenu()
    self:CreateJungleClearMenu()
    self:CreateWindWallMenu()
    self:CreateUltimateMenu()
    self:CreateDashingMenu()
    self:CreateAdvancedCombosMenu()
    self:CreateDrawingsMenu()
    self:CreateMiscMenu()
end

-- Combo settings menu (THE MAIN EVENT)
function Menu:CreateComboMenu()
    local combo = self.Root:Menu("combo", "Combo Settings [SPACEBAR = WIN]")

    combo:Header("qHeader", "-- Q: Steel Tempest --")
    combo:Checkbox("useQ", "Use Q in Combo", self.Defaults.combo.useQ)
    combo:Checkbox("useQ3", "Use Q3 (Tornado) in Combo", self.Defaults.combo.useQ3)
    combo:Checkbox("autoStackQ", "Auto Stack Q (Always)", self.Defaults.combo.autoStackQ)
    combo:Checkbox("qStackPriority", "Prioritize Stacking Q", self.Defaults.combo.qStackPriority)

    combo:Header("eHeader", "-- E: Sweeping Blade --")
    combo:Checkbox("useE", "Use E in Combo", self.Defaults.combo.useE)
    combo:Checkbox("eGapclose", "E to Gap Close", self.Defaults.combo.eGapclose)
    combo:Checkbox("eThroughMinions", "E Through Minions to Target", self.Defaults.combo.eThroughMinions)
    combo:Checkbox("eqCombo", "Use EQ Combo", self.Defaults.combo.eqCombo)

    combo:Header("rHeader", "-- R: Last Breath --")
    combo:Checkbox("useR", "Use R in Combo", self.Defaults.combo.useR)

    combo:Header("advancedHeader", "-- Advanced Combos --")
    combo:Checkbox("beybladeCombo", "Beyblade (EQ3 during E)", self.Defaults.combo.beybladeCombo)
    combo:Checkbox("airbladeCombo", "Airblade (EQ->R)", self.Defaults.combo.airbladeCombo)
    combo:Checkbox("keybladeCombo", "Keyblade (EQ->Flash->R)", self.Defaults.combo.keybladeCombo)

    combo:Header("safetyHeader", "-- Safety --")
    combo:Checkbox("smartTargeting", "Smart Target Selection", self.Defaults.combo.smartTargeting)
    combo:Checkbox("diveUnderTurret", "Allow Turret Diving", self.Defaults.combo.diveUnderTurret)
    combo:Slider("maxEToDive", "Max E Dashes Under Turret", self.Defaults.combo.maxEToDive, 0, 5, 1)

    -- Per-champion settings
    combo:Header("champHeader", "-- Target Settings --")
    local enemies = ObjectManager:GetEnemyHeroes()
    for _, enemy in ipairs(enemies) do
        combo:Checkbox("combo_" .. enemy.charName, "Combo: " .. enemy.charName, true)
        combo:Slider("comboPrio_" .. enemy.charName, enemy.charName .. " Priority", 3, 1, 5, 1)
    end
end

-- Harass settings menu
function Menu:CreateHarassMenu()
    local harass = self.Root:Menu("harass", "Harass Settings")

    harass:Header("qHeader", "-- Q: Steel Tempest --")
    harass:Checkbox("useQ", "Use Q in Harass", self.Defaults.harass.useQ)
    harass:Checkbox("useQ3", "Use Q3 (Tornado) in Harass", self.Defaults.harass.useQ3)

    harass:Header("eHeader", "-- E: Sweeping Blade --")
    harass:Checkbox("useE", "Use E in Harass", self.Defaults.harass.useE)
    harass:Checkbox("eOnlyToGapclose", "E Only for Gap Close", self.Defaults.harass.eOnlyToGapclose)

    harass:Header("toggleHeader", "-- Toggle --")
    harass:Keybind("autoHarassToggle", "Auto Harass Toggle", string.byte("H"), true)

    -- Per-champion settings
    harass:Header("champHeader", "-- Champion Settings --")
    local enemies = ObjectManager:GetEnemyHeroes()
    for _, enemy in ipairs(enemies) do
        harass:Checkbox("harass_" .. enemy.charName, "Harass: " .. enemy.charName, true)
    end
end

-- Lane clear settings menu
function Menu:CreateLaneClearMenu()
    local laneClear = self.Root:Menu("laneClear", "Lane Clear Settings")

    laneClear:Header("qHeader", "-- Q: Steel Tempest --")
    laneClear:Checkbox("useQ", "Use Q in Lane Clear", self.Defaults.laneClear.useQ)
    laneClear:Slider("qMinMinions", "Q Min Minions", self.Defaults.laneClear.qMinMinions, 1, 6, 1)
    laneClear:Checkbox("keepTornadoForHeroes", "Keep Tornado for Heroes", self.Defaults.laneClear.keepTornadoForHeroes)

    laneClear:Header("eHeader", "-- E: Sweeping Blade --")
    laneClear:Checkbox("useE", "Use E in Lane Clear", self.Defaults.laneClear.useE)
    laneClear:Checkbox("useEQ", "Use EQ in Lane Clear", self.Defaults.laneClear.useEQ)
    laneClear:Checkbox("smartClear", "Smart Clear (Chain Es)", self.Defaults.laneClear.smartClear)

    laneClear:Header("miscHeader", "-- Misc --")
    laneClear:Checkbox("prioritizeCannonCS", "Prioritize Cannon Last Hit", self.Defaults.laneClear.prioritizeCannonCS)
end

-- Jungle clear settings menu
function Menu:CreateJungleClearMenu()
    local jungleClear = self.Root:Menu("jungleClear", "Jungle Clear Settings")

    jungleClear:Checkbox("useQ", "Use Q in Jungle", self.Defaults.jungleClear.useQ)
    jungleClear:Checkbox("useE", "Use E in Jungle", self.Defaults.jungleClear.useE)
    jungleClear:Checkbox("eAround", "E Around Camp (Dodge)", self.Defaults.jungleClear.eAround)
end

-- Wind Wall settings menu (THE MAGIC)
function Menu:CreateWindWallMenu()
    local ww = self.Root:Menu("windwall", "Wind Wall [AUTO BLOCK]")

    ww:Header("mainHeader", "=== AUTOMATIC PROJECTILE BLOCKING ===")

    ww:Header("autoHeader", "-- Auto Block Settings --")
    ww:Checkbox("autoBlock", "Enable Auto Wind Wall", self.Defaults.windwall.autoBlock)
    ww:Slider("reactionTime", "Reaction Time (ms)", self.Defaults.windwall.reactionTime, 0, 200, 10)
    ww:Checkbox("smartAngle", "Smart Wall Angle", self.Defaults.windwall.smartAngle)

    ww:Header("priorityHeader", "-- Block Priority --")
    ww:Checkbox("blockUltimate", "Block Ultimate Abilities", self.Defaults.windwall.blockUltimate)
    ww:Checkbox("blockCC", "Block CC Abilities", self.Defaults.windwall.blockCC)
    ww:Checkbox("blockHighDamage", "Block High Damage Abilities", self.Defaults.windwall.blockHighDamage)
    ww:Checkbox("blockDangerous", "Block Dangerous Abilities", self.Defaults.windwall.blockDangerous)
    ww:Slider("minDamageToBlock", "Min Damage to Block", self.Defaults.windwall.minDamageToBlock, 0, 500, 25)

    ww:Header("allyHeader", "-- Ally Protection --")
    ww:Checkbox("blockForAllies", "Block for Allies", self.Defaults.windwall.blockForAllies)
    ww:Slider("allyBlockRange", "Ally Block Range", self.Defaults.windwall.allyBlockRange, 200, 800, 50)

    ww:Header("saveHeader", "-- Resource Management --")
    ww:Checkbox("saveForImportant", "Save for Important Spells", self.Defaults.windwall.saveForImportant)

    -- Per-spell settings
    ww:Header("spellHeader", "-- Spell Specific Settings --")
    for _, spellData in ipairs(self.DangerousSpells) do
        local enemy = ObjectManager:GetEnemyByCharName(spellData[1])
        if enemy then
            local key = string.format("block_%s_%s", spellData[1], spellData[3])
            local label = string.format("%s %s (Danger: %d)", spellData[1],
                self:SlotToString(spellData[2]), spellData[4])
            ww:Checkbox(key, label, spellData[4] >= 4)
        end
    end
end

-- Ultimate settings menu
function Menu:CreateUltimateMenu()
    local ult = self.Root:Menu("ultimate", "Ultimate [INSTANT R]")

    ult:Header("mainHeader", "=== INSTANT R ON ANY AIRBORNE ===")

    ult:Header("autoHeader", "-- Auto R Settings --")
    ult:Checkbox("instantR", "Instant R on Airborne Targets", self.Defaults.ultimate.instantR)
    ult:Slider("minAirborneTime", "Min Airborne Time (s)", 15, 0, 100, 5) -- Stored as centiseconds
    ult:Checkbox("useRInCombo", "Use R in Combo", self.Defaults.ultimate.useRInCombo)

    ult:Header("multiHeader", "-- Multi-Target R --")
    ult:Slider("rMinTargets", "Min Targets to R", self.Defaults.ultimate.rMinTargets, 1, 5, 1)
    ult:Slider("rMaxTargets", "Max Targets (Performance)", self.Defaults.ultimate.rMaxTargets, 1, 5, 1)
    ult:Checkbox("prioritizeMultiR", "Prioritize Multi-Target R", self.Defaults.ultimate.prioritizeMultiR)
    ult:Checkbox("waitForMaxTargets", "Wait for More Targets", self.Defaults.ultimate.waitForMaxTargets)
    ult:Slider("maxWaitTime", "Max Wait Time (s)", 30, 0, 100, 5) -- Stored as centiseconds

    ult:Header("safetyHeader", "-- Safety --")
    ult:Checkbox("rUnderTurret", "R Under Enemy Turret", self.Defaults.ultimate.rUnderTurret)
    ult:Checkbox("rKillSecure", "R for Kill Secure", self.Defaults.ultimate.rKillSecure)

    ult:Header("advancedHeader", "-- Advanced --")
    ult:Checkbox("extendAirborne", "Use R to Extend Airborne", self.Defaults.ultimate.extendAirborne)

    -- Per-champion R settings
    ult:Header("champHeader", "-- Champion Settings --")
    local enemies = ObjectManager:GetEnemyHeroes()
    for _, enemy in ipairs(enemies) do
        ult:Checkbox("r_" .. enemy.charName, "R on: " .. enemy.charName, true)
        ult:Slider("rPrio_" .. enemy.charName, enemy.charName .. " R Priority", 3, 1, 5, 1)
    end
end

-- Dashing settings menu
function Menu:CreateDashingMenu()
    local dash = self.Root:Menu("dashing", "Dashing Settings [E PATH]")

    dash:Header("pathHeader", "-- Path Finding --")
    dash:Checkbox("smartPathing", "Smart E Pathing", self.Defaults.dashing.smartPathing)
    dash:Checkbox("useMinionsToGapclose", "Use Minions to Gap Close", self.Defaults.dashing.useMinionsToGapclose)
    dash:Checkbox("dashTowardsCursor", "Dash Towards Cursor", self.Defaults.dashing.dashTowardsCursor)
    dash:Checkbox("optimizePath", "Optimize Dash Path", self.Defaults.dashing.optimizePath)
    dash:Slider("maxDashesToTarget", "Max Dashes to Target", self.Defaults.dashing.maxDashesToTarget, 1, 8, 1)

    dash:Header("safetyHeader", "-- Safety --")
    dash:Checkbox("avoidTurrets", "Avoid Turret Range", self.Defaults.dashing.avoidTurrets)
    dash:Checkbox("keepEForEscape", "Keep E for Escape", self.Defaults.dashing.keepEForEscape)

    dash:Header("advancedHeader", "-- Advanced --")
    dash:Checkbox("predictEnemyMovement", "Predict Enemy Movement", self.Defaults.dashing.predictEnemyMovement)
    dash:Checkbox("dashThroughWalls", "Dash Through Walls (Thin)", self.Defaults.dashing.dashThroughWalls)

    dash:Header("farmHeader", "-- Farming --")
    dash:Checkbox("eToLastHit", "E to Last Hit", self.Defaults.dashing.eToLastHit)
    dash:Checkbox("eStackDamage", "Stack E Damage Buff", self.Defaults.dashing.eStackDamage)
end

-- Advanced combos menu
function Menu:CreateAdvancedCombosMenu()
    local adv = self.Root:Menu("advanced", "Advanced Combos")

    adv:Header("mainHeader", "=== YASUO MECHANICS ===")

    adv:Header("airbladeHeader", "-- Airblade (EQ->R) --")
    adv:Checkbox("enableAirblade", "Enable Airblade", self.Defaults.advanced.enableAirblade)
    adv:Label("airbladeInfo", "EQ during E dash, then instant R")

    adv:Header("keybladeHeader", "-- Keyblade (EQ->Flash->R) --")
    adv:Checkbox("enableKeyblade", "Enable Keyblade", self.Defaults.advanced.enableKeyblade)
    adv:Keybind("flashKeybladeKey", "Flash Keyblade Key", self.Defaults.advanced.flashKeybladeKey, false)
    adv:Label("keybladeInfo", "EQ, Flash to extend, R for max damage")

    adv:Header("beybladeHeader", "-- Beyblade (EQ3 during E) --")
    adv:Checkbox("enableBeyblade", "Enable Beyblade", self.Defaults.advanced.enableBeyblade)
    adv:Label("beybladeInfo", "Q3 during E for instant knockup")

    adv:Header("indicatorHeader", "-- Indicators --")
    adv:Checkbox("autoDetectComboOpportunity", "Auto Detect Combo Opportunities", self.Defaults.advanced.autoDetectComboOpportunity)
    adv:Checkbox("showComboIndicator", "Show Combo Indicator", self.Defaults.advanced.showComboIndicator)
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
    draw:ColorPicker("drawQColor", "Q Color", 255, 255, 255, 255)
    draw:Checkbox("drawQ3", "Draw Q3 (Tornado) Range", self.Defaults.drawings.drawQ3)
    draw:ColorPicker("drawQ3Color", "Q3 Color", 0, 200, 255, 255)
    draw:Checkbox("drawE", "Draw E Range", self.Defaults.drawings.drawE)
    draw:ColorPicker("drawEColor", "E Color", 255, 150, 0, 255)
    draw:Checkbox("drawR", "Draw R Range", self.Defaults.drawings.drawR)
    draw:ColorPicker("drawRColor", "R Color", 255, 0, 100, 255)

    draw:Header("dashHeader", "-- Dash Drawings --")
    draw:Checkbox("drawETargets", "Draw E-able Targets", self.Defaults.drawings.drawETargets)
    draw:Checkbox("drawEPath", "Draw E Path to Target", self.Defaults.drawings.drawEPath)
    draw:Checkbox("drawDashPath", "Draw Current Dash Path", self.Defaults.drawings.drawDashPath)

    draw:Header("wwHeader", "-- Wind Wall Drawings --")
    draw:Checkbox("drawWindWall", "Draw Wind Wall", self.Defaults.drawings.drawWindWall)
    draw:Checkbox("drawProjectiles", "Draw Incoming Projectiles", self.Defaults.drawings.drawProjectiles)

    draw:Header("combatHeader", "-- Combat Drawings --")
    draw:Checkbox("drawAirborneTargets", "Draw Airborne Targets", self.Defaults.drawings.drawAirborneTargets)
    draw:Checkbox("drawQStacks", "Draw Q Stacks", self.Defaults.drawings.drawQStacks)
    draw:Checkbox("drawComboInfo", "Draw Combo Info", self.Defaults.drawings.drawComboInfo)
    draw:Checkbox("drawKillable", "Draw Killable Targets", self.Defaults.drawings.drawKillable)
end

-- Miscellaneous settings menu
function Menu:CreateMiscMenu()
    local misc = self.Root:Menu("misc", "Miscellaneous Settings")

    misc:Header("autoHeader", "-- Auto Level --")
    misc:Checkbox("autoLevelSpells", "Auto Level Spells", self.Defaults.misc.autoLevelSpells)
    misc:Dropdown("levelOrder", "Level Priority", 0, {
        "Q > E > W (Standard)",
        "E > Q > W (Dash Focus)",
        "Q > W > E (Safe)"
    })

    misc:Header("skinHeader", "-- Skin Changer --")
    misc:Checkbox("skinChanger", "Enable Skin Changer", self.Defaults.misc.skinChanger)
    misc:Dropdown("skinId", "Skin", 0, {
        "Default",
        "High Noon Yasuo",
        "PROJECT: Yasuo",
        "Blood Moon Yasuo",
        "Nightbringer Yasuo",
        "Odyssey Yasuo",
        "Battle Boss Yasuo",
        "True Damage Yasuo",
        "Spirit Blossom Yasuo",
        "Dream Dragon Yasuo",
        "Prestige True Damage Yasuo",
        "Foreseen Yasuo",
        "Broken Covenant Yasuo",
        "Inkshadow Yasuo"
    })

    misc:Header("infoHeader", "-- Info Display --")
    misc:Checkbox("showDPS", "Show DPS Meter", self.Defaults.misc.showDPS)
    misc:Checkbox("showComboTips", "Show Combo Tips", self.Defaults.misc.showComboTips)

    misc:Header("debugHeader", "-- Debug --")
    misc:Checkbox("debugMode", "Debug Mode", self.Defaults.misc.debugMode)
end

-- Helper: Slot to string
function Menu:SlotToString(slot)
    local slots = {
        [SpellSlot.Q] = "Q",
        [SpellSlot.W] = "W",
        [SpellSlot.E] = "E",
        [SpellSlot.R] = "R"
    }
    return slots[slot] or "?"
end

-- Get menu value utilities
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

function Menu:IsChampionEnabled(category, prefix, charName)
    return self:IsEnabled(category, prefix .. charName)
end

function Menu:GetChampionPriority(category, prefix, charName)
    return self:GetValue(category, prefix .. charName) or 3
end

function Menu:IsSpellBlocked(champion, spellName)
    local key = string.format("block_%s_%s", champion, spellName)
    return self:IsEnabled("windwall", key)
end

return Menu
