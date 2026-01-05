--[[
    Caitlyn Combat Logic
    Sophisticated spell casting and decision making

    Features:
    - Advanced combo patterns with E-Q optimization
    - Intelligent trap placement algorithms
    - R execute calculation with damage prediction
    - Anti-gapcloser reactions
    - Channel interruption
    - Smart target selection with headshot priority
]]

local Logic = {}

-- Module references
Logic.Caitlyn = nil
Logic.Menu = nil
Logic.Utilities = nil

-- Internal state
Logic.GapcloserData = {}
Logic.InterruptData = {}
Logic.PendingTraps = {}
Logic.EQComboState = {
    Active = false,
    Target = nil,
    EDirection = nil,
    StartTime = 0
}

-- Gapcloser spell database
Logic.GapcloserSpells = {
    -- Champion = { slot = SpellSlot, dangerous = bool, range = number }
    Aatrox = { { slot = SpellSlot.Q, dangerous = true }, { slot = SpellSlot.E, dangerous = false } },
    Ahri = { { slot = SpellSlot.R, dangerous = false } },
    Akali = { { slot = SpellSlot.E, dangerous = true }, { slot = SpellSlot.R, dangerous = true } },
    Alistar = { { slot = SpellSlot.W, dangerous = true } },
    Camille = { { slot = SpellSlot.E, dangerous = true } },
    Diana = { { slot = SpellSlot.E, dangerous = true }, { slot = SpellSlot.R, dangerous = true } },
    Fiora = { { slot = SpellSlot.Q, dangerous = false } },
    Fizz = { { slot = SpellSlot.Q, dangerous = true }, { slot = SpellSlot.E, dangerous = true } },
    Hecarim = { { slot = SpellSlot.E, dangerous = true }, { slot = SpellSlot.R, dangerous = true } },
    Irelia = { { slot = SpellSlot.Q, dangerous = true } },
    JarvanIV = { { slot = SpellSlot.Q, dangerous = true, combo = SpellSlot.E } },
    Jax = { { slot = SpellSlot.Q, dangerous = true } },
    Khazix = { { slot = SpellSlot.E, dangerous = true } },
    LeeSin = { { slot = SpellSlot.Q, dangerous = true, secondCast = true } },
    Leona = { { slot = SpellSlot.E, dangerous = true } },
    Malphite = { { slot = SpellSlot.R, dangerous = true } },
    Nocturne = { { slot = SpellSlot.R, dangerous = true } },
    Pantheon = { { slot = SpellSlot.W, dangerous = true } },
    Renekton = { { slot = SpellSlot.E, dangerous = true } },
    Rengar = { { slot = SpellSlot.R, dangerous = true } },
    Riven = { { slot = SpellSlot.Q, dangerous = false }, { slot = SpellSlot.E, dangerous = false } },
    Sett = { { slot = SpellSlot.R, dangerous = true } },
    Talon = { { slot = SpellSlot.Q, dangerous = true } },
    Tristana = { { slot = SpellSlot.W, dangerous = true } },
    Vi = { { slot = SpellSlot.Q, dangerous = true }, { slot = SpellSlot.R, dangerous = true } },
    Warwick = { { slot = SpellSlot.R, dangerous = true } },
    XinZhao = { { slot = SpellSlot.E, dangerous = true } },
    Yasuo = { { slot = SpellSlot.E, dangerous = false } },
    Yone = { { slot = SpellSlot.E, dangerous = false }, { slot = SpellSlot.R, dangerous = true } },
    Zac = { { slot = SpellSlot.E, dangerous = true } },
    Zed = { { slot = SpellSlot.W, dangerous = false }, { slot = SpellSlot.R, dangerous = true } }
}

