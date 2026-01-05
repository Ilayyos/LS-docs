--[[
    Yasuo Drawings Module
    Visual Feedback System

    Features:
    - Spell range indicators
    - E-able target highlighting
    - Dash path visualization
    - Q stack indicator
    - Airborne target markers
    - Wind Wall visualization
    - Incoming projectile warnings
    - Combo opportunity indicators
    - Kill potential display
]]

local Drawings = {}

-- Module references
Drawings.Yasuo = nil
Drawings.Menu = nil
Drawings.Utilities = nil
Drawings.Dashing = nil
Drawings.WindWall = nil

-- Animation state
Drawings.Animations = {
    TornadoPulse = 0,
    AirbornePulse = 0,
    DashArrow = 0,
    LastTime = 0
}

-- Colors
Drawings.Colors = {
    Q = ColorData(255, 255, 255, 255),
    Q3 = ColorData(0, 200, 255, 255),
    E = ColorData(255, 150, 0, 255),
    EMarked = ColorData(255, 50, 50, 150),
    R = ColorData(255, 0, 100, 255),
    WindWall = ColorData(0, 200, 255, 150),
    Projectile = ColorData(255, 0, 0, 200),
    Airborne = ColorData(255, 255, 0, 255),
    DashPath = ColorData(0, 255, 150, 200),
    Killable = ColorData(0, 255, 0, 255)
}

-- Initialize drawings
function Drawings:Initialize(yasuo)
    self.Yasuo = yasuo
    self.Menu = require("menu")
    self.Utilities = require("utilities")
    self.Dashing = require("dashing")
    self.WindWall = require("windwall")
end

-- Main draw callback
function Drawings:OnDraw()
    if not self.Menu:IsEnabled("drawings", "enabled") then return end

    self:UpdateAnimations()

    self:DrawSpellRanges()
    self:DrawETargets()
    self:DrawDashPath()
    self:DrawQStacks()
    self:DrawWindWall()
    self:DrawProjectiles()
    self:DrawAirborneTargets()
    self:DrawComboInfo()
    self:DrawKillableTargets()
end

-- Update animations
function Drawings:UpdateAnimations()
    local currentTime = Game.time
    local deltaTime = currentTime - self.Animations.LastTime
    self.Animations.LastTime = currentTime

    self.Animations.TornadoPulse = self.Animations.TornadoPulse + deltaTime * 4
    if self.Animations.TornadoPulse > math.pi * 2 then
        self.Animations.TornadoPulse = 0
    end

    self.Animations.AirbornePulse = self.Animations.AirbornePulse + deltaTime * 5
    if self.Animations.AirbornePulse > math.pi * 2 then
        self.Animations.AirbornePulse = 0
    end

    self.Animations.DashArrow = self.Animations.DashArrow + deltaTime * 3
    if self.Animations.DashArrow > 1 then
        self.Animations.DashArrow = 0
    end
end

--[[
    =====================================
    SPELL RANGE DRAWINGS
    =====================================
]]

function Drawings:DrawSpellRanges()
    local onlyReady = self.Menu:IsEnabled("drawings", "onlyWhenReady")
    local useGlow = self.Menu:IsEnabled("drawings", "useGlowCircles")

    -- Q Range
    if self.Menu:IsEnabled("drawings", "drawQ") then
        if not self.Yasuo.State.HasTornado then
            if not onlyReady or Champions.Q:IsReady() then
                local color = self.Menu:GetColor("drawings", "drawQColor")
                self:DrawRange(self.Yasuo.SpellData.Q.Range, color, useGlow)
            end
        end
    end

    -- Q3 Range (Tornado)
    if self.Menu:IsEnabled("drawings", "drawQ3") then
        if self.Yasuo.State.HasTornado then
            if not onlyReady or Champions.Q:IsReady() then
                local color = self.Menu:GetColor("drawings", "drawQ3Color")
                -- Pulsing effect for tornado
                local pulse = math.sin(self.Animations.TornadoPulse) * 0.2 + 0.8
                color = ColorData(color.r, color.g, color.b, math.floor(color.a * pulse))
                self:DrawRange(self.Yasuo.SpellData.Q.TornadoRange, color, useGlow)
            end
        end
    end

    -- E Range
    if self.Menu:IsEnabled("drawings", "drawE") then
        if not onlyReady or Champions.E:IsReady() then
            local color = self.Menu:GetColor("drawings", "drawEColor")
            self:DrawRange(self.Yasuo.SpellData.E.Range, color, useGlow)
        end
    end

    -- R Range
    if self.Menu:IsEnabled("drawings", "drawR") then
        if not onlyReady or Champions.R:IsReady() then
            local color = self.Menu:GetColor("drawings", "drawRColor")
            self:DrawRange(self.Yasuo.SpellData.R.Range, color, useGlow)
        end
    end
