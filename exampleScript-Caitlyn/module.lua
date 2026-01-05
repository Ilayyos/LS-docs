--[[
    Caitlyn - The Sheriff of Piltover
    Super Sophisticated Champion Script

    Features:
    - Advanced Q prediction with collision detection
    - Intelligent trap placement (W) on CC'd targets, brush control, zone denial
    - E-Q combo with perfect timing and animation canceling
    - R execute calculator with damage prediction and interrupt detection
    - Headshot passive tracking and optimization
    - Advanced kiting and orbwalker integration
    - Smart target selection based on headshot stacks

    Author: GreatSharp SDK Example
    Version: 2.0.0
]]

local Caitlyn = {}

-- Module dependencies
local Menu = require("menu")
local Logic = require("logic")
local Drawings = require("drawings")
local Utilities = require("utilities")

-- Champion identification
Caitlyn.ChampionName = "Caitlyn"
Caitlyn.Version = "2.0.0"

-- Spell slot configurations
Caitlyn.SpellSlots = {
    Q = SpellSlot.Q,
    W = SpellSlot.W,
    E = SpellSlot.E,
    R = SpellSlot.R
}

-- Spell data configurations
Caitlyn.SpellData = {
    Q = {
        Range = 1300,
        Speed = 2200,
        Delay = 0.625,
        Width = 90,
        Type = SkillshotType.Line,
        Collision = false,
        DamageType = DamageType.Physical,
        ExtendedRange = 1300, -- After passing through first target
        WidthEnd = 180, -- Q expands after hitting first target
        BaseDamage = { 50, 90, 130, 170, 210 },
        ADRatio = { 1.25, 1.45, 1.65, 1.85, 2.05 },
        PassthroughReduction = 0.6 -- 60% damage on passthrough
    },
    W = {
        Range = 800,
        TrapDuration = 30,
        RootDuration = { 1.5, 1.75, 2.0, 2.25, 2.5 },
        ArmTime = 1.1,
        MaxTraps = { 3, 3, 4, 4, 5 },
        TriggerRadius = 67.5,
        VisionRadius = 350,
        BaseDamage = { 60, 105, 150, 195, 240 },
        APRatio = 0.8,
        BonusADRatio = { 0.4, 0.55, 0.7, 0.85, 1.0 }
    },
    E = {
        Range = 750,
        Speed = 1600,
        Delay = 0.15,
        Width = 70,
        Type = SkillshotType.Line,
        Collision = true,
        CollisionFlags = CollisionFlag.Minion + CollisionFlag.Hero + CollisionFlag.Wall,
        DashDistance = 390,
        DashSpeed = 1000,
        SlowAmount = 0.5,
        SlowDuration = 1.0,
        BaseDamage = { 80, 130, 180, 230, 280 },
        APRatio = 0.8,
        DamageType = DamageType.Magical
    },
    R = {
        Range = { 3500, 4000, 4500 },
        ChannelTime = 1.0,
        TravelSpeed = 3200,
        DamageType = DamageType.Physical,
        BaseDamage = { 300, 525, 750 },
        BonusADRatio = 2.0,
        MissingHealthRatio = 0.25 -- 25% missing health as bonus damage
    }
}

-- Passive data: Headshot
Caitlyn.PassiveData = {
    Name = "Headshot",
    BuffName = "caitlynheadshotready",
    BuffHash = 0, -- Will be calculated on load
    StacksRequired = {
        Normal = 6,
        InBrush = 3
    },
    BonusDamage = {
        Base = 0.5, -- 50% + 125% crit chance as bonus damage
        CritRatio = 1.25
    },
    TrapBonusDamage = {
        ADRatio = { 0.4, 0.55, 0.7, 0.85, 1.0 }, -- Based on W level
        CritRatio = { 0.3125, 0.4375, 0.5625, 0.6875, 0.8125 }
    }
}

-- Internal state tracking
Caitlyn.State = {
    IsChannelingR = false,
    RTarget = nil,
    RStartTime = 0,
    ActiveTraps = {},
    LastECastTime = 0,
    EQComboActive = false,
    HeadshotReady = false,
    HeadshotStacks = 0,
    InBrush = false,
    LastBrushCheck = 0
}

-- Buff name hashes for performance
Caitlyn.BuffHashes = {
    HeadshotReady = 0,
    HeadshotStacks = 0,
    TrapDebuff = 0,
    NetSlow = 0,
    RChannel = 0
}

