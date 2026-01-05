--[[
    Yasuo Wind Wall Module
    Automatic Projectile Blocking System

    This module provides:
    - Frame-perfect projectile detection
    - Instant Wind Wall placement
    - Smart angle calculation
    - Priority-based blocking
    - Ally protection
    - Dangerous spell database

    "You can't hit what you can't see" - The Wall
]]

local WindWall = {}

-- Module references
WindWall.Yasuo = nil
WindWall.Menu = nil
WindWall.Utilities = nil

-- Active projectile tracking
WindWall.TrackedMissiles = {} -- Currently tracked missiles
WindWall.BlockedSpells = {} -- Recently blocked (cooldown tracking)

-- Missile database (pre-calculated hashes for performance)
WindWall.MissileHashes = {}

-- Dangerous spell data
WindWall.DangerousSpells = {
    -- { champion, spellName, missilePattern, dangerLevel, isCC, isUltimate, speed, width }

    -- ADC Projectiles
    { "Ashe", "AsheR", "Ashe_R_Missile", 5, true, true, 1600, 130 },
    { "Ashe", "AsheW", "AsheW_Missile", 2, false, false, 2000, 20 },
    { "Caitlyn", "CaitlynR", "CaitlynAceintheHoleMissile", 5, false, true, 3200, 40 },
    { "Draven", "DravenR", "DravenR", 5, false, true, 2000, 160 },
    { "Ezreal", "EzrealR", "EzrealR", 4, false, true, 2000, 160 },
    { "Ezreal", "EzrealQ", "EzrealQ", 2, false, false, 2000, 60 },
    { "Ezreal", "EzrealW", "EzrealW", 2, false, false, 1600, 80 },
    { "Jinx", "JinxR", "JinxR", 5, false, true, 1700, 140 },
    { "Jinx", "JinxW", "JinxWMissile", 3, true, false, 3300, 60 },
    { "Jhin", "JhinR", "JhinRShot", 4, false, true, 5000, 80 },
    { "Jhin", "JhinW", "JhinW", 4, true, false, math.huge, 40 },
    { "KogMaw", "KogMawQ", "KogMawQ", 2, false, false, 1650, 70 },
    { "Lucian", "LucianQ", "LucianQ", 3, false, false, math.huge, 65 },
    { "Lucian", "LucianW", "LucianW", 2, false, false, 1600, 55 },
    { "MissFortune", "MissFortuneBulletTime", "MissFortuneBulletsBoss", 5, false, true, 2000, 100 },
    { "Sivir", "SivirQ", "SivirQMissile", 3, false, false, 1350, 90 },
    { "Tristana", "TristanaR", "TristanaR", 4, false, true, 2000, 100 },
    { "Twitch", "TwitchR", "TwitchBoltCrit", 4, false, true, 4000, 40 },
    { "Varus", "VarusQ", "VarusQMissile", 3, false, false, 1850, 70 },
    { "Varus", "VarusR", "VarusRMissile", 5, true, true, 1500, 120 },
    { "Xayah", "XayahQ", "XayahQMissile", 2, false, false, 2500, 50 },

    -- Mage Projectiles
    { "Ahri", "AhriE", "AhriSeduceMissile", 5, true, false, 1550, 60 },
    { "Ahri", "AhriQ", "AhriOrbMissile", 3, false, false, 2500, 100 },
    { "Anivia", "AniviaQ", "AniviaQ", 4, true, false, 850, 110 },
    { "Brand", "BrandQ", "BrandQMissile", 4, true, false, 1550, 60 },
    { "Brand", "BrandR", "BrandR", 4, false, true, 750, 0 }, -- Bouncing
    { "Cassiopeia", "CassiopeiaQ", "CassiopeiaQ", 2, false, false, math.huge, 150 },
    { "Diana", "DianaQ", "DianaQMissile", 3, false, false, 1900, 185 },
    { "Elise", "EliseE", "EliseHumanE", 4, true, false, 1600, 55 },
    { "Fizz", "FizzR", "FizzRMissile", 5, true, true, 1300, 120 },
    { "Karma", "KarmaQ", "KarmaQMissile", 3, false, false, 1700, 60 },
    { "Kennen", "KennenQ", "KennenShurikenHurlMissile1", 3, true, false, 1700, 50 },
    { "LeBlanc", "LeBlancE", "LeBlancE", 4, true, false, 1600, 55 },
    { "Lissandra", "LissandraQ", "LissandraQMissile", 3, true, false, 2200, 75 },
    { "Lux", "LuxQ", "LuxLightBindingMissile", 5, true, false, 1200, 70 },
    { "Lux", "LuxR", "LuxRMissile", 4, false, true, math.huge, 110 },
    { "Morgana", "MorganaQ", "MorganaQ", 5, true, false, 1200, 70 },
    { "Orianna", "OriannaQ", "OrianaQCommand", 2, false, false, 1400, 80 },
    { "Syndra", "SyndraQ", "SyndraQSpell", 2, false, false, math.huge, 200 },
    { "Syndra", "SyndraE", "SyndraE", 4, true, false, 1600, 100 },
    { "TwistedFate", "TwistedFateQ", "TwistedFateQ", 3, false, false, 1000, 40 },
    { "Veigar", "VeigarR", "VeigarR", 5, false, true, 2000, 70 },
    { "Velkoz", "VelkozQ", "VelkozQMissile", 3, false, false, 1300, 50 },
    { "Viktor", "ViktorE", "ViktorDeathRayMissile", 3, false, false, math.huge, 80 },
    { "Xerath", "XerathE", "XerathMageSpearMissile", 4, true, false, 1400, 60 },
    { "Ziggs", "ZiggsQ", "ZiggsQSpell", 3, false, false, 1700, 90 },
    { "Ziggs", "ZiggsR", "ZiggsR", 4, false, true, 1500, 500 },
    { "Zoe", "ZoeQ", "ZoeQMissile", 4, false, false, 2500, 50 },
    { "Zoe", "ZoeE", "ZoeE", 5, true, false, 1700, 50 },
    { "Zyra", "ZyraE", "ZyraE", 4, true, false, 1150, 70 },

    -- Support Projectiles
    { "Blitzcrank", "BlitzcrankQ", "BlitzcrankQMissile", 5, true, false, 1800, 70 },
    { "Braum", "BraumR", "BraumRMissile", 4, true, true, 1200, 115 },
    { "Janna", "JannaQ", "JannaQ", 3, true, false, 900, 120 },
    { "Leona", "LeonaE", "LeonaZenithBladeMissile", 4, true, false, 2000, 70 },
    { "Lulu", "LuluQ", "LuluQMissile", 2, true, false, 1450, 60 },
    { "Nami", "NamiQ", "NamiQMissile", 4, true, false, 850, 200 },
    { "Nami", "NamiR", "NamiRMissile", 5, true, true, 850, 250 },
    { "Nautilus", "NautilusQ", "NautilusAnchorDragMissile", 5, true, false, 2000, 90 },
    { "Pyke", "PykeQ", "PykeQMissile", 4, true, false, 2000, 70 },
    { "Rakan", "RakanQ", "RakanQ", 2, false, false, 1800, 65 },
    { "Senna", "SennaW", "SennaW", 4, true, false, 1200, 70 },
    { "Senna", "SennaR", "SennaR", 4, false, true, 20000, 180 },
    { "Seraphine", "SeraphineR", "SeraphineR", 5, true, true, 1600, 160 },
    { "Sona", "SonaR", "SonaR", 5, true, true, 2400, 140 },
    { "Soraka", "SorakaQ", "SorakaQMissile", 2, true, false, 1150, 235 },
    { "Thresh", "ThreshQ", "ThreshQMissile", 5, true, false, 1900, 70 },
    { "Thresh", "ThreshE", "ThreshEMissile", 3, true, false, 2000, 110 },
    { "Zyra", "ZyraQ", "ZyraQ", 2, false, false, math.huge, 220 },

    -- Assassin/Fighter Projectiles
    { "Akali", "AkaliQ", "AkaliQMissile", 2, false, false, 1800, 50 },
    { "Camille", "CamilleE", "CamilleE", 4, true, false, 1900, 60 },
    { "Irelia", "IreliaE", "IreliaE", 4, true, false, 2000, 70 },
    { "Irelia", "IreliaR", "IreliaR", 4, true, true, 2000, 160 },
    { "Kayn", "KaynQ", "KaynQ", 2, false, false, 1600, 60 },
    { "LeeSin", "LeeSinQ", "BlindMonkQOne", 4, false, false, 1800, 60 },
    { "Nidalee", "NidaleeQ", "NidaleeSpear", 4, false, false, 1300, 40 },
    { "Pantheon", "PantheonQ", "PantheonQMissile", 3, false, false, 2700, 60 },
    { "Qiyana", "QiyanaQ", "QiyanaQ", 3, false, false, 1600, 55 },
    { "Rengar", "RengarE", "RengarEMis", 3, true, false, 1500, 70 },
    { "Sejuani", "SejuaniR", "SejuaniRMissile", 5, true, true, 1600, 120 },
    { "Sylas", "SylasE", "SylasEMissile", 3, true, false, 1800, 60 },
    { "Talon", "TalonW", "TalonWMissile", 2, false, false, 2300, 80 },
    { "Yone", "YoneQ3", "YoneQ3Missile", 4, true, false, 1500, 80 },
    { "Zed", "ZedQ", "ZedQMissile", 3, false, false, 1700, 50 },

    -- Tank Projectiles
    { "Amumu", "AmumuQ", "AmumuQMissile", 4, true, false, 2000, 80 },
    { "Gragas", "GragasR", "GragasRMissile", 4, true, true, 1800, 200 },
    { "Malphite", "MalphiteQ", "MalphiteQ", 2, true, false, 1200, 70 },
    { "Maokai", "MaokaiQ", "MaokaiQMissile", 2, true, false, 1600, 110 },
    { "Ornn", "OrnnQ", "OrnnQ", 3, true, false, 1800, 65 },
    { "Sion", "SionE", "SionEMissile", 3, true, false, 1800, 100 },
    { "Zac", "ZacQ", "ZacQMissile", 2, false, false, 2800, 120 }
}