-- Interruptable spell database
Logic.InterruptSpells = {
    Caitlyn = { { slot = SpellSlot.R, name = "CaitlynAceintheHole", important = true } },
    Fiddlesticks = {
        { slot = SpellSlot.W, name = "FiddlesticksDrain", important = false },
        { slot = SpellSlot.R, name = "FiddlesticksR", important = true }
    },
    Galio = { { slot = SpellSlot.R, name = "GalioR", important = true } },
    Janna = { { slot = SpellSlot.R, name = "ReapTheWhirlwind", important = true } },
    Jhin = { { slot = SpellSlot.R, name = "JhinR", important = true } },
    Karthus = { { slot = SpellSlot.R, name = "KarthusRequiem", important = true } },
    Katarina = { { slot = SpellSlot.R, name = "KatarinaR", important = true } },
    Lucian = { { slot = SpellSlot.R, name = "LucianR", important = true } },
    Malzahar = { { slot = SpellSlot.R, name = "MalzaharR", important = true } },
    MasterYi = { { slot = SpellSlot.W, name = "Meditate", important = false } },
    MissFortune = { { slot = SpellSlot.R, name = "MissFortuneBulletTime", important = true } },
    Nunu = { { slot = SpellSlot.R, name = "NunuR", important = true } },
    Pantheon = { { slot = SpellSlot.R, name = "PantheonR", important = true } },
    Shen = { { slot = SpellSlot.R, name = "ShenR", important = true } },
    TwistedFate = { { slot = SpellSlot.R, name = "Destiny", important = true } },
    Velkoz = { { slot = SpellSlot.R, name = "VelkozR", important = true } },
    Warwick = { { slot = SpellSlot.R, name = "WarwickR", important = true } },
    Xerath = { { slot = SpellSlot.R, name = "XerathLocusOfPower2", important = true } }
}

-- Initialize logic module
function Logic:Initialize(caitlyn)
    self.Caitlyn = caitlyn
    self.Menu = require("menu")
    self.Utilities = require("utilities")
end

--[[
    =====================================
    COMBO LOGIC
    =====================================
]]

function Logic:Combo()
    local target = TargetSelector:GetTarget(self.Caitlyn.SpellData.Q.Range, DamageType.Physical)
    if not target then return end

    -- Check for E-Q combo opportunity
    if self:ShouldEQCombo(target) then
        self:ExecuteEQCombo(target)
        return
    end

    -- Standard combo: W on CC -> Q -> E -> Autos with Headshot
    self:ComboW(target)
    self:ComboQ(target)
    self:ComboE(target)
    self:ComboR(target)
end

-- Q Combo Logic
function Logic:ComboQ(target)
    if not self.Menu:IsEnabled("combo", "useQ") then return end
    if not Champions.Q:IsReady() then return end
    if not self.Utilities:IsValidTarget(target, Champions.Q:GetRange()) then return end

    -- Check if we should only Q on CC'd targets
    if self.Menu:IsEnabled("combo", "qOnlyCC") then
        if not self.Utilities:IsCC(target) then return end
    end

    local minHitChance = self.Menu:GetHitChance("combo", "qMinHitChance")
    local prediction = Champions.Q:GetPrediction(target)

    if prediction and prediction.hitChance >= minHitChance then
        -- Check if target is trapped for guaranteed hit
        if self:IsTrapped(target) then
            Champions.Q:Cast(prediction.castPosition)
            return
        end

        -- Standard prediction cast
        Champions.Q:Cast(prediction.castPosition)
    end
end

-- W Combo Logic (Trap on CC)
function Logic:ComboW(target)
    if not self.Menu:IsEnabled("combo", "useW") then return end
    if not Champions.W:IsReady() then return end
    if not self.Utilities:IsValidTarget(target, Champions.W:GetRange()) then return end

    -- W on CC'd targets
    if self.Menu:IsEnabled("combo", "wOnCC") then
        if self.Utilities:IsCC(target) then
            local ccDuration = self.Utilities:GetRemainingCC(target)
            local armTime = self.Caitlyn.SpellData.W.ArmTime

            -- Only place if CC duration > trap arm time
            if ccDuration > armTime + 0.15 then
                if self:CanPlaceTrap(target.position) then
                    Champions.W:Cast(target.position)
                    return
                end
            end
        end
    end

    -- W on immobile targets (rooted, stunned, etc.)
    if self.Menu:IsEnabled("combo", "wOnImmobile") then
        if self.Utilities:IsImmobile(target) then
            if self:CanPlaceTrap(target.position) then
                Champions.W:Cast(target.position)
                return
            end
        end
    end
end

