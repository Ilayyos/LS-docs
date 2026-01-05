--[[
    Caitlyn Drawings Module
    Visual feedback and information display

    Features:
    - Spell range indicators with glow effects
    - R range on minimap
    - Active trap visualization with timers
    - Headshot passive indicators
    - R killable target highlighting
    - Damage prediction on health bars
    - Target information display
    - Combo damage estimation
]]

local Drawings = {}

-- Module references
Drawings.Caitlyn = nil
Drawings.Menu = nil
Drawings.Utilities = nil

-- Drawing colors (will be initialized from menu)
Drawings.Colors = {
    Q = nil,
    W = nil,
    E = nil,
    R = nil,
    RKillable = ColorData(255, 0, 0, 255),
    HeadshotReady = ColorData(255, 215, 0, 255), -- Gold
    HeadshotStacks = ColorData(200, 200, 200, 255), -- Gray
    TrapTimer = ColorData(255, 255, 255, 255),
    DamageIndicator = ColorData(255, 100, 100, 200),
    ComboInfo = ColorData(255, 255, 255, 255)
}

-- Screen positions for UI elements
Drawings.UIPositions = {
    HeadshotIndicator = { x = 0, y = 0 },
    ComboInfo = { x = 0, y = 0 },
    TargetInfo = { x = 0, y = 0 }
}

-- Animation state
Drawings.Animations = {
    HeadshotPulse = 0,
    RKillablePulse = 0,
    LastTime = 0
}

-- Initialize drawings
function Drawings:Initialize(caitlyn)
    self.Caitlyn = caitlyn
    self.Menu = require("menu")
    self.Utilities = require("utilities")

    -- Initialize UI positions
    self:UpdateUIPositions()
end

-- Update UI positions based on screen resolution
function Drawings:UpdateUIPositions()
    local screenWidth = Renderer:GetWidth()
    local screenHeight = Renderer:GetHeight()

    -- Headshot indicator near player
    self.UIPositions.HeadshotIndicator = {
        x = screenWidth / 2,
        y = screenHeight / 2 + 100
    }

    -- Combo info in corner
    self.UIPositions.ComboInfo = {
        x = screenWidth - 250,
        y = 300
    }

    -- Target info below combo info
    self.UIPositions.TargetInfo = {
        x = screenWidth - 250,
        y = 400
    }
end

-- Main draw callback
function Drawings:OnDraw()
    if not self.Menu:IsEnabled("drawings", "enabled") then return end

    -- Update animations
    self:UpdateAnimations()

    -- Draw spell ranges
    self:DrawSpellRanges()

    -- Draw R on minimap
    self:DrawRMinimap()

    -- Draw active traps
    self:DrawActiveTraps()

    -- Draw headshot indicators
    self:DrawHeadshotIndicators()

    -- Draw R killable targets
    self:DrawRKillable()

    -- Draw damage on health bars
    self:DrawDamageIndicators()

    -- Draw target info
    self:DrawTargetInfo()

    -- Draw combo info
    self:DrawComboInfo()
end

-- Update animation states
function Drawings:UpdateAnimations()
    local currentTime = Game.time
    local deltaTime = currentTime - self.Animations.LastTime
    self.Animations.LastTime = currentTime

    -- Pulse animations
    self.Animations.HeadshotPulse = self.Animations.HeadshotPulse + deltaTime * 3
    if self.Animations.HeadshotPulse > math.pi * 2 then
        self.Animations.HeadshotPulse = 0
    end

    self.Animations.RKillablePulse = self.Animations.RKillablePulse + deltaTime * 4
    if self.Animations.RKillablePulse > math.pi * 2 then
        self.Animations.RKillablePulse = 0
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
        if not onlyReady or Champions.Q:IsReady() then
            local color = self.Menu:GetColor("drawings", "drawQColor")
            self:DrawRange(Champions.Q:GetRange(), color, useGlow)
        end
    end

    -- W Range
    if self.Menu:IsEnabled("drawings", "drawW") then
        if not onlyReady or Champions.W:IsReady() then
            local color = self.Menu:GetColor("drawings", "drawWColor")
            self:DrawRange(Champions.W:GetRange(), color, useGlow)
        end
    end

    -- E Range
    if self.Menu:IsEnabled("drawings", "drawE") then
        if not onlyReady or Champions.E:IsReady() then
            local color = self.Menu:GetColor("drawings", "drawEColor")
            self:DrawRange(Champions.E:GetRange(), color, useGlow)
        end
    end

    -- R Range
    if self.Menu:IsEnabled("drawings", "drawR") then
        if not onlyReady or Champions.R:IsReady() then
            local color = self.Menu:GetColor("drawings", "drawRColor")
            self:DrawRange(Champions.R:GetRange(), color, useGlow)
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
    MINIMAP R RANGE
    =====================================
]]