-- Initialize wind wall module
function WindWall:Initialize(yasuo)
    self.Yasuo = yasuo
    self.Menu = require("menu")
    self.Utilities = require("utilities")

    -- Pre-hash missile names for performance
    self:InitializeMissileHashes()
end

-- Pre-hash all missile names
function WindWall:InitializeMissileHashes()
    for _, spell in ipairs(self.DangerousSpells) do
        local hash = Game.fnvhash(spell[3])
        self.MissileHashes[hash] = {
            champion = spell[1],
            spellName = spell[2],
            missileName = spell[3],
            danger = spell[4],
            isCC = spell[5],
            isUltimate = spell[6],
            speed = spell[7],
            width = spell[8]
        }
    end
end

--[[
    =====================================
    AUTO BLOCK SYSTEM
    =====================================
]]

-- Main auto block update
function WindWall:AutoBlock()
    if not Champions.W:IsReady() then return end
    if self.Yasuo.State.WindWallActive then return end

    -- Process tracked missiles
    local dangerousMissile = self:GetMostDangerousMissile()

    if dangerousMissile then
        self:BlockMissile(dangerousMissile)
    end
end

-- Get the most dangerous missile that should be blocked
function WindWall:GetMostDangerousMissile()
    local bestMissile = nil
    local bestScore = 0

    for networkId, missileData in pairs(self.TrackedMissiles) do
        local missile = missileData.object

        if missile and missile.isValid then
            -- Check if missile will hit us or ally
            local willHitUs = self:WillMissileHit(missile, Player.position)
            local willHitAlly = false
            local hitAlly = nil

            if self.Menu:IsEnabled("windwall", "blockForAllies") then
                willHitAlly, hitAlly = self:WillMissileHitAlly(missile)
            end

            if willHitUs or willHitAlly then
                local score = self:CalculateMissileScore(missileData, willHitUs, willHitAlly)

                if score > bestScore then
                    bestScore = score
                    bestMissile = {
                        object = missile,
                        data = missileData,
                        hitUs = willHitUs,
                        hitAlly = hitAlly
                    }
                end
            end
        else
            -- Clean up invalid missiles
            self.TrackedMissiles[networkId] = nil
        end
    end

    return bestMissile
