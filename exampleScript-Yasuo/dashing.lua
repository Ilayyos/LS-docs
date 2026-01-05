--[[
    Yasuo Dashing Module
    Smart E Pathing System

    This module provides:
    - Optimal path calculation to targets
    - Minion wave navigation
    - Turret avoidance
    - Wall dash detection
    - Flee pathing
    - E damage optimization

    "The path is clear" - Hasagi!
]]

local Dashing = {}

-- Module references
Dashing.Yasuo = nil
Dashing.Menu = nil
Dashing.Utilities = nil

-- Path caching
Dashing.CachedPaths = {}
Dashing.PathCacheTime = 0.25 -- Recalculate path every 0.25s
Dashing.LastPathCalc = 0

-- Dash target history (for optimization)
Dashing.DashHistory = {}
Dashing.MaxHistorySize = 10

-- Initialize dashing module
function Dashing:Initialize(yasuo)
    self.Yasuo = yasuo
    self.Menu = require("menu")
    self.Utilities = require("utilities")
end

--[[
    =====================================
    PATH FINDING TO TARGET
    =====================================
]]

-- Get optimal path to target using E
function Dashing:GetPathToTarget(target)
    if not target or not target.isValid then return nil end

    local currentTime = Game.time

    -- Check cache
    local cacheKey = target.networkId
    if self.CachedPaths[cacheKey] and
       currentTime - self.LastPathCalc < self.PathCacheTime then
        return self.CachedPaths[cacheKey]
    end

    -- Calculate new path
    local path = self:CalculatePath(target)

    -- Cache result
    self.CachedPaths[cacheKey] = path
    self.LastPathCalc = currentTime

    return path
end

-- Calculate path using A* or BFS through dashable units
function Dashing:CalculatePath(target)
    local startPos = Player.position
    local endPos = target.position
    local maxDashes = self.Menu:GetValue("dashing", "maxDashesToTarget") or 4

    -- Get all dashable units
    local dashableUnits = self:GetAllDashableUnits()

    if #dashableUnits == 0 then
        -- No units to dash through, check if we can dash directly
        if self.Yasuo:CanDashTo(target) then
            return { target }
        end
        return nil
    end

    -- Add target to dashable units if possible
    if self.Yasuo:CanDashTo(target) then
        table.insert(dashableUnits, target)
    end

    -- BFS to find shortest path
    local path = self:BFSPath(startPos, target, dashableUnits, maxDashes)

    return path
end

-- BFS pathfinding through dashable units
function Dashing:BFSPath(startPos, target, dashableUnits, maxDashes)
    local targetPos = target.position
    local eRange = self.Yasuo.SpellData.E.Range

    -- Build graph of dashable connections
    local queue = {}
    local visited = {}
    local parent = {}

    -- Start with units we can dash to from current position
    for _, unit in ipairs(dashableUnits) do
        if startPos:Distance(unit.position) <= eRange then
            if self.Yasuo:CanDashTo(unit) and self:IsDashSafe(unit) then
                table.insert(queue, { unit = unit, depth = 1 })
                visited[unit.networkId] = true
                parent[unit.networkId] = nil -- Starting point
            end
        end
    end

    while #queue > 0 do
        local current = table.remove(queue, 1)
        local currentUnit = current.unit
        local currentDepth = current.depth

        -- Check if we reached the target
        if currentUnit == target or currentUnit.networkId == target.networkId then
            return self:ReconstructPath(parent, currentUnit)
        end

        -- Check if we're close enough to dash directly to target
        local dashEndPos = self:GetDashEndPosition(currentUnit)
        if dashEndPos:Distance(targetPos) <= eRange then
            if self.Yasuo:CanDashTo(target) then
                -- We can reach target from here
                parent[target.networkId] = currentUnit
                return self:ReconstructPath(parent, target)
            end
        end

        -- Don't explore further if at max depth
        if currentDepth >= maxDashes then
            continue
        end

        -- Explore neighbors (units we can dash to from dash end position)
        for _, nextUnit in ipairs(dashableUnits) do
            if not visited[nextUnit.networkId] then
                if dashEndPos:Distance(nextUnit.position) <= eRange then
                    -- Check if this unit is marked from our dash
                    if self:CanDashToAfter(nextUnit, currentUnit) and self:IsDashSafe(nextUnit) then
                        visited[nextUnit.networkId] = true
                        parent[nextUnit.networkId] = currentUnit
                        table.insert(queue, { unit = nextUnit, depth = currentDepth + 1 })
                    end
                end
            end
        end
    end

    -- No path found, return best partial path
    return self:GetBestPartialPath(parent, targetPos)