-- E Combo Logic
function Logic:ComboE(target)
    if not self.Menu:IsEnabled("combo", "useE") then return end
    if not Champions.E:IsReady() then return end

    local maxRange = self.Menu:GetValue("combo", "eMaxRange")
    if not self.Utilities:IsValidTarget(target, maxRange) then return end

    -- Don't use E if we're about to E-Q combo
    if self.EQComboState.Active then return end

    -- Check E-Q combo conditions
    if self.Menu:IsEnabled("combo", "eqCombo") then
        local minDist = self.Menu:GetValue("combo", "eqMinDistance")
        local distance = Player.position:Distance(target.position)

        if distance >= minDist and Champions.Q:IsReady() then
            self:ExecuteEQCombo(target)
            return
        end
    end

    -- Standard E usage for damage/slow
    local prediction = Champions.E:GetPrediction(target)
    if prediction and prediction.hitChance >= HitChance.High then
        Champions.E:Cast(prediction.castPosition)
    end
end

-- R Combo Logic (Manual or Execute)
function Logic:ComboR(target)
    if not self.Menu:IsEnabled("combo", "useR") then return end
    if not Champions.R:IsReady() then return end

    if self.Menu:IsEnabled("combo", "rExecute") then
        if self:CanExecuteWithR(target) then
            self:CastR(target)
        end
    end
end

--[[
    =====================================
    E-Q COMBO SYSTEM
    =====================================
]]

function Logic:ShouldEQCombo(target)
    if not self.Menu:IsEnabled("combo", "eqCombo") then return false end
    if not Champions.E:IsReady() or not Champions.Q:IsReady() then return false end

    local minDist = self.Menu:GetValue("combo", "eqMinDistance")
    local distance = Player.position:Distance(target.position)

    -- E-Q combo works best at medium range
    return distance >= minDist and distance <= self.Caitlyn.SpellData.E.Range
end

function Logic:ExecuteEQCombo(target)
    if not Champions.E:IsReady() then return end

    local prediction = Champions.E:GetPrediction(target)
    if not prediction or prediction.hitChance < HitChance.High then return end

    -- Calculate E direction (towards target for damage, away if we need distance)
    local eDirection = (target.position - Player.position):Normalized()
    local eTargetPos = Player.position + eDirection * self.Caitlyn.SpellData.E.Range

    -- Cast E towards target
    Champions.E:Cast(eTargetPos)

    -- Set up E-Q state for Q followup
    self.EQComboState = {
        Active = true,
        Target = target,
        EDirection = eDirection,
        StartTime = Game.time
    }
end

-- Called during OnUpdate to handle Q cast during E animation
function Logic:ProcessEQCombo()
    if not self.EQComboState.Active then return end

    local timeSinceE = Game.time - self.EQComboState.StartTime
    local target = self.EQComboState.Target

    -- Q can be cast during E dash for animation cancel
    -- Optimal timing is ~0.15s after E cast
    if timeSinceE >= 0.1 and timeSinceE <= 0.5 then
        if Champions.Q:IsReady() and self.Utilities:IsValidTarget(target) then
            local prediction = Champions.Q:GetPrediction(target)
            if prediction and prediction.hitChance >= HitChance.Medium then
                Champions.Q:Cast(prediction.castPosition)
            end
        end
    end

    -- Reset state after E dash completes
    if timeSinceE > 0.6 then
        self.EQComboState.Active = false
    end
end

--[[
    =====================================
    HARASS LOGIC
    =====================================
]]

function Logic:Harass()
    -- Check mana threshold
    local currentManaPercent = (Player.mana / Player.maxMana) * 100

    -- Q Harass
    if self.Menu:IsEnabled("harass", "useQ") then
        local qMinMana = self.Menu:GetValue("harass", "qMinMana")
        if currentManaPercent >= qMinMana and Champions.Q:IsReady() then
            local target = TargetSelector:GetTarget(Champions.Q:GetRange(), DamageType.Physical)
            if target and self.Menu:IsChampionEnabled("harass", "harass_", target.charName) then
                local minHitChance = self.Menu:GetHitChance("harass", "qMinHitChance")
                local prediction = Champions.Q:GetPrediction(target)

                if prediction and prediction.hitChance >= minHitChance then
                    Champions.Q:Cast(prediction.castPosition)
                end
            end
        end
    end

    -- E Harass (if enabled)
    if self.Menu:IsEnabled("harass", "useE") then
        local eMinMana = self.Menu:GetValue("harass", "eMinMana")
        if currentManaPercent >= eMinMana and Champions.E:IsReady() then
            local target = TargetSelector:GetTarget(Champions.E:GetRange(), DamageType.Physical)
            if target and self.Menu:IsChampionEnabled("harass", "harass_", target.charName) then
                local prediction = Champions.E:GetPrediction(target)
                if prediction and prediction.hitChance >= HitChance.High then
                    Champions.E:Cast(prediction.castPosition)
                end
            end
        end
    end
