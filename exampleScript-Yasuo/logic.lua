--[[
    Yasuo Combat Logic
    "Press Spacebar to Win" Core Engine

    This module handles:
    - Full combo automation
    - Perfect Q/Q3 usage
    - EQ combo execution
    - Instant R on airborne targets
    - Airblade, Keyblade, Beyblade combos
    - Auto Q stacking
    - Smart target selection

    Just press SPACEBAR and watch the magic happen!
]]

local Logic = {}

-- Module references
Logic.Yasuo = nil
Logic.Menu = nil
Logic.Utilities = nil
Logic.Dashing = nil

-- Airborne target tracking
Logic.AirborneTargets = {} -- { unit = unit, startTime = time, duration = duration }

-- Combo state
Logic.ComboState = {
    Target = nil,
    Phase = "idle", -- idle, engage, damage, execute
    LastAction = "",
    LastActionTime = 0
}

-- EQ combo timing
Logic.EQTiming = {
    OptimalCastTime = 0.1, -- Cast Q 0.1s after E starts
    MaxCastWindow = 0.4 -- Max time to cast Q during E
}

-- Initialize logic module
function Logic:Initialize(yasuo)
    self.Yasuo = yasuo
    self.Menu = require("menu")
    self.Utilities = require("utilities")
    self.Dashing = require("dashing")
end

--[[
    =====================================
    COMBO - THE OUTPLAY ENGINE
    =====================================
]]

function Logic:Combo()
    -- Get optimal target
    local target = self:GetComboTarget()
    if not target then return end

    self.ComboState.Target = target

    -- Check for advanced combo opportunities first
    if self:TryAdvancedCombo(target) then
        return
    end

    -- Standard combo flow
    self:ExecuteStandardCombo(target)
end

-- Get the best combo target
function Logic:GetComboTarget()
    local qRange = self.Yasuo.State.HasTornado
        and self.Yasuo.SpellData.Q.TornadoRange
        or self.Yasuo.SpellData.Q.Range

    local maxRange = math.max(qRange, self.Yasuo.SpellData.R.Range)
    local targets = {}

    local enemies = ObjectManager:GetEnemyHeroes()
    for _, enemy in ipairs(enemies) do
        if self.Utilities:IsValidTarget(enemy, maxRange) then
            -- Check if enabled in menu
            if self.Menu:IsChampionEnabled("combo", "combo_", enemy.charName) then
                local priority = self.Menu:GetChampionPriority("combo", "comboPrio_", enemy.charName)
                local distance = Player.position:Distance(enemy.position)

                -- Score calculation
                local score = priority * 100
                score = score - distance / 10 -- Closer = better
                score = score + (self:IsAirborne(enemy) and 500 or 0) -- Airborne = highest priority
                score = score + (self:IsKillable(enemy) and 300 or 0) -- Killable = high priority
                score = score + (self.Yasuo:CanDashTo(enemy) and 50 or 0) -- Can E to = bonus

                table.insert(targets, { unit = enemy, score = score, distance = distance })
            end
        end
    end

    -- Sort by score (highest first)
    table.sort(targets, function(a, b) return a.score > b.score end)

    return targets[1] and targets[1].unit or nil
end

-- Execute standard combo
function Logic:ExecuteStandardCombo(target)
    local distance = Player.position:Distance(target.position)

    -- Phase 1: Engage (get in range)
    if distance > self.Yasuo.SpellData.Q.Range then
        if self.Menu:IsEnabled("combo", "eGapclose") then
            self:GapcloseWithE(target)
            return
        end
    end

    -- Phase 2: Damage
    -- If we're dashing, try EQ
    if self.Yasuo.State.IsDashing then
        if self.Menu:IsEnabled("combo", "eqCombo") then
            self:TryEQ(target)
        end
        return
    end

    -- Use Q3 (Tornado)
    if self.Yasuo.State.HasTornado and self.Menu:IsEnabled("combo", "useQ3") then
        if self:CastQ3(target) then
            return
        end
    end

    -- Use Q (Normal)
    if self.Menu:IsEnabled("combo", "useQ") then
        if self:CastQ(target) then
            return
        end
    end

    -- Use E for damage if in range
    if self.Menu:IsEnabled("combo", "useE") and distance <= self.Yasuo.SpellData.E.Range then
        if self:CastE(target) then
            return
        end
    end

    -- Phase 3: Execute with R
    if self.Menu:IsEnabled("combo", "useR") then
        if self:IsAirborne(target) then
            self:CastR(target)
        end
    end
