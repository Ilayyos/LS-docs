--[[
    Yasuo - The Unforgiven
    "Press Spacebar to Win" Edition

    This script automates ALL Yasuo mechanics:
    - Perfect Q stacking with tornado management
    - Automatic EQ combos with optimal pathing
    - Instant Wind Wall on dangerous projectiles
    - Frame-perfect R on ANY airborne target
    - Airblade (EQ->R) and Keyblade (EQ->Flash->R) combos
    - Beyblade (EQ3 during E) combos
    - Smart E dashing through minions to reach targets
    - Auto-farming with perfect last hits

    Just press SPACEBAR and watch the outplay!

    Author: GreatSharp SDK Example
    Version: 3.0.0 - The Outplay Machine
]]

local Yasuo = {}

-- Module dependencies
local Menu = require("menu")
local Logic = require("logic")
local WindWall = require("windwall")
local Dashing = require("dashing")
local Utilities = require("utilities")
local Drawings = require("drawings")

-- Champion identification
Yasuo.ChampionName = "Yasuo"
Yasuo.Version = "3.0.0"

-- Spell slot configurations
Yasuo.SpellSlots = {
    Q = SpellSlot.Q,
    W = SpellSlot.W,
    E = SpellSlot.E,
    R = SpellSlot.R
}

-- Spell data configurations
Yasuo.SpellData = {
    Q = {
        -- Steel Tempest (Normal)
        Range = 475,
        Speed = math.huge, -- Instant in melee range
        Delay = 0.4, -- Scales with attack speed
        Width = 40,
        Type = SkillshotType.Line,
        DamageType = DamageType.Physical,
        BaseDamage = { 20, 45, 70, 95, 120 },
        ADRatio = 1.05,
        CritMultiplier = 1.0, -- Can crit

        -- Steel Tempest (Tornado / Q3)
        TornadoRange = 1150,
        TornadoSpeed = 1200,
        TornadoWidth = 90,
        TornadoKnockupDuration = 0.9, -- Base knockup

        -- Steel Tempest (During E / EQ)
        EQRadius = 375 -- Circle around Yasuo during E
    },
    W = {
        -- Wind Wall
        Range = 400, -- Wall placement range
        WallWidth = { 300, 350, 400, 450, 500 }, -- Scales with level
        WallDuration = 4.0,
        Cooldown = { 30, 27, 24, 21, 18 }
    },
    E = {
        -- Sweeping Blade
        Range = 475, -- Fixed dash range
        Speed = 750, -- Base speed, scales with bonus move speed
        DashTime = 0.5, -- Fixed dash duration
        MarkDuration = { 10, 9, 8, 7, 6 }, -- Time before can E same target
        BaseDamage = { 60, 70, 80, 90, 100 },
        APRatio = 0.2,
        BonusADRatio = 0.6,
        StackBonus = 0.25, -- 25% bonus damage per stack
        MaxStacks = 2, -- Up to 50% bonus
        DamageType = DamageType.Magical
    },
    R = {
        -- Last Breath
        Range = 1400,
        DamageType = DamageType.Physical,
        BaseDamage = { 200, 350, 500 },
        ADRatio = 1.5,
        BonusPenDuration = 15, -- 50% armor pen for 15s
        SuspendDuration = 1.0, -- Blinks to target
        ArmorPenBonus = 0.5 -- 50% bonus armor penetration
    }
}

-- Passive data: Way of the Wanderer
Yasuo.PassiveData = {
    -- Shield portion
    Shield = {
        Name = "yasuopassivemovementshield",
        MaxFlow = { 115, 120, 125, 130, 140, 150, 165, 180, 200, 225, 255, 290, 330, 380, 435, 500, 575, 660 },
        DecayDelay = 1.0
    },
    -- Crit portion
    DoubledCrit = true, -- Crit chance is doubled
    CritDamageReduction = 0.9 -- Crits deal 90% damage
}

-- Q Cast time scaling with attack speed
Yasuo.QCastTimeData = {
    BaseTime = 0.4,
    MinTime = 0.1333, -- Minimum Q cast time (at 2.0 AS)
    ScalingFactor = 0.01 -- How attack speed reduces cast time
}