end

-- Calculate missile danger score
function WindWall:CalculateMissileScore(missileData, willHitUs, willHitAlly)
    local score = 0

    -- Base danger level
    local spellInfo = missileData.spellInfo
    if spellInfo then
        score = spellInfo.danger * 100

        -- Bonus for ultimates
        if spellInfo.isUltimate and self.Menu:IsEnabled("windwall", "blockUltimate") then
            score = score + 300
        end

        -- Bonus for CC
        if spellInfo.isCC and self.Menu:IsEnabled("windwall", "blockCC") then
            score = score + 200
        end
    else
        score = 300 -- Unknown missile, assume moderate danger
    end

    -- Higher priority if hitting us vs ally
    if willHitUs then
        score = score + 100
    end

    -- Lower priority if we're at full HP
    if Player.health / Player.maxHealth > 0.8 then
        score = score - 50
    end

    -- Higher priority if we're low HP
    if Player.health / Player.maxHealth < 0.3 then
        score = score + 200
    end

    return score
end

-- Block a missile with Wind Wall
function WindWall:BlockMissile(missileData)
    local missile = missileData.object
    if not missile or not missile.isValid then return end

    -- Calculate wall position and angle
    local wallPos, wallAngle = self:CalculateWallPlacement(missile, missileData)

    if wallPos then
        -- Reaction time delay (0 = instant)
        local reactionTime = self.Menu:GetValue("windwall", "reactionTime") or 0
        if reactionTime > 0 then
            -- In real implementation, you'd delay this
            -- For now, we block instantly
        end

        Champions.W:Cast(wallPos)

        -- Track blocked spell
        self.BlockedSpells[missile.networkId] = Game.time + 5
    end