end

-- Try advanced combos (Airblade, Keyblade, Beyblade)
function Logic:TryAdvancedCombo(target)
    -- Keyblade check (highest priority)
    if self.Menu:IsEnabled("advanced", "enableKeyblade") then
        if self:TryKeyblade(target) then
            return true
        end
    end

    -- Airblade check
    if self.Menu:IsEnabled("advanced", "enableAirblade") then
        if self:TryAirblade(target) then
            return true
        end
    end

    -- Beyblade check
    if self.Menu:IsEnabled("advanced", "enableBeyblade") then
        if self:TryBeyblade(target) then
            return true
        end
    end

    return false
end

--[[
    =====================================
    Q CASTING
    =====================================
]]

-- Cast Q (Normal)
function Logic:CastQ(target)
    if not Champions.Q:IsReady() then return false end

    local distance = Player.position:Distance(target.position)

    if distance <= self.Yasuo.SpellData.Q.Range then
        local prediction = Champions.Q:GetPrediction(target)
        if prediction and prediction.hitChance >= HitChance.High then
            Champions.Q:Cast(prediction.castPosition)
            return true
        end
    end

    return false
end

-- Cast Q3 (Tornado)
function Logic:CastQ3(target)
    if not Champions.Q:IsReady() then return false end
    if not self.Yasuo.State.HasTornado then return false end

    local distance = Player.position:Distance(target.position)

    if distance <= self.Yasuo.SpellData.Q.TornadoRange then
        local prediction = Champions.Q3:GetPrediction(target)
        if prediction and prediction.hitChance >= HitChance.High then
            Champions.Q:Cast(prediction.castPosition)
            return true
        end
    end

    return false
end

-- Auto stack Q on minions/monsters when no enemy nearby
function Logic:AutoStackQ()
    if self.Yasuo.State.HasTornado then return end -- Already have tornado
    if not Champions.Q:IsReady() then return end

    -- Don't stack if enemy hero is nearby and we want to save Q
    local nearbyEnemy = self.Utilities:GetNearestEnemy(self.Yasuo.SpellData.Q.TornadoRange)
    if nearbyEnemy and self.Menu:IsEnabled("combo", "qStackPriority") then
        -- Try to hit enemy instead
        local prediction = Champions.Q:GetPrediction(nearbyEnemy)
        if prediction and prediction.hitChance >= HitChance.Medium then
            Champions.Q:Cast(prediction.castPosition)
            return
        end
    end

    -- Stack on minions
    local minions = ObjectManager:GetEnemyMinions(self.Yasuo.SpellData.Q.Range)
    if #minions > 0 then
        local bestMinion = self:GetBestQStackTarget(minions)
        if bestMinion then
            Champions.Q:Cast(bestMinion.position)
        end
    end

    -- Stack on jungle monsters
    local monsters = ObjectManager:GetJungleMonsters(self.Yasuo.SpellData.Q.Range)
    if #monsters > 0 then
        Champions.Q:Cast(monsters[1].position)
    end
end

function Logic:GetBestQStackTarget(minions)
    -- Find minion that will hit most minions in a line
    local bestMinion = nil
    local bestCount = 0

    for _, minion in ipairs(minions) do
        if minion and minion.isValid then
            local count = self:CountMinionsInQLine(minion.position, minions)
            if count > bestCount then
                bestCount = count
                bestMinion = minion
            end
        end
    end

    return bestMinion
end

function Logic:CountMinionsInQLine(targetPos, minions)
    local count = 0
    local direction = (targetPos - Player.position):Normalized()
    local qWidth = self.Yasuo.SpellData.Q.Width

    for _, minion in ipairs(minions) do
        if minion and minion.isValid then
            local dist = self.Utilities:GetDistanceToLine(
                minion.position,
                Player.position,
                targetPos
            )
            if dist <= qWidth then
                count = count + 1
            end
        end
    end

    return count
end

--[[
    =====================================
    E CASTING AND GAPCLOSING
    =====================================
]]