-- Internal state tracking
Yasuo.State = {
    -- Q State
    QStacks = 0,
    HasTornado = false,
    LastQTime = 0,
    QCastTime = 0.4, -- Current Q cast time based on AS

    -- E State
    IsDashing = false,
    DashTarget = nil,
    DashStartTime = 0,
    DashEndTime = 0,
    DashEndPosition = nil,
    EMarkedTargets = {}, -- Targets we can't E to

    -- W State
    WindWallActive = false,
    WindWallPosition = nil,
    WindWallEndTime = 0,

    -- R State
    HasRBuff = false, -- 50% armor pen buff
    RBuffEndTime = 0,

    -- Passive State
    CurrentFlow = 0,
    ShieldActive = false,

    -- Combo State
    ComboTarget = nil,
    LastComboAction = "",
    EQPending = false,
    AirbladeReady = false,
    KeybladeReady = false
}

-- Buff name hashes
Yasuo.BuffHashes = {
    QStacks = 0,
    Tornado = 0,
    EDash = 0,
    RArmorPen = 0,
    PassiveShield = 0,
    PassiveFlow = 0,
    Airborne = 0
}

-- E Marked target hashes (per-target cooldown)
Yasuo.EMarkHash = 0

-- Airborne buff hashes for R detection
Yasuo.AirborneBuffs = {}

-- Initialize spell objects
function Yasuo:InitializeSpells()
    -- Q: Steel Tempest (Normal)
    Champions.Q = SDKSpell.Create(
        self.SpellSlots.Q,
        self.SpellData.Q.Range,
        self.SpellData.Q.Type
    )
    Champions.Q:SetSkillshot(
        self.SpellData.Q.Delay,
        self.SpellData.Q.Width,
        self.SpellData.Q.Speed,
        false
    )
    Champions.Q:SetDamage(
        self.SpellData.Q.BaseDamage,
        self.SpellData.Q.ADRatio,
        0,
        self.SpellData.Q.DamageType
    )

    -- Q3: Steel Tempest (Tornado)
    Champions.Q3 = SDKSpell.Create(
        self.SpellSlots.Q,
        self.SpellData.Q.TornadoRange,
        SkillshotType.Line
    )
    Champions.Q3:SetSkillshot(
        self.SpellData.Q.Delay,
        self.SpellData.Q.TornadoWidth,
        self.SpellData.Q.TornadoSpeed,
        false
    )

    -- W: Wind Wall
    Champions.W = SDKSpell.Create(
        self.SpellSlots.W,
        self.SpellData.W.Range,
        SkillshotType.Line
    )

    -- E: Sweeping Blade
    Champions.E = SDKSpell.Create(
        self.SpellSlots.E,
        self.SpellData.E.Range,
        SkillshotType.Targeted
    )
    Champions.E:SetDamage(
        self.SpellData.E.BaseDamage,
        self.SpellData.E.BonusADRatio,
        self.SpellData.E.APRatio,
        self.SpellData.E.DamageType
    )

    -- R: Last Breath
    Champions.R = SDKSpell.Create(
        self.SpellSlots.R,
        self.SpellData.R.Range,
        SkillshotType.Targeted
    )
    Champions.R:SetDamage(
        self.SpellData.R.BaseDamage,
        self.SpellData.R.ADRatio,
        0,
        self.SpellData.R.DamageType
    )
end

-- Pre-calculate buff hashes
function Yasuo:InitializeBuffHashes()
    self.BuffHashes.QStacks = Game.fnvhash("yasuoq3w")
    self.BuffHashes.Tornado = Game.fnvhash("yasuoq3w")
    self.BuffHashes.EDash = Game.fnvhash("yasuodashscalar")
    self.BuffHashes.RArmorPen = Game.fnvhash("yasuorarmpen")
    self.BuffHashes.PassiveShield = Game.fnvhash("yasuopassivemovementshield")
    self.BuffHashes.PassiveFlow = Game.fnvhash("yasuopassivestack")
    self.EMarkHash = Game.fnvhash("yasuoedashmarker")

    -- Initialize airborne buff hashes for R detection
    self:InitializeAirborneBuffs()
end