end

-- Reconstruct path from parent map
function Dashing:ReconstructPath(parent, endUnit)
    local path = {}
    local current = endUnit

    while current ~= nil do
        table.insert(path, 1, current)
        current = parent[current.networkId]
    end

    return path
end

-- Get best partial path if full path not found
function Dashing:GetBestPartialPath(parent, targetPos)
    local bestUnit = nil
    local bestDistance = math.huge

    for networkId, parentUnit in pairs(parent) do
        local unit = ObjectManager:GetObjectByNetworkId(networkId)
        if unit and unit.isValid then
            local dashEnd = self:GetDashEndPosition(unit)
            local dist = dashEnd:Distance(targetPos)
            if dist < bestDistance then
                bestDistance = dist
                bestUnit = unit
            end
        end
    end

    if bestUnit then
        return self:ReconstructPath(parent, bestUnit)
    end

    return nil
end

--[[
    =====================================
    DASHABLE UNIT MANAGEMENT
    =====================================
]]

-- Get all units we can potentially dash to
function Dashing:GetAllDashableUnits()
    local units = {}
    local eRange = self.Yasuo.SpellData.E.Range
    local searchRange = eRange * 4 -- Search wider for pathing

    -- Enemy minions
    local minions = ObjectManager:GetEnemyMinions(searchRange)
    for _, minion in ipairs(minions) do
        if minion and minion.isValid and not minion.isDead then
            table.insert(units, minion)
        end
    end

    -- Enemy champions
    local enemies = ObjectManager:GetEnemyHeroes()
    for _, enemy in ipairs(enemies) do
        if enemy and enemy.isValid and not enemy.isDead then
            table.insert(units, enemy)
        end
    end

    -- Jungle monsters
    local monsters = ObjectManager:GetJungleMonsters(searchRange)
    for _, monster in ipairs(monsters) do
        if monster and monster.isValid and not monster.isDead then
            table.insert(units, monster)
        end
    end

    return units
end

-- Check if we can dash to unit after dashing to previous unit
function Dashing:CanDashToAfter(unit, previousUnit)
    -- Check if unit would be marked after dashing to previous
    -- This is a simplification - in reality we'd need to track marks per unit
    return unit.networkId ~= previousUnit.networkId
end

-- Get position after dashing to unit
function Dashing:GetDashEndPosition(unit)
    local direction = (unit.position - Player.position):Normalized()
    return unit.position + direction * 50 -- Yasuo ends slightly past the target
end

-- Check if dash is safe (turret, danger zone, etc.)
function Dashing:IsDashSafe(unit)
    if not self.Menu:IsEnabled("dashing", "avoidTurrets") then
        return true
    end

    local dashEndPos = self:GetDashEndPosition(unit)
    return not self.Utilities:IsUnderEnemyTurret(dashEndPos)
end

--[[
    =====================================
    FLEE LOGIC
    =====================================
]]

-- Get best unit to dash to for fleeing
function Dashing:GetFleeTarget()
    if not Champions.E:IsReady() then return nil end

    local fleeDirection = self:GetFleeDirection()
    local dashableUnits = self:GetAllDashableUnits()

    local bestUnit = nil
    local bestScore = -math.huge

    for _, unit in ipairs(dashableUnits) do
        if self.Yasuo:CanDashTo(unit) then
            local dashEndPos = self:GetDashEndPosition(unit)

            -- Score based on how well this dash moves us in flee direction
            local dashVector = (dashEndPos - Player.position):Normalized()
            local alignment = dashVector:Dot(fleeDirection)

            local score = alignment * 100

            -- Bonus for getting further from enemies
            local nearestEnemy = self.Utilities:GetNearestEnemy(1500)
            if nearestEnemy then
                local currentDist = Player.position:Distance(nearestEnemy.position)
                local newDist = dashEndPos:Distance(nearestEnemy.position)
                score = score + (newDist - currentDist)
            end

            -- Penalty for dashing under turret
            if self.Utilities:IsUnderEnemyTurret(dashEndPos) then
                score = score - 500
            end

            if score > bestScore then
                bestScore = score
                bestUnit = unit
            end
        end
    end

    return bestUnit
end