-- Initialize spell objects
function Caitlyn:InitializeSpells()
    -- Q: Piltover Peacemaker
    Champions.Q = SDKSpell.Create(
        self.SpellSlots.Q,
        self.SpellData.Q.Range,
        self.SpellData.Q.Type
    )
    Champions.Q:SetSkillshot(
        self.SpellData.Q.Delay,
        self.SpellData.Q.Width,
        self.SpellData.Q.Speed,
        self.SpellData.Q.Collision
    )
    Champions.Q:SetDamage(
        self.SpellData.Q.BaseDamage,
        self.SpellData.Q.ADRatio,
        0, -- No AP ratio
        self.SpellData.Q.DamageType
    )

    -- W: Yordle Snap Trap
    Champions.W = SDKSpell.Create(
        self.SpellSlots.W,
        self.SpellData.W.Range,
        SkillshotType.Circle
    )
    Champions.W:SetSkillshot(0.25, 67.5, math.huge, false)

    -- E: 90 Caliber Net
    Champions.E = SDKSpell.Create(
        self.SpellSlots.E,
        self.SpellData.E.Range,
        self.SpellData.E.Type
    )
    Champions.E:SetSkillshot(
        self.SpellData.E.Delay,
        self.SpellData.E.Width,
        self.SpellData.E.Speed,
        self.SpellData.E.Collision
    )
    Champions.E:SetCollisionFlags(self.SpellData.E.CollisionFlags)
    Champions.E:SetDamage(
        self.SpellData.E.BaseDamage,
        0, -- No AD ratio
        self.SpellData.E.APRatio,
        self.SpellData.E.DamageType
    )

    -- R: Ace in the Hole
    Champions.R = SDKSpell.Create(
        self.SpellSlots.R,
        self.SpellData.R.Range[1], -- Will be updated based on level
        SkillshotType.Targeted
    )
    Champions.R:SetDamage(
        self.SpellData.R.BaseDamage,
        self.SpellData.R.BonusADRatio,
        0,
        self.SpellData.R.DamageType
    )
end

-- Pre-calculate buff hashes for performance
function Caitlyn:InitializeBuffHashes()
    self.BuffHashes.HeadshotReady = Game.fnvhash("caitlynheadshotready")
    self.BuffHashes.HeadshotStacks = Game.fnvhash("caitlynheadshotcount")
    self.BuffHashes.TrapDebuff = Game.fnvhash("caitlynyordletrapdebuff")
    self.BuffHashes.NetSlow = Game.fnvhash("caitlynentrapmentmissile")
    self.BuffHashes.RChannel = Game.fnvhash("caitlynaceinthehole")
end

-- Update R range based on skill level
function Caitlyn:UpdateRRange()
    local rLevel = Player:GetSpell(self.SpellSlots.R).level
    if rLevel > 0 then
        local newRange = self.SpellData.R.Range[rLevel]
        Champions.R:SetRange(newRange)
    end
end

-- Main module initialization
function Caitlyn:OnLoad()
    -- Verify champion
    if Player.charName ~= self.ChampionName then
        print("[Caitlyn] Error: This script is for Caitlyn only!")
        return false
    end

    -- Initialize core systems
    self:InitializeBuffHashes()
    self:InitializeSpells()

    -- Initialize sub-modules
    Menu:Initialize(self)
    Logic:Initialize(self)
    Drawings:Initialize(self)
    Utilities:Initialize(self)

    -- Register callbacks
    Callback.Bind(CallbackType.OnUpdate, function() self:OnUpdate() end)
    Callback.Bind(CallbackType.OnDraw, function() self:OnDraw() end)
    Callback.Bind(CallbackType.OnProcessSpell, function(...) self:OnProcessSpell(...) end)
    Callback.Bind(CallbackType.OnObjectCreate, function(...) self:OnObjectCreate(...) end)
    Callback.Bind(CallbackType.OnObjectDestroy, function(...) self:OnObjectDestroy(...) end)
    Callback.Bind(CallbackType.OnBuffGain, function(...) self:OnBuffGain(...) end)
    Callback.Bind(CallbackType.OnBuffLose, function(...) self:OnBuffLose(...) end)
    Callback.Bind(CallbackType.OnNewPath, function(...) self:OnNewPath(...) end)
    Callback.Bind(CallbackType.OnIssueOrder, function(...) self:OnIssueOrder(...) end)

    print(string.format("[Caitlyn] v%s loaded successfully!", self.Version))
    return true
end

-- Main update loop
function Caitlyn:OnUpdate()
    -- Update dynamic values
    self:UpdateRRange()
    self:UpdatePassiveState()
    self:UpdateBrushState()

    -- Process logic based on orbwalker mode
    local mode = Orbwalker:GetMode()

    if mode == OrbwalkerMode.Combo then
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

    -- Always-on logic regardless of mode
    Logic:AutoTrap()
    Logic:AutoR()
    Logic:AntiGapcloser()
    Logic:InterruptDangerousSpells()
end