end

function Drawings:DrawRange(range, color, useGlow)
    if useGlow then
        Renderer:DrawCircleGlow(Player.position, range, color, 2, 15)
    else
        Renderer:DrawCircle(Player.position, range, color, 2)
    end
end

--[[
    =====================================
    E TARGET DRAWINGS
    =====================================
]]

function Drawings:DrawETargets()
    if not self.Menu:IsEnabled("drawings", "drawETargets") then return end

    local dashableUnits = self.Dashing:GetDashableUnitsWithStatus()

    for _, data in ipairs(dashableUnits) do
        local unit = data.unit
        local screenPos = Renderer:WorldToScreen(unit.position)

        if screenPos.isOnScreen then
            if data.canDash then
                -- Green circle for dashable
                local color = data.isSafe and ColorData(0, 255, 100, 200) or ColorData(255, 200, 0, 200)
                Renderer:DrawCircle(unit.position, 50, color, 2)

                -- Wall dash indicator
                if data.canWallDash then
                    Renderer:DrawTextEx("WALL", screenPos.x, screenPos.y - 30,
                        ColorData(0, 255, 255, 255), FontSize.Small, FontStyle.Bold, TextAlignment.Center)
                end
            else
                -- Red circle for marked (can't dash)
                Renderer:DrawCircle(unit.position, 50, self.Colors.EMarked, 2)
            end
        end
    end
end

--[[
    =====================================
    DASH PATH DRAWING
    =====================================
]]

function Drawings:DrawDashPath()
    if not self.Menu:IsEnabled("drawings", "drawEPath") then return end

    local target = TargetSelector:GetTarget(self.Yasuo.SpellData.R.Range, DamageType.Physical)
    if not target then return end

    local path = self.Dashing:GetCurrentPath(target)
    if not path or #path == 0 then return end

    -- Draw path
    local lastPos = Player.position
    for i, unit in ipairs(path) do
        local nextPos = unit.position

        -- Draw line
        local startScreen = Renderer:WorldToScreen(lastPos)
        local endScreen = Renderer:WorldToScreen(nextPos)

        if startScreen.isOnScreen or endScreen.isOnScreen then
            Renderer:DrawLine(startScreen.x, startScreen.y, endScreen.x, endScreen.y,
                self.Colors.DashPath, 3)

            -- Draw arrow
            self:DrawArrow(lastPos, nextPos, self.Colors.DashPath)
        end

        -- Draw circle at dash point
        Renderer:DrawCircle(nextPos, 40, self.Colors.DashPath, 2)

        -- Draw number
        local numScreen = Renderer:WorldToScreen(nextPos)
        if numScreen.isOnScreen then
            Renderer:DrawTextEx(tostring(i), numScreen.x, numScreen.y - 20,
                ColorData(255, 255, 255, 255), FontSize.Small, FontStyle.Bold, TextAlignment.Center)
        end

        -- Calculate dash end for next segment
        local direction = (nextPos - lastPos):Normalized()
        lastPos = nextPos + direction * 50
    end
end

function Drawings:DrawArrow(from, to, color)
    local direction = (to - from):Normalized()
    local midPoint = (from + to) / 2

    -- Animate arrow position
    local animOffset = self.Animations.DashArrow
    local arrowPos = from + (to - from) * animOffset

    local arrowScreen = Renderer:WorldToScreen(arrowPos)
    if arrowScreen.isOnScreen then
        -- Simple arrow using lines
        local perpendicular = Vector3.new(-direction.z, 0, direction.x)
        local arrowSize = 15

        local arrowBack = arrowPos - direction * arrowSize
        local arrowLeft = arrowBack + perpendicular * arrowSize * 0.5
        local arrowRight = arrowBack - perpendicular * arrowSize * 0.5

        local tipScreen = Renderer:WorldToScreen(arrowPos)
        local leftScreen = Renderer:WorldToScreen(arrowLeft)
        local rightScreen = Renderer:WorldToScreen(arrowRight)

        Renderer:DrawLine(tipScreen.x, tipScreen.y, leftScreen.x, leftScreen.y, color, 2)
        Renderer:DrawLine(tipScreen.x, tipScreen.y, rightScreen.x, rightScreen.y, color, 2)
    end
end

--[[
    =====================================
    Q STACKS DRAWING
    =====================================
]]

function Drawings:DrawQStacks()
    if not self.Menu:IsEnabled("drawings", "drawQStacks") then return end

    local screenPos = Renderer:WorldToScreen(Player.position)
    if not screenPos.isOnScreen then return end

    local stacks = self.Yasuo.State.QStacks
    local hasTornado = self.Yasuo.State.HasTornado

    local x = screenPos.x
    local y = screenPos.y + 60

    if hasTornado then
        -- Tornado ready indicator
        local pulse = math.sin(self.Animations.TornadoPulse) * 0.3 + 0.7
        local alpha = math.floor(255 * pulse)

        Renderer:DrawTextEx("TORNADO READY", x, y,
            ColorData(0, 200, 255, alpha), FontSize.Medium, FontStyle.Bold, TextAlignment.Center)

        -- Draw tornado icon (spiral effect)
        local spiralColor = ColorData(0, 200, 255, alpha)
        Renderer:DrawCircleGlow(Player.position, 100, spiralColor, 2, 25)
    else
        -- Stack counter
        local stackText = string.format("Q: %d/2", stacks)
        local color = stacks > 0 and ColorData(200, 200, 255, 255) or ColorData(150, 150, 150, 255)

        Renderer:DrawTextEx(stackText, x, y, color, FontSize.Small, FontStyle.Normal, TextAlignment.Center)

        -- Progress bar
        local barWidth = 60
        local barHeight = 6
        local barX = x - barWidth / 2
        local barY = y + 15

        -- Background
        Renderer:DrawRectFilled(barX, barY, barWidth, barHeight, ColorData(50, 50, 50, 200))

        -- Progress
        local progress = stacks / 2
        Renderer:DrawRectFilled(barX, barY, barWidth * progress, barHeight, ColorData(0, 150, 255, 255))

        -- Border
        Renderer:DrawRect(barX, barY, barWidth, barHeight, ColorData(100, 100, 100, 255))
    end
end

--[[
    =====================================
    WIND WALL DRAWING
    =====================================
]]

function Drawings:DrawWindWall()
    if not self.Menu:IsEnabled("drawings", "drawWindWall") then return end

    local wallInfo = self.WindWall:GetWallInfo()
    if not wallInfo then return end

    local wLevel = Player:GetSpell(SpellSlot.W).level
    local wallWidth = self.Yasuo.SpellData.W.WallWidth[wLevel] or 300

    -- Draw wall line
    local wallPos = wallInfo.position
    local perpendicular = Vector3.new(1, 0, 0) -- Simplified

    local left = Vector3.new(wallPos.x - wallWidth/2, wallPos.y, wallPos.z)
    local right = Vector3.new(wallPos.x + wallWidth/2, wallPos.y, wallPos.z)

    local leftScreen = Renderer:WorldToScreen(left)
    local rightScreen = Renderer:WorldToScreen(right)

    if leftScreen.isOnScreen or rightScreen.isOnScreen then
        Renderer:DrawLine(leftScreen.x, leftScreen.y, rightScreen.x, rightScreen.y,
            self.Colors.WindWall, 5)
    end

    -- Draw remaining time
    local centerScreen = Renderer:WorldToScreen(wallPos)
    if centerScreen.isOnScreen then
        local remaining = wallInfo.remaining
        Renderer:DrawTextEx(string.format("%.1fs", remaining),
            centerScreen.x, centerScreen.y - 20,
            ColorData(255, 255, 255, 255), FontSize.Small, FontStyle.Normal, TextAlignment.Center)
    end
end

--[[
    =====================================
    PROJECTILE WARNINGS
    =====================================
]]

function Drawings:DrawProjectiles()
    if not self.Menu:IsEnabled("drawings", "drawProjectiles") then return end

    local missiles = self.WindWall:GetTrackedMissiles()

    for _, missileData in pairs(missiles) do
        local missile = missileData.object
        if missile and missile.isValid then
            local missileScreen = Renderer:WorldToScreen(missile.position)

            if missileScreen.isOnScreen then
                -- Draw missile position
                Renderer:DrawCircle(missile.position, 30, self.Colors.Projectile, 2)

                -- Draw danger indicator
                local danger = missileData.spellInfo and missileData.spellInfo.danger or 3
                local dangerText = string.rep("!", danger)
                Renderer:DrawTextEx(dangerText, missileScreen.x, missileScreen.y - 25,
                    self.Colors.Projectile, FontSize.Small, FontStyle.Bold, TextAlignment.Center)

                -- Draw path
                if missileData.endPosition then
                    local endScreen = Renderer:WorldToScreen(missileData.endPosition)
                    Renderer:DrawLine(missileScreen.x, missileScreen.y,
                        endScreen.x, endScreen.y, self.Colors.Projectile, 2)
                end
            end
        end
    end
end

--[[
    =====================================
    AIRBORNE TARGET DRAWING
    =====================================
]]

function Drawings:DrawAirborneTargets()
    if not self.Menu:IsEnabled("drawings", "drawAirborneTargets") then return end
    if not Champions.R:IsReady() then return end

    local enemies = ObjectManager:GetEnemyHeroes()

    for _, enemy in ipairs(enemies) do
        if self.Utilities:IsValidTarget(enemy, self.Yasuo.SpellData.R.Range) then
            local Logic = require("logic")
            if Logic:IsAirborne(enemy) then
                local screenPos = Renderer:WorldToScreen(enemy.position)

                if screenPos.isOnScreen then
                    -- Pulsing circle
                    local pulse = math.sin(self.Animations.AirbornePulse) * 0.3 + 0.7
                    local alpha = math.floor(255 * pulse)
                    local color = ColorData(255, 255, 0, alpha)

                    Renderer:DrawCircleGlow(enemy.position, 120, color, 3, 30)

                    -- R indicator
                    Renderer:DrawTextEx("PRESS R!", screenPos.x, screenPos.y - 60,
                        ColorData(255, 255, 0, 255), FontSize.Large, FontStyle.Bold, TextAlignment.Center)
                end
            end
        end
    end
end

--[[
    =====================================
    COMBO INFO DISPLAY
    =====================================
]]

function Drawings:DrawComboInfo()
    if not self.Menu:IsEnabled("drawings", "drawComboInfo") then return end

    local screenWidth = Renderer:GetWidth()
    local x = screenWidth - 200
    local y = 250

    -- Background
    Renderer:DrawRectFilled(x - 10, y - 5, 180, 120, ColorData(0, 0, 0, 180))
    Renderer:DrawRect(x - 10, y - 5, 180, 120, ColorData(100, 100, 100, 255))

    -- Title
    Renderer:DrawTextEx("YASUO STATUS", x, y,
        ColorData(0, 200, 255, 255), FontSize.Small, FontStyle.Bold, TextAlignment.Left)

    -- Q Status
    local qText = self.Yasuo.State.HasTornado and "Q: TORNADO" or string.format("Q: %d stacks", self.Yasuo.State.QStacks)
    local qColor = self.Yasuo.State.HasTornado and ColorData(0, 255, 255, 255) or ColorData(200, 200, 200, 255)
    Renderer:DrawTextEx(qText, x, y + 20, qColor, FontSize.Small)

    -- E Status
    local eText = self.Yasuo.State.IsDashing and "E: DASHING" or "E: Ready"
    local eColor = self.Yasuo.State.IsDashing and ColorData(255, 200, 0, 255) or ColorData(200, 200, 200, 255)
    Renderer:DrawTextEx(eText, x, y + 40, eColor, FontSize.Small)

    -- R Status
    local rText = Champions.R:IsReady() and "R: READY" or "R: Cooldown"
    local rColor = Champions.R:IsReady() and ColorData(0, 255, 0, 255) or ColorData(255, 100, 100, 255)
    Renderer:DrawTextEx(rText, x, y + 60, rColor, FontSize.Small)

    -- Advanced combo readiness
    if self.Yasuo.State.KeybladeReady then
        Renderer:DrawTextEx("KEYBLADE READY!", x, y + 80,
            ColorData(255, 200, 0, 255), FontSize.Small, FontStyle.Bold)
    elseif self.Yasuo.State.AirbladeReady then
        Renderer:DrawTextEx("AIRBLADE READY!", x, y + 80,
            ColorData(0, 255, 200, 255), FontSize.Small, FontStyle.Bold)
    elseif self.Yasuo.State.HasTornado then
        Renderer:DrawTextEx("BEYBLADE READY!", x, y + 80,
            ColorData(0, 200, 255, 255), FontSize.Small, FontStyle.Bold)
    end

    -- Passive shield
    if self.Yasuo.State.ShieldActive then
        Renderer:DrawTextEx("SHIELD ACTIVE", x, y + 100,
            ColorData(255, 255, 255, 255), FontSize.Small, FontStyle.Bold)
    end
end

--[[
    =====================================
    KILLABLE TARGETS
    =====================================
]]

function Drawings:DrawKillableTargets()
    if not self.Menu:IsEnabled("drawings", "drawKillable") then return end

    local Logic = require("logic")
    local enemies = ObjectManager:GetEnemyHeroes()

    for _, enemy in ipairs(enemies) do
        if self.Utilities:IsValidTarget(enemy, 2000) then
            if Logic:IsKillable(enemy) then
                local screenPos = Renderer:WorldToScreen(enemy.position)

                if screenPos.isOnScreen then
                    Renderer:DrawCircle(enemy.position, 100, self.Colors.Killable, 3)
                    Renderer:DrawTextEx("KILLABLE", screenPos.x, screenPos.y + 50,
                        self.Colors.Killable, FontSize.Small, FontStyle.Bold, TextAlignment.Center)
                end
            end
        end
    end
end

return Drawings