-- Cast E on target
function Logic:CastE(target)
    if not Champions.E:IsReady() then return false end
    if not self.Yasuo:CanDashTo(target) then return false end

    Champions.E:Cast(target)
    return true
end

-- Gapclose to target using E (through minions if needed)
function Logic:GapcloseWithE(target)
    if not Champions.E:IsReady() then return end
    if not self.Menu:IsEnabled("combo", "eThroughMinions") then
        -- Direct dash only
        if self.Yasuo:CanDashTo(target) then
            Champions.E:Cast(target)
        end
        return
    end

    -- Use Dashing module for pathing
    local path = self.Dashing:GetPathToTarget(target)
    if path and #path > 0 then
        local nextDash = path[1]
        if nextDash and self.Yasuo:CanDashTo(nextDash) then
            Champions.E:Cast(nextDash)
        end
    elseif self.Yasuo:CanDashTo(target) then
        Champions.E:Cast(target)
    end
end

--[[
    =====================================
    EQ COMBO
    =====================================
]]

-- Try to execute EQ during dash
function Logic:TryEQ(target)
    if not self.Yasuo.State.IsDashing then return false end
    if not Champions.Q:IsReady() then return false end

    local timeSinceE = Game.time - self.Yasuo.State.DashStartTime

    -- Optimal EQ timing
    if timeSinceE >= self.EQTiming.OptimalCastTime and
       timeSinceE <= self.EQTiming.MaxCastWindow then
        -- EQ is a circular AOE around Yasuo
        -- Just cast Q, it will be the circular version
        Champions.Q:Cast(target.position)
        return true
    end

    return false
end

-- Process pending EQ (called from main update)
function Logic:ProcessEQ()
    if not self.Yasuo.State.EQPending then return end
    if not self.Yasuo.State.IsDashing then
        self.Yasuo.State.EQPending = false
        return
    end

    local target = self.ComboState.Target or self.Yasuo.State.DashTarget
    if target and Champions.Q:IsReady() then
        self:TryEQ(target)
    end
end

--[[
    =====================================
    R CASTING - INSTANT ON AIRBORNE
    =====================================
]]

-- Instant R on any airborne target
function Logic:InstantR()
    if not Champions.R:IsReady() then return end
    if not self.Menu:IsEnabled("ultimate", "instantR") then return end

    -- Get all airborne targets in R range
    local airborneTargets = self:GetAirborneTargetsInRange()
    if #airborneTargets == 0 then return end

    -- Check min targets
    local minTargets = self.Menu:GetValue("ultimate", "rMinTargets") or 1
    if #airborneTargets < minTargets then
        -- Wait for more targets?
        if self.Menu:IsEnabled("ultimate", "waitForMaxTargets") then
            local maxWait = (self.Menu:GetValue("ultimate", "maxWaitTime") or 30) / 100
            local oldestAirborne = airborneTargets[1]
            if oldestAirborne.remainingTime > maxWait then
                return -- Wait for more targets
            end
        elseif minTargets > 1 then
            return -- Not enough targets
        end
    end

    -- Get best target to R
    local bestTarget = self:GetBestRTarget(airborneTargets)
    if bestTarget then
        -- Safety checks
        if self:IsRSafe(bestTarget.unit) then
            Champions.R:Cast(bestTarget.unit)
        end
    end
end

-- Cast R in combo
function Logic:CastR(target)
    if not Champions.R:IsReady() then return false end
    if not self:IsAirborne(target) then return false end
    if not self.Menu:IsChampionEnabled("ultimate", "r_", target.charName) then return false end

    if self:IsRSafe(target) then
        Champions.R:Cast(target)
        return true
    end

    return false
end

-- Get all airborne targets in R range
function Logic:GetAirborneTargetsInRange()
    local targets = {}
    local rRange = self.Yasuo.SpellData.R.Range

    local enemies = ObjectManager:GetEnemyHeroes()
    for _, enemy in ipairs(enemies) do
        if self.Utilities:IsValidTarget(enemy, rRange) then
            local airborneData = self:GetAirborneData(enemy)
            if airborneData then
                table.insert(targets, {
                    unit = enemy,
                    startTime = airborneData.startTime,
                    remainingTime = airborneData.remainingTime,
                    priority = self.Menu:GetChampionPriority("ultimate", "rPrio_", enemy.charName)
                })
            end
        end
    end

    -- Sort by remaining time (least first) to not miss the window
    table.sort(targets, function(a, b) return a.remainingTime < b.remainingTime end)

    return targets