function Drawings:DrawRMinimap()
    if not self.Menu:IsEnabled("drawings", "drawRMinimap") then return end
    if not Champions.R:IsReady() then return end

    local rRange = Champions.R:GetRange()
    local color = self.Menu:GetColor("drawings", "drawRColor")

    -- Draw on minimap
    Renderer:DrawCircleMinimap(Player.position, rRange, color, 2)
end

--[[
    =====================================
    TRAP DRAWINGS
    =====================================
]]

function Drawings:DrawActiveTraps()
    if not self.Menu:IsEnabled("drawings", "drawTraps") then return end

    local drawTimer = self.Menu:IsEnabled("drawings", "drawTrapTimer")
    local trapDuration = self.Caitlyn.SpellData.W.TrapDuration

    for _, trap in ipairs(self.Caitlyn.State.ActiveTraps) do
        if trap.object and trap.object.isValid then
            -- Draw trap circle
            local color = ColorData(255, 255, 0, 150)
            Renderer:DrawCircle(trap.position, 67.5, color, 2)

            -- Draw trap trigger radius
            Renderer:DrawCircleFilled(trap.position, 67.5, ColorData(255, 255, 0, 50))

            -- Draw timer if enabled
            if drawTimer then
                local remaining = trap.expirationTime - Game.time
                if remaining > 0 then
                    local timerText = string.format("%.1fs", remaining)
                    local screenPos = Renderer:WorldToScreen(trap.position)

                    if screenPos.isOnScreen then
                        Renderer:DrawTextEx(
                            timerText,
                            screenPos.x - 15,
                            screenPos.y - 30,
                            self.Colors.TrapTimer,
                            FontSize.Small,
                            FontStyle.Bold,
                            TextAlignment.Center
                        )
                    end
                end
            end

            -- Draw arm time indicator for fresh traps
            local age = Game.time - trap.creationTime
            if age < self.Caitlyn.SpellData.W.ArmTime then
                local armProgress = age / self.Caitlyn.SpellData.W.ArmTime
                local armColor = ColorData(255, 100, 100, 200)

                -- Progress circle
                Renderer:DrawCircleProgress(
                    trap.position,
                    50,
                    armProgress,
                    armColor,
                    3
                )
            end
        end
    end
end

--[[
    =====================================
    HEADSHOT INDICATORS
    =====================================
]]

function Drawings:DrawHeadshotIndicators()
    -- Draw headshot ready indicator
    if self.Menu:IsEnabled("drawings", "drawHeadshotIndicator") then
        self:DrawHeadshotReadyIndicator()
    end

    -- Draw headshot stacks
    if self.Menu:IsEnabled("drawings", "drawHeadshotStacks") then
        self:DrawHeadshotStacks()
    end
end

function Drawings:DrawHeadshotReadyIndicator()
    if not self.Caitlyn.State.HeadshotReady then return end

    -- Pulsing effect
    local pulse = math.sin(self.Animations.HeadshotPulse) * 0.3 + 0.7
    local alpha = math.floor(255 * pulse)

    local color = ColorData(255, 215, 0, alpha)

    -- Draw indicator around player
    Renderer:DrawCircleGlow(
        Player.position,
        Player.attackRange + 50,
        color,
        3,
        20
    )

    -- Draw text indicator
    local screenPos = Renderer:WorldToScreen(Player.position)
    if screenPos.isOnScreen then
        Renderer:DrawTextEx(
            "HEADSHOT READY",
            screenPos.x,
            screenPos.y - 80,
            color,
            FontSize.Medium,
            FontStyle.Bold,
            TextAlignment.Center
        )
    end