end

--[[
    =====================================
    LANE CLEAR LOGIC
    =====================================
]]

function Logic:LaneClear()
    local currentManaPercent = (Player.mana / Player.maxMana) * 100

    -- Q Lane Clear
    if self.Menu:IsEnabled("laneClear", "useQ") then
        local qMinMana = self.Menu:GetValue("laneClear", "qMinMana")
        local qMinMinions = self.Menu:GetValue("laneClear", "qMinMinions")

        if currentManaPercent >= qMinMana and Champions.Q:IsReady() then
            local minions = ObjectManager:GetEnemyMinions(Champions.Q:GetRange())
            local bestPos, hitCount = self:GetBestQFarmPosition(minions)

            if bestPos and hitCount >= qMinMinions then
                Champions.Q:Cast(bestPos)
            end
        end
    end

    -- Prioritize cannon with headshot
    if self.Menu:IsEnabled("laneClear", "prioritizeCannonWithHeadshot") then
        if self.Caitlyn.State.HeadshotReady then
            local cannon = self:GetCannonMinion()
            if cannon and self.Utilities:IsValidTarget(cannon, Player.attackRange) then
                Orbwalker:SetForcedTarget(cannon)
            end
        end
    end
end

-- Find best Q position for wave clear
function Logic:GetBestQFarmPosition(minions)
    if not minions or #minions == 0 then return nil, 0 end

    local bestPos = nil
    local maxHits = 0
    local qWidth = self.Caitlyn.SpellData.Q.Width
    local qRange = self.Caitlyn.SpellData.Q.Range

    for _, minion in ipairs(minions) do
        if minion and minion.isValid and minion.isVisible then
            local direction = (minion.position - Player.position):Normalized()
            local endPos = Player.position + direction * qRange
            local hits = 0

            for _, m in ipairs(minions) do
                if m and m.isValid then
                    local dist = self.Utilities:GetDistanceToLine(m.position, Player.position, endPos)
                    if dist <= qWidth then
                        hits = hits + 1
                    end
                end
            end

            if hits > maxHits then
                maxHits = hits
                bestPos = minion.position
            end
        end
    end

    return bestPos, maxHits
end

function Logic:GetCannonMinion()
    local minions = ObjectManager:GetEnemyMinions(Player.attackRange + 100)
    for _, minion in ipairs(minions) do
        if minion and minion.isValid and minion.charName:find("Siege") then
            return minion
        end
    end
    return nil
end

--[[
    =====================================
    JUNGLE CLEAR LOGIC
    =====================================
]]

function Logic:JungleClear()
    local currentManaPercent = (Player.mana / Player.maxMana) * 100
    local minMana = self.Menu:GetValue("jungleClear", "minMana")

    if currentManaPercent < minMana then return end

    local monsters = ObjectManager:GetJungleMonsters(Champions.Q:GetRange())
    if not monsters or #monsters == 0 then return end

    local bigMonster = self:GetBigMonster(monsters)
    local target = bigMonster or monsters[1]

    if not target then return end

    -- Q on jungle camps
    if self.Menu:IsEnabled("jungleClear", "useQ") and Champions.Q:IsReady() then
        Champions.Q:Cast(target.position)
    end

    -- W on big monsters
    if self.Menu:IsEnabled("jungleClear", "useW") and Champions.W:IsReady() then
        if self.Menu:IsEnabled("jungleClear", "wOnBigMonsters") then
            if bigMonster then
                if self:CanPlaceTrap(bigMonster.position) then
                    Champions.W:Cast(bigMonster.position)
                end
            end
        else
            if self:CanPlaceTrap(target.position) then
                Champions.W:Cast(target.position)
            end
        end
    end
end

function Logic:GetBigMonster(monsters)
    local bigMonsterNames = {
        "SRU_Baron", "SRU_Dragon", "SRU_RiftHerald",
        "SRU_Blue", "SRU_Red", "SRU_Gromp",
        "SRU_Murkwolf", "SRU_Razorbeak", "SRU_Krug"
    }

    for _, monster in ipairs(monsters) do
        if monster and monster.isValid then
            for _, name in ipairs(bigMonsterNames) do
                if monster.charName:find(name) then
                    return monster
                end
            end
        end
    end
    return nil