-- Update headshot passive state
function Caitlyn:UpdatePassiveState()
    local headshotBuff = Player:FindBuff(self.BuffHashes.HeadshotReady)
    self.State.HeadshotReady = headshotBuff ~= nil and headshotBuff.isValid

    local stacksBuff = Player:FindBuff(self.BuffHashes.HeadshotStacks)
    if stacksBuff and stacksBuff.isValid then
        self.State.HeadshotStacks = stacksBuff.stacks
    else
        self.State.HeadshotStacks = 0
    end
end

-- Check if player is in brush for faster headshot stacking
function Caitlyn:UpdateBrushState()
    local currentTime = Game.time
    if currentTime - self.State.LastBrushCheck < 0.1 then
        return
    end
    self.State.LastBrushCheck = currentTime

    -- Check if player position is in brush
    self.State.InBrush = NavMesh:IsInBrush(Player.position)
end

-- Drawing callback
function Caitlyn:OnDraw()
    Drawings:OnDraw()
end

-- Process spell callback for tracking
function Caitlyn:OnProcessSpell(unit, spell)
    if unit.isMe then
        -- Track E cast for E-Q combo
        if spell.slot == self.SpellSlots.E then
            self.State.LastECastTime = Game.time
            self.State.EQComboActive = Menu:IsEnabled("combo", "eqCombo")
        end

        -- Track R channel start
        if spell.slot == self.SpellSlots.R then
            self.State.IsChannelingR = true
            self.State.RTarget = spell.target
            self.State.RStartTime = Game.time
        end
    end

    -- Forward to logic for gapcloser/interrupt detection
    Logic:OnProcessSpell(unit, spell)
end

-- Object creation callback for trap tracking
function Caitlyn:OnObjectCreate(object)
    if object and object.isValid then
        -- Track our traps
        if object.name:find("Caitlyn_Base_W_Indicator") or
           object.name:find("Caitlyn_W_Trap") then
            table.insert(self.State.ActiveTraps, {
                object = object,
                position = object.position,
                creationTime = Game.time,
                expirationTime = Game.time + self.SpellData.W.TrapDuration
            })
        end
    end
end

-- Object destruction callback
function Caitlyn:OnObjectDestroy(object)
    if object then
        -- Remove destroyed traps from tracking
        for i = #self.State.ActiveTraps, 1, -1 do
            if self.State.ActiveTraps[i].object == object or
               not self.State.ActiveTraps[i].object.isValid then
                table.remove(self.State.ActiveTraps, i)
            end
        end
    end
end

-- Buff gain callback
function Caitlyn:OnBuffGain(unit, buff)
    if not unit or not buff then return end

    -- Track enemy CC for auto trap
    if unit.isEnemy and unit.isHero then
        Logic:OnEnemyCC(unit, buff)
    end

    -- Track R channel interruption
    if unit.isMe and self.State.IsChannelingR then
        -- Check for CC that interrupts channels
        if Utilities:IsChannelInterruptingCC(buff.type) then
            self.State.IsChannelingR = false
            self.State.RTarget = nil
        end
    end
end

-- Buff lose callback
function Caitlyn:OnBuffLose(unit, buff)
    if unit.isMe then
        -- R channel ended
        if buff.hash == self.BuffHashes.RChannel then
            self.State.IsChannelingR = false
            self.State.RTarget = nil
        end
    end
end

-- Path change callback for prediction enhancement
function Caitlyn:OnNewPath(unit, path)
    -- Used by prediction system for better accuracy
    if unit.isEnemy and unit.isHero then
        Utilities:UpdatePathData(unit, path)
    end
end

-- Issue order callback for input blocking during R channel
function Caitlyn:OnIssueOrder(order, position, target)
    -- Block movement during R channel if enabled
    if self.State.IsChannelingR and Menu:IsEnabled("ultimate", "blockMoveDuringR") then
        if order == IssueOrderType.MoveTo then
            return false -- Block the order
        end
    end
    return true
end

-- Clean unload
function Caitlyn:OnUnload()
    Callback.Unbind(CallbackType.OnUpdate)
    Callback.Unbind(CallbackType.OnDraw)
    Callback.Unbind(CallbackType.OnProcessSpell)
    Callback.Unbind(CallbackType.OnObjectCreate)
    Callback.Unbind(CallbackType.OnObjectDestroy)
    Callback.Unbind(CallbackType.OnBuffGain)
    Callback.Unbind(CallbackType.OnBuffLose)
    Callback.Unbind(CallbackType.OnNewPath)
    Callback.Unbind(CallbackType.OnIssueOrder)

    print("[Caitlyn] Unloaded successfully!")
end

-- Register unload callback
Callback.Bind(CallbackType.OnUnload, function() Caitlyn:OnUnload() end)

-- Initialize the module
return Caitlyn:OnLoad()