end

function Drawings:DrawHeadshotStacks()
    local stacks = self.Caitlyn.State.HeadshotStacks
    local maxStacks = self.Caitlyn.State.InBrush
        and self.Caitlyn.PassiveData.StacksRequired.InBrush
        or self.Caitlyn.PassiveData.StacksRequired.Normal

    -- Don't draw if headshot is ready
    if self.Caitlyn.State.HeadshotReady then return end

    local screenPos = Renderer:WorldToScreen(Player.position)
    if not screenPos.isOnScreen then return end

    -- Draw stack counter
    local stackText = string.format("%d/%d", stacks, maxStacks)
    local progress = stacks / maxStacks

    -- Progress color (gray to gold)
    local r = math.floor(200 + (55 * progress))
    local g = math.floor(200 + (15 * progress))
    local b = math.floor(200 - (200 * progress))
    local color = ColorData(r, g, b, 255)

    -- Draw text
    Renderer:DrawTextEx(
        stackText,
        screenPos.x,
        screenPos.y + 50,
        color,
        FontSize.Small,
        FontStyle.Normal,
        TextAlignment.Center
    )

    -- Draw small progress bar
    local barWidth = 60
    local barHeight = 4
    local barX = screenPos.x - barWidth / 2
    local barY = screenPos.y + 65

    -- Background
    Renderer:DrawRectFilled(
        barX, barY,
        barWidth, barHeight,
        ColorData(50, 50, 50, 200)
    )

    -- Progress
    Renderer:DrawRectFilled(
        barX, barY,
        barWidth * progress, barHeight,
        color
    )

    -- Border
    Renderer:DrawRect(
        barX, barY,
        barWidth, barHeight,
        ColorData(100, 100, 100, 255)
    )
end

--[[
    =====================================
    R KILLABLE INDICATORS
    =====================================
]]

function Drawings:DrawRKillable()
    if not self.Menu:IsEnabled("drawings", "drawRKillable") then return end
    if not Champions.R:IsReady() then return end

    local enemies = ObjectManager:GetEnemyHeroes()
    local rRange = Champions.R:GetRange()

    for _, enemy in ipairs(enemies) do
        if self.Utilities:IsValidTarget(enemy, rRange) then
            local rDamage = self:CalculateRDamage(enemy)

            if enemy.health <= rDamage then
                self:DrawKillableIndicator(enemy)
            end
        end
    end
end

function Drawings:DrawKillableIndicator(target)
    -- Pulsing effect
    local pulse = math.sin(self.Animations.RKillablePulse) * 0.3 + 0.7
    local alpha = math.floor(255 * pulse)

    local color = ColorData(255, 0, 0, alpha)

    -- Draw circle around target
    Renderer:DrawCircleGlow(target.position, 100, color, 3, 25)

    -- Draw crosshair
    local screenPos = Renderer:WorldToScreen(target.position)
    if screenPos.isOnScreen then
        local size = 30

        -- Crosshair lines
        Renderer:DrawLine(
            screenPos.x - size, screenPos.y,
            screenPos.x + size, screenPos.y,
            color, 3
        )
        Renderer:DrawLine(
            screenPos.x, screenPos.y - size,
            screenPos.x, screenPos.y + size,
            color, 3
        )

        -- R icon text
        Renderer:DrawTextEx(
            "R KILL",
            screenPos.x,
            screenPos.y - 60,
            color,
            FontSize.Medium,
            FontStyle.Bold,
            TextAlignment.Center
        )

        -- Damage text
        local damage = math.floor(self:CalculateRDamage(target))
        local damageText = string.format("DMG: %d / HP: %d", damage, math.floor(target.health))
        Renderer:DrawTextEx(
            damageText,
            screenPos.x,
            screenPos.y + 40,
            ColorData(255, 255, 255, 200),
            FontSize.Small,
            FontStyle.Normal,
            TextAlignment.Center
        )
    end
end