end

--[[
    =====================================
    LAST HIT LOGIC
    =====================================
]]

function Logic:LastHit()
    if not self.Menu:IsEnabled("lastHit", "useQ") then return end

    local currentManaPercent = (Player.mana / Player.maxMana) * 100
    local qMinMana = self.Menu:GetValue("lastHit", "qMinMana")

    if currentManaPercent < qMinMana then return end
    if not Champions.Q:IsReady() then return end

    local minions = ObjectManager:GetEnemyMinions(Champions.Q:GetRange())

    for _, minion in ipairs(minions) do
        if minion and minion.isValid then
            -- Check if minion is unreachable with auto attacks
            local isUnreachable = Player.position:Distance(minion.position) > Player.attackRange + 50

            if self.Menu:IsEnabled("lastHit", "qUnreachableOnly") and not isUnreachable then
                goto continue
            end

            -- Check if Q would kill the minion
            local qDamage = Champions.Q:GetDamage(minion)
            local healthPrediction = HealthPrediction:GetPrediction(minion, Champions.Q:GetCastTime())

            if healthPrediction > 0 and healthPrediction <= qDamage then
                Champions.Q:Cast(minion.position)
                return
            end

            ::continue::
        end
    end
end

--[[
    =====================================
    FLEE LOGIC
    =====================================
]]

function Logic:Flee()
    if not Champions.E:IsReady() then return end

    -- Get flee direction (towards our fountain)
    local fountain = self.Utilities:GetAllyFountain()
    if not fountain then
        -- Fallback: flee towards cursor
        fountain = Game.cursorPosition
    end

    local direction = (fountain - Player.position):Normalized()

    -- E in opposite direction to dash towards safety
    local eTarget = Player.position - direction * self.Caitlyn.SpellData.E.Range
    Champions.E:Cast(eTarget)
end

--[[
    =====================================
    AUTO TRAP LOGIC
    =====================================
]]

function Logic:AutoTrap()
    if not self.Menu:IsEnabled("trap", "autoTrap") then return end
    if not Champions.W:IsReady() then return end

    local enemies = ObjectManager:GetEnemyHeroes()

    for _, enemy in ipairs(enemies) do
        if not self.Utilities:IsValidTarget(enemy, Champions.W:GetRange()) then
            goto continue
        end

        if not self.Menu:IsChampionEnabled("trap", "trap_", enemy.charName) then
            goto continue
        end

        -- Trap on various CC conditions
        if self:ShouldTrapOnCC(enemy) then
            if self:CanPlaceTrap(enemy.position) then
                Champions.W:Cast(enemy.position)
                return
            end
        end

        -- Trap on teleport
        if self.Menu:IsEnabled("trap", "trapOnTeleport") then
            if self:IsChannelingTeleport(enemy) then
                local teleportPos = self:GetTeleportPosition(enemy)
                if teleportPos and self:CanPlaceTrap(teleportPos) then
                    Champions.W:Cast(teleportPos)
                    return
                end
            end
        end

        -- Trap on recall
        if self.Menu:IsEnabled("trap", "trapOnRecall") then
            if self:IsRecalling(enemy) then
                if self:CanPlaceTrap(enemy.position) then
                    Champions.W:Cast(enemy.position)
                    return
                end
            end
        end

        ::continue::
    end
end

function Logic:ShouldTrapOnCC(enemy)
    if not self.Menu:IsEnabled("trap", "trapOnCC") then return false end

    local buffs = enemy:GetBuffs()
    for _, buff in ipairs(buffs) do
        if buff and buff.isValid then
            local buffType = buff.type

            -- Check each CC type based on menu settings
            if buffType == BuffType.Stun and self.Menu:IsEnabled("trap", "trapOnStun") then
                return self:HasEnoughCCDuration(buff)
            elseif buffType == BuffType.Snare and self.Menu:IsEnabled("trap", "trapOnSnare") then
                return self:HasEnoughCCDuration(buff)
            elseif buffType == BuffType.Knockup and self.Menu:IsEnabled("trap", "trapOnKnockup") then
                return self:HasEnoughCCDuration(buff)
            elseif buffType == BuffType.Suppression and self.Menu:IsEnabled("trap", "trapOnSuppression") then
                return self:HasEnoughCCDuration(buff)
            elseif buffType == BuffType.Charm and self.Menu:IsEnabled("trap", "trapOnCharm") then
                return self:HasEnoughCCDuration(buff)
            elseif buffType == BuffType.Fear and self.Menu:IsEnabled("trap", "trapOnFear") then
                return self:HasEnoughCCDuration(buff)
            elseif buffType == BuffType.Taunt and self.Menu:IsEnabled("trap", "trapOnTaunt") then
                return self:HasEnoughCCDuration(buff)
            elseif buffType == BuffType.Sleep and self.Menu:IsEnabled("trap", "trapOnSleep") then
                return self:HasEnoughCCDuration(buff)
            end
        end
    end

    return false