end

-- Calculate optimal wall placement
function WindWall:CalculateWallPlacement(missile, missileData)
    local missilePos = missile.position
    local missileDir = missile.direction or (missile.endPosition - missile.startPosition):Normalized()

    if self.Menu:IsEnabled("windwall", "smartAngle") then
        -- Smart angle: place wall perpendicular to missile path
        local playerToMissile = (missilePos - Player.position):Normalized()

        -- Wall should be between us and the missile
        local wallDistance = math.min(200, Player.position:Distance(missilePos) - 50)
        local wallPos = Player.position + playerToMissile * wallDistance

        return wallPos, nil
    else
        -- Simple: place wall in front of us towards missile
        local direction = (missilePos - Player.position):Normalized()
        local wallPos = Player.position + direction * 150

        return wallPos, nil
    end
end

--[[
    =====================================
    MISSILE TRACKING
    =====================================
]]

-- Check if missile will hit position
function WindWall:WillMissileHit(missile, position)
    if not missile or not missile.isValid then return false end

    local missilePos = missile.position
    local missileEnd = missile.endPosition or (missilePos + missile.direction * 3000)
    local missileStart = missile.startPosition or missilePos

    -- Get missile width
    local width = 60 -- Default
    local hash = self:GetMissileHash(missile)
    if hash and self.MissileHashes[hash] then
        width = self.MissileHashes[hash].width
    end

    -- Distance from position to missile path
    local dist = self.Utilities:GetDistanceToLine(position, missileStart, missileEnd)

    -- Add player hitbox
    local hitbox = 65

    return dist <= (width + hitbox)
end

-- Check if missile will hit any ally
function WindWall:WillMissileHitAlly(missile)
    local allyRange = self.Menu:GetValue("windwall", "allyBlockRange") or 400
    local allies = ObjectManager:GetAllyHeroes()

    for _, ally in ipairs(allies) do
        if ally and ally.isValid and not ally.isDead and not ally.isMe then
            if Player.position:Distance(ally.position) <= allyRange then
                if self:WillMissileHit(missile, ally.position) then
                    return true, ally
                end
            end
        end
    end

    return false, nil