function Drawings:CalculateRDamage(target)
    local rLevel = Player:GetSpell(SpellSlot.R).level
    if rLevel == 0 then return 0 end

    local baseDamage = self.Caitlyn.SpellData.R.BaseDamage[rLevel]
    local bonusAD = Player.bonusAttackDamage
    local adRatio = self.Caitlyn.SpellData.R.BonusADRatio

    local rawDamage = baseDamage + (bonusAD * adRatio)

    -- Missing health bonus
    local missingHealth = target.maxHealth - target.health
    local missingHealthBonus = missingHealth * self.Caitlyn.SpellData.R.MissingHealthRatio
    rawDamage = rawDamage + missingHealthBonus

    return DamageLib:CalculatePhysicalDamage(Player, target, rawDamage)
end

--[[
    =====================================
    DAMAGE INDICATORS ON HEALTH BARS
    =====================================
]]

function Drawings:DrawDamageIndicators()
    if not self.Menu:IsEnabled("drawings", "drawRDamage") then return end
    if not Champions.R:IsReady() then return end

    local enemies = ObjectManager:GetEnemyHeroes()

    for _, enemy in ipairs(enemies) do
        if self.Utilities:IsValidTarget(enemy) then
            self:DrawDamageOnHealthBar(enemy)
        end
    end
end

function Drawings:DrawDamageOnHealthBar(target)
    local rDamage = self:CalculateRDamage(target)
    local healthAfterR = math.max(0, target.health - rDamage)
    local healthPercent = healthAfterR / target.maxHealth

    -- Get health bar position
    local healthBarPos = target:GetHealthBarPosition()
    if not healthBarPos then return end

    -- Health bar dimensions (approximate)
    local barWidth = 103
    local barHeight = 9
    local barX = healthBarPos.x - barWidth / 2
    local barY = healthBarPos.y

    -- Calculate damage indicator position
    local currentHealthWidth = (target.health / target.maxHealth) * barWidth
    local afterDamageWidth = healthPercent * barWidth

    -- Draw damage region
    local damageWidth = currentHealthWidth - afterDamageWidth
    if damageWidth > 0 then
        Renderer:DrawRectFilled(
            barX + afterDamageWidth,
            barY,
            damageWidth,
            barHeight,
            self.Colors.DamageIndicator
        )

        -- Draw R text on health bar if killable
        if healthAfterR <= 0 then
            Renderer:DrawTextEx(
                "R",
                barX + barWidth + 10,
                barY - 2,
                ColorData(255, 0, 0, 255),
                FontSize.Small,
                FontStyle.Bold,
                TextAlignment.Left
            )
        end
    end
end

--[[
    =====================================
    TARGET INFO DISPLAY
    =====================================
]]

function Drawings:DrawTargetInfo()
    if not self.Menu:IsEnabled("drawings", "drawTargetInfo") then return end

    local target = TargetSelector:GetTarget(Champions.Q:GetRange(), DamageType.Physical)
    if not target then return end

    local x = self.UIPositions.TargetInfo.x
    local y = self.UIPositions.TargetInfo.y

    -- Background
    Renderer:DrawRectFilled(x - 10, y - 5, 220, 100, ColorData(0, 0, 0, 180))
    Renderer:DrawRect(x - 10, y - 5, 220, 100, ColorData(100, 100, 100, 255))

    -- Title
    Renderer:DrawTextEx(
        "Target: " .. target.charName,
        x,
        y,
        ColorData(255, 200, 0, 255),
        FontSize.Small,
        FontStyle.Bold,
        TextAlignment.Left
    )

    -- Health info
    local healthText = string.format("HP: %d / %d (%.0f%%)",
        math.floor(target.health),
        math.floor(target.maxHealth),
        (target.health / target.maxHealth) * 100
    )
    Renderer:DrawTextEx(healthText, x, y + 20, ColorData(255, 255, 255, 255), FontSize.Small)

    -- R Damage info
    local rDamage = self:CalculateRDamage(target)
    local rText = string.format("R Damage: %d", math.floor(rDamage))
    local rKillable = target.health <= rDamage
    local rColor = rKillable and ColorData(0, 255, 0, 255) or ColorData(255, 100, 100, 255)
    Renderer:DrawTextEx(rText, x, y + 40, rColor, FontSize.Small)

    -- Kill status
    if rKillable then
        Renderer:DrawTextEx("KILLABLE WITH R", x, y + 60, ColorData(0, 255, 0, 255), FontSize.Small, FontStyle.Bold)
    else
        local hpAfter = math.floor(target.health - rDamage)
        Renderer:DrawTextEx(string.format("HP After R: %d", hpAfter), x, y + 60, ColorData(255, 255, 255, 200), FontSize.Small)
    end

    -- Distance
    local distance = math.floor(Player.position:Distance(target.position))
    Renderer:DrawTextEx(string.format("Distance: %d", distance), x, y + 80, ColorData(200, 200, 200, 255), FontSize.Small)
