# Movement Position Placement Expert Script
## Comprehensive Implementation Plan

### Overview
A sophisticated positioning and movement system that automatically calculates optimal positions based on threat analysis, team composition, objectives, and game state. This script acts as an "autopilot" for positioning - the user focuses on abilities while the script handles where to stand.

---

## Module Architecture

### 1. `module.lua` - Core System
**Purpose**: Main initialization and coordination

**Components**:
- Module loader and dependency injection
- Callback registration (OnUpdate, OnDraw, OnProcessSpell, etc.)
- Global state management
- Performance monitoring and throttling

---

### 2. `menu.lua` - Configuration System
**Purpose**: User preferences and toggles

**Sections**:
- **General Settings**
  - Enable/Disable positioning assist
  - Aggression level slider (1-10)
  - Risk tolerance (Safe/Balanced/Aggressive)

- **Kiting Settings**
  - Kite towards cursor / away from threats
  - Attack move click integration
  - Minimum orb distance

- **Dodge Settings**
  - Auto-dodge skillshots
  - Dodge priority (damage vs CC)
  - Humanizer delay (0-100ms)

- **Teamfight Settings**
  - Role-based positioning (ADC backline, Assassin flank, etc.)
  - Focus target priority
  - Peel awareness

- **Zone Control**
  - Objective positioning (Dragon, Baron)
  - Tower safety margins
  - Bush control preferences

---

### 3. `threat_analyzer.lua` - Danger Assessment
**Purpose**: Real-time threat calculation for all enemies

**Features**:
```
ThreatData = {
    champion: AIHeroClient,
    threatLevel: number (0-100),

    -- Damage threats
    burstDamage: number,
    dpsDamage: number,
    canKillUs: boolean,

    -- CC threats
    ccAbilities: table,
    ccCooldowns: table,
    ccRanges: table,

    -- Mobility threats
    gapClosers: table,
    gapCloserCooldowns: table,
    effectiveRange: number,

    -- Current state
    isFocusingUs: boolean,
    isInRange: boolean,
    timeToReach: number
}
```

**Calculations**:
- Burst damage potential (all abilities + ignite)
- DPS over 3 seconds
- CC chain duration
- Gap closer availability
- Current target assessment
- Cooldown tracking for key abilities

---

### 4. `position_calculator.lua` - Optimal Position Finding
**Purpose**: Calculate the best position to move to

**Algorithm**: Weighted Position Scoring
```
For each candidate position in search grid:
    score = 0

    -- Safety scoring
    score += distanceFromThreats * safetyWeight
    score -= turretDanger * turretWeight
    score -= skillshotIntersections * dodgeWeight

    -- Offensive scoring
    score += canHitTarget * offenseWeight
    score += optimalRange * dpsWeight

    -- Utility scoring
    score += terrainAdvantage * terrainWeight
    score += teamProximity * teamWeight
    score -= pathingComplexity * efficiencyWeight

    return highestScoringPosition
```

**Search Methods**:
1. **Grid Search**: 360° around player, variable radius
2. **Weighted Samples**: More samples in promising directions
3. **Path Validation**: Ensure position is reachable
4. **Collision Check**: Avoid walls and impassable terrain

---

### 5. `skillshot_dodge.lua` - Evasion System
**Purpose**: Detect and dodge incoming skillshots

**Detection**:
- OnProcessSpell callback for instant detection
- Missile tracking for projectile updates
- Prediction for delayed/zoning abilities

**Skillshot Database** (200+ spells):
```
SkillshotData = {
    name: string,
    type: "line" | "circle" | "cone" | "arc",
    speed: number,
    width: number,
    range: number,
    delay: number,
    dangerLevel: 1-5,
    ccType: string | nil,
    canDodge: boolean,
    dodgePriority: number
}
```

**Dodge Logic**:
1. Calculate time until impact
2. Find perpendicular escape routes
3. Score each escape by safety
4. Execute shortest safe path
5. Resume optimal positioning after dodge

