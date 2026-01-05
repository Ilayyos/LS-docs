--[[
    Caitlyn Utilities Module
    Helper functions and calculations

    Features:
    - Target validation
    - CC detection and duration calculation
    - Path prediction data
    - Geometry utilities
    - Damage calculations
]]

local Utilities = {}

-- Module references
Utilities.Caitlyn = nil

-- Path data storage for enhanced prediction
Utilities.PathData = {}

-- CC Type classifications
Utilities.HardCC = {
    [BuffType.Stun] = true,
    [BuffType.Snare] = true,
    [BuffType.Knockup] = true,
    [BuffType.Knockback] = true,
    [BuffType.Suppression] = true,
    [BuffType.Charm] = true,
    [BuffType.Fear] = true,
    [BuffType.Taunt] = true,
    [BuffType.Sleep] = true,
    [BuffType.Polymorph] = true
}

Utilities.ImmobilizingCC = {
    [BuffType.Stun] = true,
    [BuffType.Snare] = true,
    [BuffType.Knockup] = true,
    [BuffType.Knockback] = true,
    [BuffType.Suppression] = true,
    [BuffType.Sleep] = true
}

Utilities.ChannelInterruptingCC = {
    [BuffType.Stun] = true,
    [BuffType.Knockup] = true,
    [BuffType.Knockback] = true,
    [BuffType.Suppression] = true,
    [BuffType.Fear] = true,
    [BuffType.Charm] = true,
    [BuffType.Taunt] = true,
    [BuffType.Polymorph] = true,
    [BuffType.Silence] = true,
    [BuffType.Sleep] = true
}

-- Initialize utilities
function Utilities:Initialize(caitlyn)
    self.Caitlyn = caitlyn
end

--[[
    =====================================
    TARGET VALIDATION
    =====================================
]]

-- Check if target is valid for abilities
function Utilities:IsValidTarget(target, range)
    if not target then return false end
    if not target.isValid then return false end
    if target.isDead then return false end
    if not target.isVisible then return false end
    if not target.isTargetable then return false end
    if target.isInvulnerable then return false end

    -- Check for specific invulnerability buffs
    if self:HasInvulnerability(target) then return false end

    -- Range check if specified
    if range then
        local distance = Player.position:Distance(target.position)
        if distance > range then return false end
    end

    return true
end

-- Check for invulnerability buffs
function Utilities:HasInvulnerability(target)
    local invulnBuffs = {
        "UndyingRage", -- Tryndamere R
        "ChronoShift", -- Zilean R
        "KayleR", -- Kayle R
        "kindredrnodeathbuff", -- Kindred R
        "TaricR", -- Taric R
        "fizze" -- Fizz E
    }

    for _, buffName in ipairs(invulnBuffs) do
        if target:HasBuff(Game.fnvhash(buffName)) then
            return true
        end
    end

    return false
end

-- Check for untargetability
function Utilities:IsUntargetable(target)
    local untargetableBuffs = {
        "ZhonyasRingShield", -- Zhonya's
        "fizze", -- Fizz E
        "VladimirSanguinePool", -- Vladimir W
        "yelowcard_notification", -- Specific game states
        "masterloading" -- Yi Q
    }

    for _, buffName in ipairs(untargetableBuffs) do
        if target:HasBuff(Game.fnvhash(buffName)) then
            return true
        end
    end

    return false
end

--[[
    =====================================
    CC DETECTION AND DURATION
    =====================================
]]

-- Check if target has any hard CC
function Utilities:IsCC(target)
    local buffs = target:GetBuffs()
    for _, buff in ipairs(buffs) do
        if buff and buff.isValid and self.HardCC[buff.type] then
            return true
        end
    end
    return false
end