end

--[[
    =====================================
    COMBO INFO DISPLAY
    =====================================
]]

function Drawings:DrawComboInfo()
    if not self.Menu:IsEnabled("drawings", "drawComboInfo") then return end

    local x = self.UIPositions.ComboInfo.x
    local y = self.UIPositions.ComboInfo.y

    -- Background
    Renderer:DrawRectFilled(x - 10, y - 5, 220, 80, ColorData(0, 0, 0, 180))
    Renderer:DrawRect(x - 10, y - 5, 220, 80, ColorData(100, 100, 100, 255))

    -- Title
    Renderer:DrawTextEx(
        "Caitlyn Status",
        x,
        y,
        ColorData(255, 200, 0, 255),
        FontSize.Small,
        FontStyle.Bold,
        TextAlignment.Left
    )

    -- Headshot status
    local headshotText = self.Caitlyn.State.HeadshotReady
        and "Headshot: READY"
        or string.format("Headshot: %d stacks", self.Caitlyn.State.HeadshotStacks)
    local headshotColor = self.Caitlyn.State.HeadshotReady
        and ColorData(255, 215, 0, 255)
        or ColorData(200, 200, 200, 255)
    Renderer:DrawTextEx(headshotText, x, y + 20, headshotColor, FontSize.Small)

    -- Active traps
    local trapCount = #self.Caitlyn.State.ActiveTraps
    local wLevel = Player:GetSpell(SpellSlot.W).level
    local maxTraps = wLevel > 0 and self.Caitlyn.SpellData.W.MaxTraps[wLevel] or 3
    Renderer:DrawTextEx(
        string.format("Traps: %d / %d", trapCount, maxTraps),
        x,
        y + 40,
        ColorData(255, 255, 0, 255),
        FontSize.Small
    )

    -- R Channel status
    if self.Caitlyn.State.IsChannelingR then
        local channelTime = Game.time - self.Caitlyn.State.RStartTime
        Renderer:DrawTextEx(
            string.format("R CHANNELING: %.1fs", channelTime),
            x,
            y + 60,
            ColorData(255, 0, 0, 255),
            FontSize.Small,
            FontStyle.Bold
        )
    else
        -- Brush status
        local brushText = self.Caitlyn.State.InBrush and "In Brush (Fast Stacks)" or "Not in Brush"
        local brushColor = self.Caitlyn.State.InBrush
            and ColorData(0, 255, 100, 255)
            or ColorData(150, 150, 150, 255)
        Renderer:DrawTextEx(brushText, x, y + 60, brushColor, FontSize.Small)
    end
end

--[[
    =====================================
    HELPER DRAWING FUNCTIONS
    =====================================
]]

-- Draw progress circle
function Renderer:DrawCircleProgress(position, radius, progress, color, thickness)
    local segments = 36
    local endSegment = math.floor(segments * progress)

    local angleStep = (math.pi * 2) / segments

    for i = 0, endSegment - 1 do
        local angle1 = i * angleStep - math.pi / 2
        local angle2 = (i + 1) * angleStep - math.pi / 2

        local x1 = position.x + math.cos(angle1) * radius
        local z1 = position.z + math.sin(angle1) * radius
        local x2 = position.x + math.cos(angle2) * radius
        local z2 = position.z + math.sin(angle2) * radius

        local p1 = Renderer:WorldToScreen(Vector3.new(x1, position.y, z1))
        local p2 = Renderer:WorldToScreen(Vector3.new(x2, position.y, z2))

        if p1.isOnScreen and p2.isOnScreen then
            Renderer:DrawLine(p1.x, p1.y, p2.x, p2.y, color, thickness)
        end
    end
end

return Drawings