**Special Cases**:
- Multi-skillshot scenarios (dodge both)
- Undodgeable zones (stay out)
- Bait dodges (don't dodge if safe)

---

### 6. `kiting_engine.lua` - Orb Walking Optimization
**Purpose**: Perfect attack-move patterns

**Features**:
- **Attack Speed Sync**: Move only during attack cooldown
- **Target Stickiness**: Maintain DPS uptime
- **Directional Kiting**:
  - Away from melee threats
  - Towards cursor for chase
  - Sideways for skillshot dodge

**Kite Modes**:
1. **Backpedal**: Straight away from threat
2. **Sidestep**: Perpendicular movement
3. **Orbiting**: Circle around target
4. **Chase**: Forward kiting for kills

**Integration**:
- Works with Orbwalker module
- Overrides movement between attacks
- Respects attack wind-up

---

### 7. `teamfight_positioning.lua` - Role-Based Logic
**Purpose**: Optimal teamfight positioning by role

**Role Detection** (auto or manual):
- ADC / Marksman
- Mage / Artillery
- Assassin / Diver
- Bruiser / Fighter
- Tank / Engager
- Support / Enchanter

**Position Strategies**:

| Role | Position | Priority |
|------|----------|----------|
| ADC | Max range backline | Safety > DPS |
| Mage | Behind frontline | Ability range > Safety |
| Assassin | Flank / Behind | Target access > Safety |
| Bruiser | Frontline edge | Balance |
| Tank | Frontline | Engage angle > Safety |
| Support | Near carry | Peel > Own safety |

**Dynamic Adjustments**:
- Move forward when winning
- Retreat when losing
- Collapse on picks
- Spread for AOE

---

### 8. `zone_control.lua` - Strategic Positioning
**Purpose**: Macro-level positioning decisions

**Zones**:
```
Zone Types:
- SAFE: Behind tower, in base
- NEUTRAL: River, jungle paths
- CONTESTED: Objectives, mid-lane
- DANGER: Enemy territory
- OBJECTIVE: Dragon/Baron pit
```

**Objective Positioning**:
- **Dragon/Baron**: Optimal smite position, escape route
- **Tower Siege**: Max range, dodge angle
- **Tower Defense**: Under tower safe spot

**Vision Awareness**:
- Stay near wards for safety
- Avoid face-checking
- Position for ward placement

---

### 9. `path_optimizer.lua` - Movement Efficiency
**Purpose**: Smooth and efficient pathing

**Features**:
- **Click Smoothing**: No jittery movements
- **Path Prediction**: Pre-calculate next position
- **Obstacle Avoidance**: Navigate around minions
- **Wall Hugging**: Use terrain for safety

**Anti-Prediction**:
- Slight randomization
- Variable movement patterns
- Humanized delays

---

### 10. `drawings.lua` - Visualization
**Purpose**: Visual feedback for positioning

**Displays**:
- Threat zones (red gradient)
- Safe zones (green gradient)
- Optimal position marker
- Skillshot trajectories
- Danger indicators on enemies
- Movement path preview
- Role position guides

---

## Data Structures

### Position Candidate
```lua
PositionCandidate = {
    position: Vector3,
    score: number,

    -- Component scores
    safetyScore: number,
    offenseScore: number,
    mobilityScore: number,

    -- Validation
    isWalkable: boolean,
    isReachable: boolean,
    pathLength: number,
    timeToReach: number,

    -- Threats at position
    threatsInRange: table,
    skillshotsHitting: table,
    turretAggro: boolean
}
```

### Skillshot Instance
```lua
ActiveSkillshot = {
    source: AIHeroClient,
    spellData: SkillshotData,

    startPosition: Vector3,
    endPosition: Vector3,
    direction: Vector3,

    startTime: number,
    impactTime: number,

    polygon: Polygon,
    willHitUs: boolean,
    dodgeDirections: table
}
```

---

## Performance Considerations

### Throttling
- Full calculation: Every 50ms
- Threat update: Every 100ms
- Skillshot check: Every frame (critical)
- Drawing: Every frame (optional)

### Caching
- Enemy ability cooldowns
- Path calculations
- Threat scores
- Position scores

### Optimization
- Spatial partitioning for collision
- Early exit conditions
- Lazy evaluation
- Object pooling

---

## Implementation Order

### Phase 1: Core Systems
1. `module.lua` - Basic structure
2. `menu.lua` - Configuration
3. `utilities.lua` - Helper functions
4. `threat_analyzer.lua` - Basic threat scoring

### Phase 2: Movement
5. `position_calculator.lua` - Grid search algorithm
6. `path_optimizer.lua` - Smooth movement
7. `kiting_engine.lua` - Attack-move integration

### Phase 3: Evasion
8. `skillshot_dodge.lua` - Detection system
9. `skillshot_database.lua` - 200+ spells
10. Dodge execution logic

### Phase 4: Advanced
11. `teamfight_positioning.lua` - Role logic
12. `zone_control.lua` - Macro positioning
13. `drawings.lua` - Visualization

### Phase 5: Polish
14. Humanizer and anti-detection
15. Performance optimization
16. Edge case handling

---

## File Summary

| File | Lines (Est.) | Purpose |
|------|--------------|---------|
| module.lua | 300 | Core initialization |
| menu.lua | 400 | Configuration UI |
| threat_analyzer.lua | 500 | Danger assessment |
| position_calculator.lua | 600 | Position scoring |
| skillshot_dodge.lua | 800 | Evasion system |
| skillshot_database.lua | 1000 | Spell data |
| kiting_engine.lua | 400 | Orbwalk optimization |
| teamfight_positioning.lua | 500 | Role-based logic |
| zone_control.lua | 400 | Strategic zones |
| path_optimizer.lua | 300 | Movement smoothing |
| utilities.lua | 300 | Helper functions |
| drawings.lua | 500 | Visualization |

**Total Estimated: ~6,000 lines**

---

## Key Algorithms

### 1. Threat Score Calculation
```
threatScore = (burstDamage / ourHealth) * 40
            + (ccDuration * 10)
            + (gapCloserAvailable ? 20 : 0)
            + (isFocusingUs ? 15 : 0)
            + (distanceFactor * 15)
```

### 2. Position Score Calculation
```
positionScore = safetyScore * (1 + riskAversion)
              + offenseScore * aggressionLevel
              + mobilityScore * 0.5
              - pathComplexity * 0.3
```

### 3. Dodge Direction Selection
```
for each perpendicular direction:
    if direction leads to safety:
        if direction doesn't hit other skillshots:
            if path is walkable:
                candidates.add(direction)

return shortest safe candidate
```

---

## Questions for User Before Implementation

1. **Target Role**: Should this be universal or champion-specific?
2. **Orbwalker Integration**: Replace or supplement existing orbwalker?
3. **Aggressiveness Default**: Conservative (safe) or balanced?
4. **Performance Target**: Max FPS impact acceptable?
5. **Humanization Level**: How much randomization for natural movement?

---

## Ready for Implementation?

This plan covers a comprehensive movement and positioning system. Once approved, I'll implement each module following this architecture.

Reply with:
- "approve" to start implementation
- Specific feedback to adjust the plan
- Questions about any component