end

-- Get best target for R
function Logic:GetBestRTarget(airborneTargets)
    if #airborneTargets == 0 then return nil end

    local minAirborneTime = (self.Menu:GetValue("ultimate", "minAirborneTime") or 15) / 100

    -- Filter by minimum airborne time
    local validTargets = {}
    for _, target in ipairs(airborneTargets) do
        if target.remainingTime >= minAirborneTime then
            -- Check champion enabled
            if self.Menu:IsChampionEnabled("ultimate", "r_", target.unit.charName) then
                table.insert(validTargets, target)
            end
        end
    end

    if #validTargets == 0 then return nil end

    -- Prioritize multi-R if enabled
    if self.Menu:IsEnabled("ultimate", "prioritizeMultiR") and #validTargets > 1 then
        -- R will hit all airborne in range, so just pick highest priority
    end

    -- Sort by priority
    table.sort(validTargets, function(a, b) return a.priority > b.priority end)

    -- Kill secure check
    if self.Menu:IsEnabled("ultimate", "rKillSecure") then
        for _, target in ipairs(validTargets) do
            if self:CanKillWithR(target.unit) then
                return target
            end
        end
    end

    return validTargets[1]
end

-- Check if R is safe to cast
function Logic:IsRSafe(target)
    -- Turret check
    if not self.Menu:IsEnabled("ultimate", "rUnderTurret") then
        if self.Utilities:IsUnderEnemyTurret(target.position) then
            return false
        end
    end

    return true
end

-- Check if target is airborne
function Logic:IsAirborne(target)
    return self:GetAirborneData(target) ~= nil
end

-- Get airborne data for target
function Logic:GetAirborneData(target)
    local buffs = target:GetBuffs()
    for _, buff in ipairs(buffs) do
        if buff and buff.isValid then
            if self.Yasuo.AirborneBuffs[buff.hash] or
               self.Yasuo.AirborneBuffTypes[buff.type] then
                return {
                    startTime = buff.startTime,
                    remainingTime = buff.endTime - Game.time
                }
            end
        end
    end
    return nil
end

-- Callback when enemy becomes airborne
function Logic:OnEnemyAirborne(unit, buff)
    -- Store airborne data
    self.AirborneTargets[unit.networkId] = {
        unit = unit,
        startTime = Game.time,
        duration = buff.endTime - buff.startTime
    }

    -- Instant R if enabled
    if self.Menu:IsEnabled("ultimate", "instantR") then
        self:InstantR()
    end
end

-- Check if can kill with R
function Logic:CanKillWithR(target)
    local rDamage = Champions.R:GetDamage(target)
    return target.health <= rDamage
end

--[[
    =====================================
    ADVANCED COMBOS
    =====================================
]]

-- Beyblade: EQ3 during E for instant knockup
function Logic:TryBeyblade(target)
    if not self.Yasuo.State.HasTornado then return false end
    if not Champions.E:IsReady() then return false end
    if not Champions.Q:IsReady() then return false end

    local distance = Player.position:Distance(target.position)
    if distance > self.Yasuo.SpellData.E.Range then return false end
    if not self.Yasuo:CanDashTo(target) then return false end

    -- Execute: E -> Q3 during dash
    Champions.E:Cast(target)
    self.Yasuo.State.EQPending = true

    return true
end

-- Airblade: EQ->R for extra damage
function Logic:TryAirblade(target)
    if not self.Yasuo.State.AirbladeReady then return false end
    if not self:IsAirborne(target) then return false end

    local distance = Player.position:Distance(target.position)

    -- Need to be able to E to target or nearby unit
    local eTarget = self:GetETargetForAirblade(target)
    if not eTarget then return false end

    -- Execute: E to target -> Q during dash -> R
    Champions.E:Cast(eTarget)
    self.Yasuo.State.EQPending = true

    -- R will be cast after EQ due to instant R system
    return true
end