end

function Logic:HasEnoughCCDuration(buff)
    local remainingDuration = buff.endTime - Game.time
    local armTime = self.Caitlyn.SpellData.W.ArmTime
    return remainingDuration > armTime + 0.2
end

function Logic:OnEnemyCC(unit, buff)
    -- Called from main module when enemy gains CC buff
    if not self.Menu:IsEnabled("trap", "trapOnCC") then return end
    if not Champions.W:IsReady() then return end

    if self.Utilities:IsValidTarget(unit, Champions.W:GetRange()) then
        if self.Menu:IsChampionEnabled("trap", "trap_", unit.charName) then
            if self:HasEnoughCCDuration(buff) and self:CanPlaceTrap(unit.position) then
                Champions.W:Cast(unit.position)
            end
        end
    end
end

function Logic:CanPlaceTrap(position)
    -- Anti-waste check
    if self.Menu:IsEnabled("trap", "antiTrapWaste") then
        local minDistance = self.Menu:GetValue("trap", "minTrapDistance")
        local maxInArea = self.Menu:GetValue("trap", "maxTrapsInArea")
        local areaRadius = self.Menu:GetValue("trap", "trapAreaRadius")

        local trapsNearby = 0

        for _, trap in ipairs(self.Caitlyn.State.ActiveTraps) do
            if trap.object and trap.object.isValid then
                local dist = trap.position:Distance(position)

                -- Too close to existing trap
                if dist < minDistance then
                    return false
                end

                -- Count traps in area
                if dist < areaRadius then
                    trapsNearby = trapsNearby + 1
                end
            end
        end

        -- Too many traps in area
        if trapsNearby >= maxInArea then
            return false
        end
    end

    -- Check if position is walkable
    if not NavMesh:IsWalkable(position) then
        return false
    end

    return true
end

function Logic:IsTrapped(target)
    local trapDebuffHash = self.Caitlyn.BuffHashes.TrapDebuff
    return target:HasBuff(trapDebuffHash)
end

function Logic:IsChannelingTeleport(enemy)
    local teleportBuff = enemy:FindBuff(Game.fnvhash("teleport_target"))
    return teleportBuff ~= nil and teleportBuff.isValid
end

function Logic:GetTeleportPosition(enemy)
    -- Find the teleport particle/object
    local objects = ObjectManager:GetObjects()
    for _, obj in ipairs(objects) do
        if obj and obj.isValid and obj.isEnemy then
            if obj.name:find("TeleportTarget") or obj.name:find("global_ss_teleport") then
                return obj.position
            end
        end
    end
    return nil
end

function Logic:IsRecalling(enemy)
    local recallBuff = enemy:FindBuff(Game.fnvhash("recall"))
    return recallBuff ~= nil and recallBuff.isValid
end

--[[
    =====================================
    AUTO R LOGIC
    =====================================
]]

function Logic:AutoR()
    if not self.Menu:IsEnabled("ultimate", "autoR") then return end
    if not self.Menu:IsEnabled("ultimate", "rKillsteal") then return end
    if not Champions.R:IsReady() then return end

    local rRange = Champions.R:GetRange()
    local minRange = self.Menu:GetValue("ultimate", "rMinRange")
    local maxRange = self.Menu:GetValue("ultimate", "rMaxRange")

    if maxRange == 0 then maxRange = rRange end

    local enemies = ObjectManager:GetEnemyHeroes()

    for _, enemy in ipairs(enemies) do
        if not self.Utilities:IsValidTarget(enemy) then goto continue end
        if not self.Menu:IsChampionEnabled("ultimate", "r_", enemy.charName) then goto continue end

        local distance = Player.position:Distance(enemy.position)

        -- Range checks
        if distance < minRange or distance > maxRange then goto continue end

        -- Can we execute?
        if self:CanExecuteWithR(enemy) then
            -- Safety checks
            if self:IsRSafe(enemy) then
                self:CastR(enemy)
                return
            end
        end

        ::continue::
    end