end

-- Get missile hash
function WindWall:GetMissileHash(missile)
    if missile.name then
        return Game.fnvhash(missile.name)
    end
    return nil
end

-- Missile created callback
function WindWall:OnMissileCreate(object)
    if not object or not object.isValid then return end

    -- Check if it's a missile we care about
    local hash = self:GetMissileHash(object)
    local spellInfo = hash and self.MissileHashes[hash] or nil

    -- Even track unknown missiles if they're enemy projectiles
    if object.isEnemy or (object.isMissile and not object.isAlly) then
        -- Check if source is enemy
        local caster = object.owner or object.caster
        if caster and caster.isEnemy then

            self.TrackedMissiles[object.networkId] = {
                object = object,
                createTime = Game.time,
                spellInfo = spellInfo,
                startPosition = object.position:Clone(),
                endPosition = object.endPosition and object.endPosition:Clone() or nil,
                direction = object.direction and object.direction:Clone() or nil
            }
        end
    end
end

-- Missile destroyed callback
function WindWall:OnMissileDestroy(object)
    if object then
        self.TrackedMissiles[object.networkId] = nil
    end
end

-- Enemy spell cast callback
function WindWall:OnEnemySpell(unit, spell)
    -- Pre-track spells before missile appears (faster reaction)
    if not unit or not spell then return end

    -- Check if we want to block this spell
    for _, spellData in ipairs(self.DangerousSpells) do
        if unit.charName == spellData[1] and spell.name:find(spellData[2]) then
            -- Check menu settings
            local key = string.format("block_%s_%s", spellData[1], spellData[3])
            if self.Menu:IsEnabled("windwall", key) then
                -- Pre-emptively check if we should block
                self:PreBlockCheck(unit, spell, spellData)
            end
            break
        end
    end
end

-- Pre-block check (before missile spawns)
function WindWall:PreBlockCheck(unit, spell, spellData)
    if not Champions.W:IsReady() then return end

    -- Check if spell is aimed at us
    local spellEnd = spell.endPosition or (unit.position + (spell.direction or Vector3.new(0,0,0)) * 2000)
    local distToPath = self.Utilities:GetDistanceToLine(Player.position, unit.position, spellEnd)

    local width = spellData[8] or 60
    if distToPath <= width + 100 then -- 100 = margin for safety
        -- This spell is heading our way
        -- The missile create callback will handle the actual blocking
        -- But we can prepare here
    end
end

--[[
    =====================================
    UTILITY FUNCTIONS
    =====================================
]]

-- Get all tracked missiles
function WindWall:GetTrackedMissiles()
    return self.TrackedMissiles
end

-- Check if wind wall is currently active
function WindWall:IsActive()
    return self.Yasuo.State.WindWallActive
end

-- Get wind wall position and duration
function WindWall:GetWallInfo()
    if self.Yasuo.State.WindWallActive then
        return {
            position = self.Yasuo.State.WindWallPosition,
            endTime = self.Yasuo.State.WindWallEndTime,
            remaining = self.Yasuo.State.WindWallEndTime - Game.time
        }
    end
    return nil
end

-- Check if a position is behind our wind wall
function WindWall:IsBlockedByWall(missilePos, missileEnd)
    if not self:IsActive() then return false end

    local wallInfo = self:GetWallInfo()
    if not wallInfo then return false end

    -- Check if missile path intersects wall
    local wLevel = Player:GetSpell(SpellSlot.W).level
    local wallWidth = self.Yasuo.SpellData.W.WallWidth[wLevel] or 300

    -- Simplified check: is missile path crossing the wall line?
    local wallPos = wallInfo.position
    local wallLeft = Vector3.new(wallPos.x - wallWidth/2, wallPos.y, wallPos.z)
    local wallRight = Vector3.new(wallPos.x + wallWidth/2, wallPos.y, wallPos.z)

    return self.Utilities:LinesIntersect(missilePos, missileEnd, wallLeft, wallRight)
end

return WindWall
