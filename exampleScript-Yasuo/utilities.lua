--[[
    Yasuo Utilities Module
    Helper functions and calculations

    Features:
    - Target validation
    - Geometry calculations
    - Path prediction
    - Turret detection
    - Map utilities
]]

local Utilities = {}

-- Module references
Utilities.Yasuo = nil

-- Path data for prediction
Utilities.PathData = {}

-- Turret positions cache
Utilities.EnemyTurrets = {}

-- Initialize utilities
function Utilities:Initialize(yasuo)
    self.Yasuo = yasuo
    self:CacheTurretPositions()
end

-- Cache turret positions
function Utilities:CacheTurretPositions()
    self.EnemyTurrets = {}
    local turrets = ObjectManager:GetEnemyTurrets()
    for _, turret in ipairs(turrets) do
        if turret and turret.isValid then
            table.insert(self.EnemyTurrets, {
                object = turret,
                position = turret.position,
                range = 775 -- Standard turret range
            })
        end
    end
end

--[[
    =====================================
    TARGET VALIDATION
    =====================================
]]

function Utilities:IsValidTarget(target, range)
    if not target then return false end
    if not target.isValid then return false end
    if target.isDead then return false end
    if not target.isVisible then return false end
    if not target.isTargetable then return false end

    if range then
        if Player.position:Distance(target.position) > range then
            return false
        end
    end

    return true
end

function Utilities:GetNearestEnemy(range)
    local nearest = nil
    local nearestDist = math.huge

    local enemies = ObjectManager:GetEnemyHeroes()
    for _, enemy in ipairs(enemies) do
        if self:IsValidTarget(enemy, range) then
            local dist = Player.position:Distance(enemy.position)
            if dist < nearestDist then
                nearestDist = dist
                nearest = enemy
            end
        end
    end

    return nearest
end

--[[
    =====================================
    TURRET DETECTION
    =====================================
]]

function Utilities:IsUnderEnemyTurret(position)
    for _, turret in ipairs(self.EnemyTurrets) do
        if turret.object and turret.object.isValid and not turret.object.isDead then
            if position:Distance(turret.position) <= turret.range then
                return true
            end
        end
    end
    return false
end

function Utilities:GetNearestEnemyTurret(position)
    local nearest = nil
    local nearestDist = math.huge

    for _, turret in ipairs(self.EnemyTurrets) do
        if turret.object and turret.object.isValid and not turret.object.isDead then
            local dist = position:Distance(turret.position)
            if dist < nearestDist then
                nearestDist = dist
                nearest = turret
            end
        end
    end

    return nearest, nearestDist
end

--[[
    =====================================
    GEOMETRY UTILITIES
    =====================================
]]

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

function Utilities:LinesIntersect(p1, p2, p3, p4)
    local d1 = self:CrossProduct(p3, p4, p1)
    local d2 = self:CrossProduct(p3, p4, p2)
    local d3 = self:CrossProduct(p1, p2, p3)
    local d4 = self:CrossProduct(p1, p2, p4)

    if ((d1 > 0 and d2 < 0) or (d1 < 0 and d2 > 0)) and
       ((d3 > 0 and d4 < 0) or (d3 < 0 and d4 > 0)) then
        return true
    end

    if d1 == 0 and self:OnSegment(p3, p4, p1) then return true end
    if d2 == 0 and self:OnSegment(p3, p4, p2) then return true end
    if d3 == 0 and self:OnSegment(p1, p2, p3) then return true end
    if d4 == 0 and self:OnSegment(p1, p2, p4) then return true end

    return false
end

function Utilities:CrossProduct(a, b, c)
    return (c.x - a.x) * (b.z - a.z) - (c.z - a.z) * (b.x - a.x)
end

function Utilities:OnSegment(p, q, r)
    if r.x <= math.max(p.x, q.x) and r.x >= math.min(p.x, q.x) and
       r.z <= math.max(p.z, q.z) and r.z >= math.min(p.z, q.z) then
        return true
    end
    return false
end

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

--[[
    =====================================
    PATH PREDICTION
    =====================================
]]

function Utilities:UpdatePathData(unit, path)
    if not unit or not path then return end

    self.PathData[unit.networkId] = {
        path = path,
        startTime = Game.time,
        startPosition = unit.position:Clone(),
        waypoints = path.waypoints or {},
        isDashing = path.isDashing,
        dashSpeed = path.dashSpeed
    }
end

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

    if #data.waypoints > 0 then
        return data.waypoints[#data.waypoints]
    end

    return unit.position
end

--[[
    =====================================
    MAP UTILITIES
    =====================================
]]

function Utilities:GetAllyFountain()
    local team = Player.team
    if team == Team.Blue then
        return Vector3.new(400, 0, 400)
    else
        return Vector3.new(14300, 0, 14300)
    end
end

function Utilities:GetEnemyFountain()
    local team = Player.team
    if team == Team.Blue then
        return Vector3.new(14300, 0, 14300)
    else
        return Vector3.new(400, 0, 400)
    end
end

--[[
    =====================================
    MISC UTILITIES
    =====================================
]]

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

function Utilities:CountEnemiesInRange(range, position)
    return #self:GetEnemiesInRange(range, position)
end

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

return Utilities