-- Initialize all airborne buff hashes for instant R detection
function Yasuo:InitializeAirborneBuffs()
    local airborneBuffNames = {
        -- Yasuo's own knockups
        "yasuoq3mis",
        "yasuo_q3_sound_hit",

        -- Other champion knockups
        "nautilusanchordrag", -- Nautilus R
        "malphiteufoshockwave", -- Malphite R
        "heaborneq", -- Hecarim E
        "MonkeyKingSpinToWin", -- Wukong R
        "OrianaDetonateCommand", -- Orianna R
        "chloebounce", -- Zac E
        "rocketsound", -- Tristana R (on enemy)
        "FioraRiposte", -- Fiora W (if stuns)
        "raborneq", -- Rek'Sai W
        "victer", -- Vi R
        "jaborneq", -- J4 EQ combo
        "ThreshQ", -- Thresh Q
        "BlitzcrankQ", -- Blitzcrank Q
        "ThreshQPull", -- Thresh Q second cast
        "AirborneState", -- Generic airborne
        "Stun", -- Some stuns count
        "Knockup", -- Generic knockup
        "KnockAway", -- Generic knockback
        "Suppression", -- For things like WW R

        -- More specific knockups
        "AlistarE", -- Alistar Q
        "chogathrupture", -- Cho'Gath Q
        "JannaR", -- Janna R
        "LeeSinRKick", -- Lee Sin R
        "NamiR", -- Nami R
        "RivenMartyr", -- Riven Q3
        "SionR", -- Sion R impact
        "VelkozE", -- Vel'Koz E
        "DravenDoubletoss", -- Draven E
        "GravesChargeShot", -- Graves R
        "SonaR", -- Sona R
        "BraumR", -- Braum R
        "SejuaniR", -- Sejuani R
        "LuluR", -- Lulu R
        "RekSaiE", -- Rek'Sai Burrowed W
        "VolibearQ", -- Volibear Q
        "OrnnR", -- Ornn R
        "PykeR", -- Pyke R
        "SylasE", -- Sylas E2
        "SylasR", -- Sylas stolen ults
        "YoneR", -- Yone R
        "SamiraR", -- Samira passive knock-up
        "RellR", -- Rell R
        "GwenR" -- Gwen R
    }

    for _, name in ipairs(airborneBuffNames) do
        self.AirborneBuffs[Game.fnvhash(name)] = true
    end

    -- Also add generic buff types
    self.AirborneBuffTypes = {
        [BuffType.Knockup] = true,
        [BuffType.Knockback] = true
    }
end

-- Update Q cast time based on attack speed
function Yasuo:UpdateQCastTime()
    local attackSpeed = Player.attackSpeed
    local baseAS = 0.67

    -- Q cast time scales with bonus attack speed
    -- Minimum is ~0.1333s at high AS
    local bonusAS = attackSpeed / baseAS - 1
    local reduction = bonusAS * self.QCastTimeData.ScalingFactor
    local castTime = self.QCastTimeData.BaseTime - (self.QCastTimeData.BaseTime * bonusAS * 0.5)

    self.State.QCastTime = math.max(self.QCastTimeData.MinTime, castTime)

    -- Update Q spell delay
    Champions.Q.delay = self.State.QCastTime
    Champions.Q3.delay = self.State.QCastTime
end

-- Main module initialization
function Yasuo:OnLoad()
    -- Verify champion
    if Player.charName ~= self.ChampionName then
        print("[Yasuo] Error: This script is for Yasuo only!")
        return false
    end

    -- Initialize core systems
    self:InitializeBuffHashes()
    self:InitializeSpells()

    -- Initialize sub-modules
    Menu:Initialize(self)
    Logic:Initialize(self)
    WindWall:Initialize(self)
    Dashing:Initialize(self)
    Utilities:Initialize(self)
    Drawings:Initialize(self)

    -- Register callbacks
    Callback.Bind(CallbackType.OnUpdate, function() self:OnUpdate() end)
    Callback.Bind(CallbackType.OnDraw, function() self:OnDraw() end)
    Callback.Bind(CallbackType.OnProcessSpell, function(...) self:OnProcessSpell(...) end)
    Callback.Bind(CallbackType.OnObjectCreate, function(...) self:OnObjectCreate(...) end)
    Callback.Bind(CallbackType.OnObjectDestroy, function(...) self:OnObjectDestroy(...) end)
    Callback.Bind(CallbackType.OnBuffGain, function(...) self:OnBuffGain(...) end)
    Callback.Bind(CallbackType.OnBuffLose, function(...) self:OnBuffLose(...) end)
    Callback.Bind(CallbackType.OnNewPath, function(...) self:OnNewPath(...) end)
    Callback.Bind(CallbackType.OnIssueOrder, function(...) return self:OnIssueOrder(...) end)

    print("=============================================")
    print("[Yasuo] THE OUTPLAY MACHINE v" .. self.Version)
    print("[Yasuo] Press SPACEBAR to win!")
    print("[Yasuo] All mechanics fully automated")
    print("=============================================")

    return true
end