-- Keyblade: EQ->Flash->R for max range and damage
function Logic:TryKeyblade(target)
    if not self.Yasuo.State.KeybladeReady then return false end

    -- Check if keyblade key is pressed (for manual trigger)
    local keybladeKey = self.Menu:GetValue("advanced", "flashKeybladeKey")
    if not Game.IsKeyDown(keybladeKey) then return false end

    local distance = Player.position:Distance(target.position)

    -- Need EQ first
    local eTarget = self:GetETargetForAirblade(target)
    if not eTarget then return false end

    -- Calculate if we can Flash->R after EQ
    local flashRange = 425
    local rRange = self.Yasuo.SpellData.R.Range

    -- Execute: E -> Q -> Flash -> R
    Champions.E:Cast(eTarget)
    self.Yasuo.State.EQPending = true

    -- Flash and R will be handled by the combo system after Q hits

    return true
end

-- Get E target for airblade (can be the target or nearby unit)
function Logic:GetETargetForAirblade(target)
    -- Direct E
    if self.Yasuo:CanDashTo(target) then
        return target
    end

    -- E through minion towards target
    local minions = ObjectManager:GetEnemyMinions(self.Yasuo.SpellData.E.Range)
    for _, minion in ipairs(minions) do
        if self.Yasuo:CanDashTo(minion) then
            -- Check if dashing to this minion gets us closer to target
            local direction = (minion.position - Player.position):Normalized()
            local endPos = minion.position + direction * 50
            if endPos:Distance(target.position) < Player.position:Distance(target.position) then
                return minion
            end
        end
    end

    return nil
end

--[[
    =====================================
    HARASS
    =====================================
]]

function Logic:Harass()
    local target = TargetSelector:GetTarget(
        self.Yasuo.SpellData.Q.TornadoRange,
        DamageType.Physical
    )

    if not target then return end
    if not self.Menu:IsChampionEnabled("harass", "harass_", target.charName) then return end

    local distance = Player.position:Distance(target.position)

    -- Q3 harass (safe poke)
    if self.Menu:IsEnabled("harass", "useQ3") and self.Yasuo.State.HasTornado then
        self:CastQ3(target)
        return
    end

    -- Q harass
    if self.Menu:IsEnabled("harass", "useQ") then
        if distance <= self.Yasuo.SpellData.Q.Range then
            self:CastQ(target)
            return
        end
    end

    -- E harass
    if self.Menu:IsEnabled("harass", "useE") then
        if self.Menu:IsEnabled("harass", "eOnlyToGapclose") then
            -- Only E if we can also Q
            if Champions.Q:IsReady() and self.Yasuo:CanDashTo(target) then
                Champions.E:Cast(target)
                self.Yasuo.State.EQPending = true
            end
        elseif self.Yasuo:CanDashTo(target) then
            Champions.E:Cast(target)
        end
    end
end

--[[
    =====================================
    LANE CLEAR
    =====================================
]]

function Logic:LaneClear()
    local minions = ObjectManager:GetEnemyMinions(self.Yasuo.SpellData.Q.Range + 200)
    if #minions == 0 then return end

    -- Don't use tornado if keeping for heroes
    local keepTornado = self.Menu:IsEnabled("laneClear", "keepTornadoForHeroes")
    local nearbyEnemy = self.Utilities:GetNearestEnemy(1500)

    -- Q clear
    if self.Menu:IsEnabled("laneClear", "useQ") and Champions.Q:IsReady() then
        -- Skip tornado if keeping for heroes and enemy nearby
        if not (self.Yasuo.State.HasTornado and keepTornado and nearbyEnemy) then
            local minHit = self.Menu:GetValue("laneClear", "qMinMinions")
            local bestTarget, hitCount = self:GetBestQLaneClearTarget(minions)

            if bestTarget and hitCount >= minHit then
                Champions.Q:Cast(bestTarget.position)
                return
            end
        end
    end

    -- E clear
    if self.Menu:IsEnabled("laneClear", "useE") and Champions.E:IsReady() then
        if self.Menu:IsEnabled("laneClear", "smartClear") then
            -- Chain Es through wave
            local nextE = self:GetNextEClearTarget(minions)
            if nextE then
                Champions.E:Cast(nextE)

                -- EQ if enabled
                if self.Menu:IsEnabled("laneClear", "useEQ") and Champions.Q:IsReady() then
                    self.Yasuo.State.EQPending = true
                end
            end
        else
            -- Simple E clear
            for _, minion in ipairs(minions) do
                if self.Yasuo:CanDashTo(minion) then
                    Champions.E:Cast(minion)
                    break
                end
            end
        end
    end