-- Check if target is immobile (can't move)
function Utilities:IsImmobile(target)
    local buffs = target:GetBuffs()
    for _, buff in ipairs(buffs) do
        if buff and buff.isValid and self.ImmobilizingCC[buff.type] then
            return true
        end
    end
    return false
end

-- Get remaining CC duration on target
function Utilities:GetRemainingCC(target)
    local maxDuration = 0
    local buffs = target:GetBuffs()

    for _, buff in ipairs(buffs) do
        if buff and buff.isValid and self.HardCC[buff.type] then
            local remaining = buff.endTime - Game.time
            if remaining > maxDuration then
                maxDuration = remaining
            end
        end
    end

    return maxDuration
end

-- Get remaining immobilize duration
function Utilities:GetImmobileDuration(target)
    local maxDuration = 0
    local buffs = target:GetBuffs()

    for _, buff in ipairs(buffs) do
        if buff and buff.isValid and self.ImmobilizingCC[buff.type] then
            local remaining = buff.endTime - Game.time
            if remaining > maxDuration then
                maxDuration = remaining
            end
        end
    end

    return maxDuration
end

-- Check if buff type interrupts channels
function Utilities:IsChannelInterruptingCC(buffType)
    return self.ChannelInterruptingCC[buffType] or false
end

-- Get all active CC effects on target
function Utilities:GetActiveCC(target)
    local ccEffects = {}
    local buffs = target:GetBuffs()

    for _, buff in ipairs(buffs) do
        if buff and buff.isValid and self.HardCC[buff.type] then
            table.insert(ccEffects, {
                type = buff.type,
                name = buff.name,
                remaining = buff.endTime - Game.time,
                stacks = buff.stacks
            })
        end
    end

    return ccEffects
end

--[[
    =====================================
    PATH DATA AND PREDICTION
    =====================================
]]

-- Update path data for a unit (called from OnNewPath)
function Utilities:UpdatePathData(unit, path)
    if not unit or not path then return end

    local networkId = unit.networkId

    self.PathData[networkId] = {
        path = path,
        startTime = Game.time,
        startPosition = unit.position,
        waypoints = path.waypoints or {},
        isDashing = path.isDashing,
        dashSpeed = path.dashSpeed,
        pathLength = self:CalculatePathLength(path.waypoints)
    }
end

-- Calculate total path length
function Utilities:CalculatePathLength(waypoints)
    if not waypoints or #waypoints < 2 then return 0 end

    local length = 0
    for i = 2, #waypoints do
        length = length + waypoints[i - 1]:Distance(waypoints[i])
    end

    return length
end

-- Get predicted position based on path data
function Utilities:GetPredictedPosition(unit, delay)
    local data = self.PathData[unit.networkId]
    if not data then
        return unit.position
    end

    local elapsed = Game.time - data.startTime
    local speed = unit.moveSpeed

    if data.isDashing then
        speed = data.dashSpeed
    end

    local totalTime = elapsed + delay
    local distanceTraveled = speed * totalTime

    -- Walk through waypoints
    local currentPos = data.startPosition
    local remainingDist = distanceTraveled

    for i, waypoint in ipairs(data.waypoints) do
        local segmentDist = currentPos:Distance(waypoint)

        if remainingDist <= segmentDist then
            local direction = (waypoint - currentPos):Normalized()
            return currentPos + direction * remainingDist
        end

        remainingDist = remainingDist - segmentDist
        currentPos = waypoint
    end

    -- Return last waypoint if path ended
    if #data.waypoints > 0 then
        return data.waypoints[#data.waypoints]
    end

    return unit.position
end

-- Get dash end position
function Utilities:GetDashEndPosition(unit)
    local data = self.PathData[unit.networkId]
    if not data or not data.isDashing then
        return nil
    end

    if data.waypoints and #data.waypoints > 0 then
        return data.waypoints[#data.waypoints]
    end

    return nil
end

--[[
    =====================================
    GEOMETRY UTILITIES
    =====================================
]]

-- Get distance from point to line segment
function Utilities:GetDistanceToLine(point, lineStart, lineEnd)
    local lineVec = lineEnd - lineStart
    local pointVec = point - lineStart

    local lineLenSq = lineVec:LengthSquared()
    if lineLenSq == 0 then
        return point:Distance(lineStart)
    end

    local t = math.max(0, math.min(1, pointVec:Dot(lineVec) / lineLenSq))
    local projection = lineStart + lineVec * t

    return point:Distance(projection)
end

-- Check if point is inside circle
function Utilities:IsInCircle(point, center, radius)
    return point:Distance(center) <= radius
end

-- Check if point is inside rectangle
function Utilities:IsInRectangle(point, rectStart, rectEnd, width)
    local direction = (rectEnd - rectStart):Normalized()
    local perpendicular = direction:Perpendicular()

    local halfWidth = width / 2

    local corner1 = rectStart + perpendicular * halfWidth
    local corner2 = rectStart - perpendicular * halfWidth
    local corner3 = rectEnd - perpendicular * halfWidth
    local corner4 = rectEnd + perpendicular * halfWidth

    return self:IsPointInPolygon(point, { corner1, corner2, corner3, corner4 })
end

-- Check if point is inside polygon
function Utilities:IsPointInPolygon(point, vertices)
    local inside = false
    local j = #vertices

    for i = 1, #vertices do
        if ((vertices[i].z > point.z) ~= (vertices[j].z > point.z)) and
           (point.x < (vertices[j].x - vertices[i].x) * (point.z - vertices[i].z) /
           (vertices[j].z - vertices[i].z) + vertices[i].x) then
            inside = not inside
        end
        j = i
    end

    return inside
end

-- Get intersection point of two lines
function Utilities:GetLineIntersection(line1Start, line1End, line2Start, line2End)
    local d1 = line1End - line1Start
    local d2 = line2End - line2Start

    local cross = d1.x * d2.z - d1.z * d2.x

    if math.abs(cross) < 0.0001 then
        return nil -- Lines are parallel
    end

    local d = line2Start - line1Start
    local t1 = (d.x * d2.z - d.z * d2.x) / cross
    local t2 = (d.x * d1.z - d.z * d1.x) / cross

    if t1 >= 0 and t1 <= 1 and t2 >= 0 and t2 <= 1 then
        return line1Start + d1 * t1
    end

    return nil
end

-- Get closest point on line to a point
function Utilities:GetClosestPointOnLine(point, lineStart, lineEnd)
    local lineVec = lineEnd - lineStart
    local pointVec = point - lineStart

    local lineLenSq = lineVec:LengthSquared()
    if lineLenSq == 0 then
        return lineStart
    end

    local t = math.max(0, math.min(1, pointVec:Dot(lineVec) / lineLenSq))
    return lineStart + lineVec * t
end

-- Extend a vector
function Utilities:ExtendVector(from, to, distance)
    local direction = (to - from):Normalized()
    return from + direction * distance
end

-- Rotate vector around origin
function Utilities:RotateVector(vec, angle)
    local cos = math.cos(angle)
    local sin = math.sin(angle)

    return Vector3.new(
        vec.x * cos - vec.z * sin,
        vec.y,
        vec.x * sin + vec.z * cos
    )
end

--[[
    =====================================
    MAP UTILITIES
    =====================================
]]

-- Get ally fountain position
function Utilities:GetAllyFountain()
    local team = Player.team

    if team == Team.Blue then
        return Vector3.new(400, 0, 400)
    else
        return Vector3.new(14300, 0, 14300)
    end
end

-- Get enemy fountain position
function Utilities:GetEnemyFountain()
    local team = Player.team

    if team == Team.Blue then
        return Vector3.new(14300, 0, 14300)
    else
        return Vector3.new(400, 0, 400)
    end
end

-- Check if position is in brush
function Utilities:IsInBrush(position)
    return NavMesh:IsInBrush(position)
end

-- Check if position is walkable
function Utilities:IsWalkable(position)
    return NavMesh:IsWalkable(position)
end

-- Check if position is in wall
function Utilities:IsWall(position)
    return NavMesh:IsWall(position)
end

-- Get nearest walkable position
function Utilities:GetNearestWalkable(position, maxDistance)
    maxDistance = maxDistance or 100

    if self:IsWalkable(position) then
        return position
    end

    local step = 10
    for dist = step, maxDistance, step do
        for angle = 0, 350, 10 do
            local rad = math.rad(angle)
            local checkPos = Vector3.new(
                position.x + math.cos(rad) * dist,
                position.y,
                position.z + math.sin(rad) * dist
            )

            if self:IsWalkable(checkPos) then
                return checkPos
            end
        end
    end

    return position
end

--[[
    =====================================
    DAMAGE CALCULATIONS
    =====================================
]]

-- Calculate auto attack damage
function Utilities:GetAutoAttackDamage(target, includeHeadshot)
    local damage = DamageLib:GetAutoAttackDamage(Player, target)

    if includeHeadshot and self.Caitlyn.State.HeadshotReady then
        damage = damage + self:GetHeadshotBonusDamage(target)
    end

    return damage
end

-- Calculate headshot bonus damage
function Utilities:GetHeadshotBonusDamage(target)
    local baseAD = Player.baseAttackDamage
    local bonusAD = Player.bonusAttackDamage
    local totalAD = baseAD + bonusAD
    local critChance = Player.critChance

    -- Headshot: 60-110% total AD + (1.25 * crit chance * bonus AD)
    local levelScaling = 0.6 + (0.5 / 17) * (Player.level - 1) -- 60% at level 1, 110% at level 18
    local baseDamage = totalAD * levelScaling
    local critBonusDamage = 1.25 * critChance * bonusAD

    local rawDamage = baseDamage + critBonusDamage

    -- Check if target is trapped for bonus damage
    if self.Caitlyn and self:IsTrappedTarget(target) then
        local wLevel = Player:GetSpell(SpellSlot.W).level
        if wLevel > 0 then
            local trapADRatio = self.Caitlyn.PassiveData.TrapBonusDamage.ADRatio[wLevel]
            local trapCritRatio = self.Caitlyn.PassiveData.TrapBonusDamage.CritRatio[wLevel]
            rawDamage = rawDamage + (bonusAD * trapADRatio) + (bonusAD * critChance * trapCritRatio)
        end
    end

    return DamageLib:CalculatePhysicalDamage(Player, target, rawDamage)
end

function Utilities:IsTrappedTarget(target)
    local trapDebuffHash = self.Caitlyn.BuffHashes.TrapDebuff
    return target:HasBuff(trapDebuffHash)
end

-- Calculate combo damage
function Utilities:GetComboDamage(target, useQ, useW, useE, useR, autos)
    local damage = 0

    if useQ and Champions.Q:IsReady() then
        damage = damage + Champions.Q:GetDamage(target)
    end

    if useW then
        -- W trap damage if they step on it
        local wLevel = Player:GetSpell(SpellSlot.W).level
        if wLevel > 0 then
            local baseDamage = self.Caitlyn.SpellData.W.BaseDamage[wLevel]
            local bonusAD = Player.bonusAttackDamage
            local adRatio = self.Caitlyn.SpellData.W.BonusADRatio[wLevel]
            local rawDamage = baseDamage + (bonusAD * adRatio)
            damage = damage + DamageLib:CalculateMagicalDamage(Player, target, rawDamage)
        end
    end

    if useE and Champions.E:IsReady() then
        damage = damage + Champions.E:GetDamage(target)
    end

    if useR and Champions.R:IsReady() then
        local rLevel = Player:GetSpell(SpellSlot.R).level
        if rLevel > 0 then
            local baseDamage = self.Caitlyn.SpellData.R.BaseDamage[rLevel]
            local bonusAD = Player.bonusAttackDamage
            local adRatio = self.Caitlyn.SpellData.R.BonusADRatio
            local rawDamage = baseDamage + (bonusAD * adRatio)
            damage = damage + DamageLib:CalculatePhysicalDamage(Player, target, rawDamage)
        end
    end

    -- Add auto attack damage
    if autos and autos > 0 then
        for i = 1, autos do
            local includeHeadshot = (i == 1) and self.Caitlyn.State.HeadshotReady
            damage = damage + self:GetAutoAttackDamage(target, includeHeadshot)
        end
    end

    return damage
end

-- Check if target is killable with full combo
function Utilities:IsKillableWithCombo(target)
    local comboDamage = self:GetComboDamage(
        target,
        true, -- Q
        false, -- W (unreliable)
        true, -- E
        false, -- R (usually manual)
        3 -- 3 autos
    )

    return target.health <= comboDamage
end

--[[
    =====================================
    MISC UTILITIES
    =====================================
]]

-- Format time to string (mm:ss)
function Utilities:FormatTime(seconds)
    local mins = math.floor(seconds / 60)
    local secs = math.floor(seconds % 60)
    return string.format("%d:%02d", mins, secs)
end

-- Lerp between two values
function Utilities:Lerp(a, b, t)
    return a + (b - a) * t
end

-- Clamp value between min and max
function Utilities:Clamp(value, min, max)
    return math.max(min, math.min(max, value))
end

-- Deep copy a table
function Utilities:DeepCopy(orig)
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

-- Get enemies in range
function Utilities:GetEnemiesInRange(range, position)
    position = position or Player.position
    local enemies = {}
    local allEnemies = ObjectManager:GetEnemyHeroes()

    for _, enemy in ipairs(allEnemies) do
        if self:IsValidTarget(enemy) then
            if position:Distance(enemy.position) <= range then
                table.insert(enemies, enemy)
            end
        end
    end

    return enemies
end

-- Get allies in range
function Utilities:GetAlliesInRange(range, position)
    position = position or Player.position
    local allies = {}
    local allAllies = ObjectManager:GetAllyHeroes()

    for _, ally in ipairs(allAllies) do
        if ally and ally.isValid and not ally.isDead and not ally.isMe then
            if position:Distance(ally.position) <= range then
                table.insert(allies, ally)
            end
        end
    end

    return allies
end

-- Get minions in range
function Utilities:GetMinionsInRange(range, enemyOnly)
    local minions = {}
    local source = enemyOnly and ObjectManager:GetEnemyMinions(range) or ObjectManager:GetMinions(range)

    for _, minion in ipairs(source) do
        if minion and minion.isValid and not minion.isDead then
            table.insert(minions, minion)
        end
    end

    return minions
end

return Utilities