-- Main update loop - THE SPACEBAR TO WIN ENGINE
function Yasuo:OnUpdate()
    -- Update dynamic values
    self:UpdateQCastTime()
    self:UpdateState()

    -- Always-on features (these run regardless of mode)
    self:AlwaysOnFeatures()

    -- Process based on orbwalker mode
    local mode = Orbwalker:GetMode()

    if mode == OrbwalkerMode.Combo then
        -- SPACEBAR IS PRESSED - OUTPLAY TIME
        Logic:Combo()
    elseif mode == OrbwalkerMode.Harass then
        Logic:Harass()
    elseif mode == OrbwalkerMode.LaneClear then
        Logic:LaneClear()
        Logic:JungleClear()
    elseif mode == OrbwalkerMode.LastHit then
        Logic:LastHit()
    elseif mode == OrbwalkerMode.Flee then
        Logic:Flee()
    end
end

-- Always-on features that run every tick
function Yasuo:AlwaysOnFeatures()
    -- Auto Wind Wall dangerous projectiles
    if Menu:IsEnabled("windwall", "autoBlock") then
        WindWall:AutoBlock()
    end

    -- Instant R on any airborne target
    if Menu:IsEnabled("ultimate", "instantR") then
        Logic:InstantR()
    end

    -- Auto stack Q
    if Menu:IsEnabled("combo", "autoStackQ") then
        Logic:AutoStackQ()
    end

    -- Process E-Q combo if pending
    if self.State.EQPending then
        Logic:ProcessEQ()
    end
end

-- Update internal state
function Yasuo:UpdateState()
    -- Update Q stacks / tornado status
    local qBuff = Player:FindBuff(self.BuffHashes.Tornado)
    if qBuff and qBuff.isValid then
        self.State.QStacks = qBuff.stacks or 0
        self.State.HasTornado = self.State.QStacks >= 2
    else
        self.State.QStacks = 0
        self.State.HasTornado = false
    end

    -- Update dash state
    local dashBuff = Player:FindBuff(self.BuffHashes.EDash)
    self.State.IsDashing = dashBuff ~= nil and dashBuff.isValid

    -- Update R armor pen buff
    local rBuff = Player:FindBuff(self.BuffHashes.RArmorPen)
    if rBuff and rBuff.isValid then
        self.State.HasRBuff = true
        self.State.RBuffEndTime = rBuff.endTime
    else
        self.State.HasRBuff = false
    end

    -- Update passive shield
    local shieldBuff = Player:FindBuff(self.BuffHashes.PassiveShield)
    self.State.ShieldActive = shieldBuff ~= nil and shieldBuff.isValid

    -- Update flow
    local flowBuff = Player:FindBuff(self.BuffHashes.PassiveFlow)
    if flowBuff and flowBuff.isValid then
        self.State.CurrentFlow = flowBuff.stacks or 0
    else
        self.State.CurrentFlow = 0
    end

    -- Clean up expired E marks
    self:CleanupEMarks()

    -- Update airblade/keyblade readiness
    self:UpdateAdvancedComboState()
end

-- Clean up expired E mark tracking
function Yasuo:CleanupEMarks()
    local currentTime = Game.time
    for networkId, expireTime in pairs(self.State.EMarkedTargets) do
        if currentTime >= expireTime then
            self.State.EMarkedTargets[networkId] = nil
        end
    end
end

-- Update advanced combo state (airblade, keyblade)
function Yasuo:UpdateAdvancedComboState()
    -- Airblade: Can do EQ -> R (need E, Q with tornado, R)
    self.State.AirbladeReady =
        Champions.E:IsReady() and
        Champions.Q:IsReady() and
        Champions.R:IsReady() and
        self.State.HasTornado

    -- Keyblade: Can do EQ -> Flash -> R (need flash too)
    local flash = Player:GetSpell(SpellSlot.Summoner1)
    local flash2 = Player:GetSpell(SpellSlot.Summoner2)
    local hasFlash = (flash and flash.name == "SummonerFlash" and flash.state == SpellState.Ready) or
                     (flash2 and flash2.name == "SummonerFlash" and flash2.state == SpellState.Ready)

    self.State.KeybladeReady = self.State.AirbladeReady and hasFlash
end

-- Drawing callback
function Yasuo:OnDraw()
    Drawings:OnDraw()
end