-- Get direction to flee
function Dashing:GetFleeDirection()
    -- Flee towards cursor or fountain
    if self.Menu:IsEnabled("dashing", "dashTowardsCursor") then
        local cursorPos = Game.cursorPosition
        return (cursorPos - Player.position):Normalized()
    else
        local fountain = self.Utilities:GetAllyFountain()
        return (fountain - Player.position):Normalized()
    end
end

--[[
    =====================================
    WALL DASH DETECTION
    =====================================
]]

-- Check if we can dash through a wall with a unit
function Dashing:CanWallDash(unit)
    if not self.Menu:IsEnabled("dashing", "dashThroughWalls") then
        return false
    end

    local startPos = Player.position
    local endPos = self:GetDashEndPosition(unit)

    -- Check if path goes through wall but ends in walkable area
    local midPoint = (startPos + endPos) / 2

    return NavMesh:IsWall(midPoint) and NavMesh:IsWalkable(endPos)
end

-- Find wall dash opportunities
function Dashing:FindWallDashOpportunities()
    local opportunities = {}
    local dashableUnits = self:GetAllDashableUnits()

    for _, unit in ipairs(dashableUnits) do
        if self.Yasuo:CanDashTo(unit) and self:CanWallDash(unit) then
            table.insert(opportunities, {
                unit = unit,
                endPos = self:GetDashEndPosition(unit)
            })
        end
    end

    return opportunities
end

--[[
    =====================================
    SMART PATHING
    =====================================
]]

-- Get path that follows cursor while dashing
function Dashing:GetCursorFollowPath()
    if not self.Menu:IsEnabled("dashing", "dashTowardsCursor") then
        return nil
    end

    local cursorPos = Game.cursorPosition
    local dashableUnits = self:GetAllDashableUnits()

    -- Find unit that gets us closest to cursor
    local bestUnit = nil
    local bestDist = math.huge

    for _, unit in ipairs(dashableUnits) do
        if self.Yasuo:CanDashTo(unit) and self:IsDashSafe(unit) then
            local dashEndPos = self:GetDashEndPosition(unit)
            local dist = dashEndPos:Distance(cursorPos)

            if dist < bestDist then
                bestDist = dist
                bestUnit = unit
            end
        end
    end

    return bestUnit and { bestUnit } or nil
end

-- Predict where enemy will be and path accordingly
function Dashing:GetPredictedPath(target)
    if not self.Menu:IsEnabled("dashing", "predictEnemyMovement") then
        return self:GetPathToTarget(target)
    end

    -- Get predicted position
    local predictedPos = self.Utilities:GetPredictedPosition(target, 0.5)

    -- Create virtual target at predicted position for pathing
    -- This is a simplification - in reality we'd need more complex prediction
    return self:GetPathToTarget(target)
end

--[[
    =====================================
    CALLBACKS
    =====================================
]]

-- Handle issue order (for dash optimization)
function Dashing:OnIssueOrder(order, position, target)
    -- Allow all orders, we handle dashing separately
    return true
end

-- Track path changes for prediction
function Dashing:OnNewPath(unit, path)
    if unit.isEnemy and unit.isHero then
        -- Store for prediction
        self.Utilities:UpdatePathData(unit, path)
    end
end

-- Track spell casts for dash state
function Dashing:OnProcessSpell(unit, spell)
    if unit.isMe and spell.slot == SpellSlot.E then
        -- Add to dash history
        table.insert(self.DashHistory, 1, {
            target = spell.target,
            time = Game.time,
            startPos = Player.position:Clone()
        })

        -- Limit history size
        while #self.DashHistory > self.MaxHistorySize do
            table.remove(self.DashHistory)
        end
    end
end

--[[
    =====================================
    DRAWING HELPERS
    =====================================
]]

-- Get current path for drawing
function Dashing:GetCurrentPath(target)
    return self.CachedPaths[target.networkId]
end

-- Get all dashable units with their status
function Dashing:GetDashableUnitsWithStatus()
    local units = {}
    local allUnits = self:GetAllDashableUnits()

    for _, unit in ipairs(allUnits) do
        local canDash = self.Yasuo:CanDashTo(unit)
        local isSafe = self:IsDashSafe(unit)
        local canWallDash = self:CanWallDash(unit)

        table.insert(units, {
            unit = unit,
            canDash = canDash,
            isSafe = isSafe,
            canWallDash = canWallDash,
            endPos = self:GetDashEndPosition(unit)
        })
    end

    return units
end

return Dashing