end

function Logic:GetBestQLaneClearTarget(minions)
    local bestTarget = nil
    local bestCount = 0

    for _, minion in ipairs(minions) do
        local count = self:CountMinionsInQLine(minion.position, minions)
        if count > bestCount then
            bestCount = count
            bestTarget = minion
        end
    end

    return bestTarget, bestCount
end

function Logic:GetNextEClearTarget(minions)
    -- Find best minion to E to for wave clear
    for _, minion in ipairs(minions) do
        if self.Yasuo:CanDashTo(minion) then
            -- Prefer low health minions (last hit)
            local eDamage = Champions.E:GetDamage(minion)
            if minion.health <= eDamage * 1.1 then
                return minion
            end
        end
    end

    -- Otherwise just get any dashable minion
    for _, minion in ipairs(minions) do
        if self.Yasuo:CanDashTo(minion) then
            return minion
        end
    end

    return nil
end

--[[
    =====================================
    JUNGLE CLEAR
    =====================================
]]

function Logic:JungleClear()
    local monsters = ObjectManager:GetJungleMonsters(self.Yasuo.SpellData.Q.Range + 200)
    if #monsters == 0 then return end

    local target = monsters[1]

    -- Q clear
    if self.Menu:IsEnabled("jungleClear", "useQ") and Champions.Q:IsReady() then
        Champions.Q:Cast(target.position)
    end

    -- E clear
    if self.Menu:IsEnabled("jungleClear", "useE") and Champions.E:IsReady() then
        if self.Menu:IsEnabled("jungleClear", "eAround") then
            -- E around camp to dodge damage
            for _, monster in ipairs(monsters) do
                if self.Yasuo:CanDashTo(monster) then
                    Champions.E:Cast(monster)
                    break
                end
            end
        end
    end
end

--[[
    =====================================
    LAST HIT
    =====================================
]]

function Logic:LastHit()
    local minions = ObjectManager:GetEnemyMinions(self.Yasuo.SpellData.Q.Range)

    for _, minion in ipairs(minions) do
        if minion and minion.isValid then
            -- Check if Q will kill
            if Champions.Q:IsReady() then
                local qDamage = Champions.Q:GetDamage(minion)
                if minion.health <= qDamage then
                    Champions.Q:Cast(minion.position)
                    return
                end
            end

            -- Check if E will kill
            if self.Menu:IsEnabled("dashing", "eToLastHit") and Champions.E:IsReady() then
                if self.Yasuo:CanDashTo(minion) then
                    local eDamage = Champions.E:GetDamage(minion)
                    if minion.health <= eDamage then
                        Champions.E:Cast(minion)
                        return
                    end
                end
            end
        end
    end
end

--[[
    =====================================
    FLEE
    =====================================
]]

function Logic:Flee()
    -- Dash away using E
    local dashTarget = self.Dashing:GetFleeTarget()
    if dashTarget and Champions.E:IsReady() then
        Champions.E:Cast(dashTarget)
    end
end

--[[
    =====================================
    UTILITIES
    =====================================
]]

function Logic:IsKillable(target)
    local damage = 0

    -- Q damage
    if Champions.Q:IsReady() then
        damage = damage + Champions.Q:GetDamage(target)
    end

    -- E damage
    if Champions.E:IsReady() then
        damage = damage + Champions.E:GetDamage(target)
    end

    -- R damage (if they're airborne or we can knock them up)
    if Champions.R:IsReady() and (self:IsAirborne(target) or self.Yasuo.State.HasTornado) then
        damage = damage + Champions.R:GetDamage(target)
    end

    -- Add 3 autos worth
    damage = damage + (Player.totalAttackDamage * 3)

    return target.health <= damage
end

-- Spell cast callback
function Logic:OnProcessSpell(unit, spell)
    -- Track our Q hits for stacking
    if unit.isMe and spell.slot == SpellSlot.Q then
        -- Q will increase stacks, tracked in buff system
    end
end

return Logic