-- Process spell callback
function Yasuo:OnProcessSpell(unit, spell)
    if unit.isMe then
        -- Track our Q casts for stack management
        if spell.slot == self.SpellSlots.Q then
            self.State.LastQTime = Game.time
        end

        -- Track E dash
        if spell.slot == self.SpellSlots.E then
            local target = spell.target
            if target then
                self.State.IsDashing = true
                self.State.DashTarget = target
                self.State.DashStartTime = Game.time
                self.State.DashEndTime = Game.time + self.SpellData.E.DashTime

                -- Calculate end position
                local direction = (target.position - Player.position):Normalized()
                self.State.DashEndPosition = target.position + direction * 50

                -- Mark target with E cooldown
                local eLevel = Player:GetSpell(self.SpellSlots.E).level
                local markDuration = self.SpellData.E.MarkDuration[eLevel] or 10
                self.State.EMarkedTargets[target.networkId] = Game.time + markDuration

                -- Set EQ pending flag for combo
                if Champions.Q:IsReady() then
                    self.State.EQPending = true
                end
            end
        end

        -- Track W cast
        if spell.slot == self.SpellSlots.W then
            self.State.WindWallActive = true
            self.State.WindWallPosition = spell.endPosition
            self.State.WindWallEndTime = Game.time + self.SpellData.W.WallDuration
        end
    else
        -- Enemy spell cast - check for Wind Wall
        if unit.isEnemy then
            WindWall:OnEnemySpell(unit, spell)
        end
    end

    -- Forward to other modules
    Logic:OnProcessSpell(unit, spell)
    Dashing:OnProcessSpell(unit, spell)
end

-- Object creation callback
function Yasuo:OnObjectCreate(object)
    if object and object.isValid then
        -- Track enemy projectiles for Wind Wall
        if object.isEnemy or object.isMissile then
            WindWall:OnMissileCreate(object)
        end
    end
end

-- Object destruction callback
function Yasuo:OnObjectDestroy(object)
    if object then
        WindWall:OnMissileDestroy(object)
    end
end

-- Buff gain callback
function Yasuo:OnBuffGain(unit, buff)
    if not unit or not buff then return end

    -- Track enemy airborne for instant R
    if unit.isEnemy and unit.isHero then
        if self:IsAirborneBuff(buff) then
            Logic:OnEnemyAirborne(unit, buff)
        end
    end

    -- Track our buffs
    if unit.isMe then
        if buff.hash == self.BuffHashes.Tornado then
            self.State.HasTornado = true
        end
    end
end

-- Buff lose callback
function Yasuo:OnBuffLose(unit, buff)
    if unit.isMe then
        if buff.hash == self.BuffHashes.Tornado then
            self.State.HasTornado = false
            self.State.QStacks = 0
        end

        if buff.hash == self.BuffHashes.EDash then
            self.State.IsDashing = false
            self.State.DashTarget = nil
            self.State.EQPending = false
        end

        if buff.hash == self.BuffHashes.PassiveShield then
            self.State.ShieldActive = false
        end
    end
end

-- Check if buff makes target airborne
function Yasuo:IsAirborneBuff(buff)
    if not buff then return false end

    -- Check hash
    if self.AirborneBuffs[buff.hash] then
        return true
    end

    -- Check type
    if self.AirborneBuffTypes[buff.type] then
        return true
    end

    return false
end

-- Path change callback
function Yasuo:OnNewPath(unit, path)
    if unit.isEnemy and unit.isHero then
        Utilities:UpdatePathData(unit, path)
    end

    Dashing:OnNewPath(unit, path)
end

-- Issue order callback for E optimization
function Yasuo:OnIssueOrder(order, position, target)
    -- Let dashing module handle movement during dashes
    return Dashing:OnIssueOrder(order, position, target)
end

-- Check if we can E to a target
function Yasuo:CanDashTo(target)
    if not target then return false end
    if not target.isValid then return false end
    if target.isDead then return false end

    -- Check if marked
    local expireTime = self.State.EMarkedTargets[target.networkId]
    if expireTime and Game.time < expireTime then
        return false
    end

    -- Check range
    if Player.position:Distance(target.position) > self.SpellData.E.Range then
        return false
    end

    return true
end

-- Clean unload
function Yasuo:OnUnload()
    Callback.Unbind(CallbackType.OnUpdate)
    Callback.Unbind(CallbackType.OnDraw)
    Callback.Unbind(CallbackType.OnProcessSpell)
    Callback.Unbind(CallbackType.OnObjectCreate)
    Callback.Unbind(CallbackType.OnObjectDestroy)
    Callback.Unbind(CallbackType.OnBuffGain)
    Callback.Unbind(CallbackType.OnBuffLose)
    Callback.Unbind(CallbackType.OnNewPath)
    Callback.Unbind(CallbackType.OnIssueOrder)

    print("[Yasuo] Unloaded. GG EZ.")
end

-- Register unload callback
Callback.Bind(CallbackType.OnUnload, function() Yasuo:OnUnload() end)

-- Initialize the module
return Yasuo:OnLoad()