end

function Logic:CanExecuteWithR(target)
    local rDamage = self:CalculateRDamage(target)
    local buffer = self.Menu:GetValue("ultimate", "rDamageBuffer")

    return target.health <= (rDamage - buffer)
end

function Logic:CalculateRDamage(target)
    local rLevel = Player:GetSpell(SpellSlot.R).level
    if rLevel == 0 then return 0 end

    local baseDamage = self.Caitlyn.SpellData.R.BaseDamage[rLevel]
    local bonusAD = Player.bonusAttackDamage
    local adRatio = self.Caitlyn.SpellData.R.BonusADRatio

    -- Base damage + AD scaling
    local rawDamage = baseDamage + (bonusAD * adRatio)

    -- Missing health bonus (25%)
    local missingHealth = target.maxHealth - target.health
    local missingHealthBonus = missingHealth * self.Caitlyn.SpellData.R.MissingHealthRatio
    rawDamage = rawDamage + missingHealthBonus

    -- Apply damage calculation
    return DamageLib:CalculatePhysicalDamage(Player, target, rawDamage)
end

function Logic:IsRSafe(target)
    -- Check for ally collision if enabled
    if self.Menu:IsEnabled("ultimate", "rCheckCollision") then
        if self:HasAllyInPath(target) then
            return false
        end
    end

    -- Check for blockable abilities
    if self.Menu:IsEnabled("ultimate", "rBlockableCheck") then
        if self:CanBeBlocked(target) then
            return false
        end
    end

    -- Check nearby enemies
    if self.Menu:IsEnabled("ultimate", "rEnemyCountCheck") then
        local maxEnemies = self.Menu:GetValue("ultimate", "rMaxEnemiesNear")
        local checkRange = self.Menu:GetValue("ultimate", "rNearbyEnemyRange")

        local nearbyEnemies = self:CountEnemiesNear(target.position, checkRange)
        if nearbyEnemies > maxEnemies then
            return false
        end
    end

    return true
end

function Logic:HasAllyInPath(target)
    local allies = ObjectManager:GetAllyHeroes()
    local startPos = Player.position
    local endPos = target.position

    for _, ally in ipairs(allies) do
        if ally and ally.isValid and not ally.isMe then
            local dist = self.Utilities:GetDistanceToLine(ally.position, startPos, endPos)
            if dist < 100 then -- Ally hitbox approximately
                return true
            end
        end
    end

    return false
end

function Logic:CanBeBlocked(target)
    -- Check for champions with blocking abilities
    local blockingChamps = {
        { name = "Braum", ability = "BraumE", check = true },
        { name = "Yasuo", ability = "YasuoWMovingWall", check = true },
        { name = "Yone", ability = "YoneW", check = false }, -- Yone W doesn't block
        { name = "Samira", ability = "SamiraW", check = true },
        { name = "Pantheon", ability = "PantheonE", check = true },
        { name = "Fiora", ability = "FioraW", check = true }
    }

    local enemies = ObjectManager:GetEnemyHeroes()

    for _, champ in ipairs(blockingChamps) do
        if not self.Menu:IsEnabled("ultimate", "rBlock_" .. champ.name) then
            goto continue
        end

        for _, enemy in ipairs(enemies) do
            if enemy.charName == champ.name then
                -- Check if they have blocking ability ready or active
                local abilitySlot = self:GetAbilitySlot(champ.ability)
                if abilitySlot then
                    local spell = enemy:GetSpell(abilitySlot)
                    if spell and spell.level > 0 then
                        -- Check if ability is currently active
                        if enemy:HasBuff(Game.fnvhash(champ.ability)) then
                            return true
                        end
                        -- Check if ability is ready and enemy is between us and target
                        if spell.state == SpellState.Ready then
                            local dist = self.Utilities:GetDistanceToLine(
                                enemy.position, Player.position, target.position
                            )
                            if dist < 200 then
                                return true
                            end
                        end
                    end
                end
            end
        end

        ::continue::
    end

    return false
end

function Logic:GetAbilitySlot(abilityName)
    local abilitySlots = {
        BraumE = SpellSlot.E,
        YasuoWMovingWall = SpellSlot.W,
        SamiraW = SpellSlot.W,
        PantheonE = SpellSlot.E,
        FioraW = SpellSlot.W
    }
    return abilitySlots[abilityName]
end

function Logic:CountEnemiesNear(position, range)
    local count = 0
    local enemies = ObjectManager:GetEnemyHeroes()

    for _, enemy in ipairs(enemies) do
        if enemy and enemy.isValid and enemy.isVisible and not enemy.isDead then
            if position:Distance(enemy.position) <= range then
                count = count + 1
            end
        end
    end

    return count
end

function Logic:CastR(target)
    Champions.R:Cast(target)
end

--[[
    =====================================
    ANTI-GAPCLOSER LOGIC
    =====================================
]]

function Logic:AntiGapcloser()
    -- Handled via OnProcessSpell callback
end

function Logic:OnProcessSpell(unit, spell)
    if not unit or not unit.isEnemy or not unit.isHero then return end

    -- Check for gapcloser
    self:ProcessGapcloser(unit, spell)

    -- Check for interruptable spell
    self:ProcessInterrupt(unit, spell)
end

function Logic:ProcessGapcloser(unit, spell)
    if not self.Menu:IsEnabled("antiGapcloser", "enabled") then return end

    local gapcloserData = self.GapcloserSpells[unit.charName]
    if not gapcloserData then return end

    for _, gapcloser in ipairs(gapcloserData) do
        if spell.slot == gapcloser.slot then
            -- Check if only dangerous
            if self.Menu:IsEnabled("antiGapcloser", "onlyDangerous") and not gapcloser.dangerous then
                return
            end

            -- Check if champion is enabled
            if not self.Menu:IsEnabled("antiGapcloser", "antiGap_" .. unit.charName) then
                return
            end

            -- Check if gapcloser is targeting us
            local endPos = spell.endPosition or spell.target and spell.target.position
            if not endPos then return end

            local distToUs = endPos:Distance(Player.position)
            if distToUs > 400 then return end -- Not coming for us

            -- React with E
            if self.Menu:IsEnabled("antiGapcloser", "useE") and Champions.E:IsReady() then
                local fleeDir = (Player.position - unit.position):Normalized()
                local eTarget = Player.position - fleeDir * self.Caitlyn.SpellData.E.Range
                Champions.E:Cast(eTarget)
            end

            -- Place trap at landing position
            if self.Menu:IsEnabled("antiGapcloser", "useW") and Champions.W:IsReady() then
                if self:CanPlaceTrap(endPos) then
                    Champions.W:Cast(endPos)
                end
            end
        end
    end
end

--[[
    =====================================
    INTERRUPT LOGIC
    =====================================
]]

function Logic:InterruptDangerousSpells()
    -- Handled via OnProcessSpell callback
end

function Logic:ProcessInterrupt(unit, spell)
    if not self.Menu:IsEnabled("interrupt", "enabled") then return end

    local interruptData = self.InterruptSpells[unit.charName]
    if not interruptData then return end

    for _, interruptable in ipairs(interruptData) do
        if spell.slot == interruptable.slot then
            -- Check importance filter
            if self.Menu:IsEnabled("interrupt", "onlyImportant") and not interruptable.important then
                return
            end

            -- Check if spell is enabled in menu
            local menuKey = "int_" .. unit.charName .. "_" .. self:SlotToString(interruptable.slot)
            if not self.Menu:IsEnabled("interrupt", menuKey) then
                return
            end

            -- Check if in W range
            if self.Menu:IsEnabled("interrupt", "useW") and Champions.W:IsReady() then
                if self.Utilities:IsValidTarget(unit, Champions.W:GetRange()) then
                    if self:CanPlaceTrap(unit.position) then
                        Champions.W:Cast(unit.position)
                    end
                end
            end
        end
    end
end

function Logic:SlotToString(slot)
    local slots = {
        [SpellSlot.Q] = "Q",
        [SpellSlot.W] = "W",
        [SpellSlot.E] = "E",
        [SpellSlot.R] = "R"
    }
    return slots[slot] or "Unknown"
end

return Logic
