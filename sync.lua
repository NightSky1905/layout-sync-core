-- Boss Hopper & Auto V4 (English) — WindUI (Mellowsi theme)
-- Clean, modular, auto-saved config, zero-jitter Heartbeat flight, safe Fast Attack

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local VirtualUser = game:GetService("VirtualUser")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local CONFIG_FILE = "boss_hopper_settings.json"
local VISITED_FILE = "boss_hopper_visited.json"
local VISITED_MAX_ITEMS = 50

-- Single-instance lock (prevents duplicate UI/loops on concurrent auto-execute or re-execute)
local RUN_ID = HttpService:GenerateGUID(false)
local function isCurrentRun()
    return typeof(getgenv) ~= "function" or getgenv()._BossHopperRunId == RUN_ID
end
local function getOwnedGuiRoots()
    local okHui, hui = pcall(gethui)
    return (okHui and hui) and { hui, CoreGui } or { CoreGui }
end
local function destroyDuplicateGuis()
    for _, root in ipairs(getOwnedGuiRoots()) do
        for _, ch in ipairs(root:GetChildren()) do
            if ch:IsA("ScreenGui") and (
                ch.Name == "BossHopperGui"
                or ch.Name == "BossHopperToggleGui"
                or ch.Name == "Obsidian"
                or ch:GetAttribute("BossHopperOwned") == true
            ) then
                pcall(function() ch:Destroy() end)
            end
        end
    end
end
if typeof(getgenv) == "function" then
    local env = getgenv()
    env._BossHopperRunId = RUN_ID
    if typeof(env._BossHopperCleanup) == "function" then
        pcall(env._BossHopperCleanup)
        env._BossHopperCleanup = nil
    end
end
destroyDuplicateGuis()

local function normalizeTeamName(v)
    if type(v) ~= "string" then return nil end
    local l = string.lower(v:match("^%s*(.-)%s*$"))
    if l == "pirates" or l == "pirate" then return "Pirates" end
    if l == "marines" or l == "marine" then return "Marines" end
    return nil
end

local function getExternalConfig()
    if typeof(getgenv) ~= "function" then return nil end
    local env = getgenv()
    local ext = {}
    local hasAny = false

    local function mergeFrom(tbl)
        if type(tbl) ~= "table" then return end
        for k, v in pairs(tbl) do
            ext[k] = v
            hasAny = true
        end
    end

    if type(env.Team) == "string" then
        ext.Team = env.Team
        hasAny = true
    end
    mergeFrom(env.Config)
    mergeFrom(env.BossHopperConfig)

    return hasAny and ext or nil
end

-- Early auto-select team before waiting for world objects
do
    local teamToJoin = "Pirates"
    if typeof(isfile) == "function" and typeof(readfile) == "function" then
        local okE, exists = pcall(isfile, CONFIG_FILE)
        if okE and exists then
            local okR, raw = pcall(readfile, CONFIG_FILE)
            if okR and type(raw) == "string" and raw ~= "" then
                local okD, dec = pcall(function() return HttpService:JSONDecode(raw) end)
                if okD and type(dec) == "table" then
                    if dec.AutoSelectTeam == false then
                        teamToJoin = nil
                    else
                        local savedTeam = normalizeTeamName(dec.PreferredTeam or dec.Team)
                        if savedTeam then teamToJoin = savedTeam end
                    end
                end
            end
        end
    end
    local extCfg = getExternalConfig()
    if extCfg then
        if extCfg.AutoSelectTeam == false then
            teamToJoin = nil
        else
            local extTeam = normalizeTeamName(extCfg.Team or extCfg.PreferredTeam)
            if extTeam then teamToJoin = extTeam end
        end
    end
    if teamToJoin and not LocalPlayer.Team then
        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local minimal = pg and pg:FindFirstChild("Main (minimal)")
        local tBtn = minimal
            and minimal:FindFirstChild("ChooseTeam")
            and minimal.ChooseTeam:FindFirstChild("Container")
            and minimal.ChooseTeam.Container:FindFirstChild(teamToJoin)
            and minimal.ChooseTeam.Container[teamToJoin]:FindFirstChild("Frame")
            and minimal.ChooseTeam.Container[teamToJoin].Frame:FindFirstChild("TextButton")
        if tBtn and typeof(firesignal) == "function" then
            pcall(firesignal, tBtn.Activated)
            pcall(firesignal, tBtn.MouseButton1Click)
        end
        local commF = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("CommF_")
        if commF then
            pcall(function() commF:InvokeServer("SetTeam", teamToJoin) end)
            pcall(function() commF:InvokeServer("SetTeam2", teamToJoin) end)
        end
    end
end

-- Wait briefly for Workspace.Enemies when auto-executing into a new server
do
    local t0 = os.clock()
    while not Workspace:FindFirstChild("Enemies") and (os.clock() - t0) < 15 do
        if not isCurrentRun() then return end
        task.wait(0.25)
    end
end
if not isCurrentRun() then return end

-- Load WindUI (MIT License — https://github.com/Footagesus/WindUI)
local WindUI
do
    local urls = {
        "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua",
        "https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
    }
    local src
    for _, url in ipairs(urls) do
        local ok, res = pcall(function() return game:HttpGetAsync(url) end)
        if not isCurrentRun() then return end
        if not ok or type(res) ~= "string" or res == "" then
            ok, res = pcall(function() return game:HttpGet(url) end)
            if not isCurrentRun() then return end
        end
        if ok and type(res) == "string" and res ~= "" then
            src = res
            break
        end
    end
    if not isCurrentRun() or not src then return end
    WindUI = loadstring(src)()
end
if not isCurrentRun() or not WindUI then return end

local WINDUI_THEMES = {
    "Mellowsi", "Dark", "Light", "Rose", "Plant", "Red", "Indigo",
    "Sky", "Violet", "Amber", "Emerald", "Midnight", "Crimson",
    "MonokaiPro", "CottonCandy", "Rainbow",
}
local WINDUI_THEME_SET = {}
for _, tn in ipairs(WINDUI_THEMES) do WINDUI_THEME_SET[tn] = true end

local function notify(title, content, duration)
    pcall(function()
        WindUI:Notify({
            Title = tostring(title or ""),
            Content = tostring(content or ""),
            Duration = duration or 4,
        })
    end)
end

local function setParaText(p, txt)
    if not p then return end
    local s = tostring(txt or "")
    pcall(function()
        if typeof(p.SetDesc) == "function" then
            p:SetDesc(s)
        elseif p.ParagraphFrame and typeof(p.ParagraphFrame.SetDesc) == "function" then
            p.ParagraphFrame:SetDesc(s)
        end
    end)
end

local function setToggleVal(t, v)
    if not t then return end
    pcall(function()
        if typeof(t.Set) == "function" then
            t:Set(v, false)
        elseif typeof(t.SetValue) == "function" then
            t:SetValue(v)
        end
    end)
end

local function setSliderVal(s, v)
    if not s then return end
    pcall(function()
        if typeof(s.Set) == "function" then
            s:Set(v)
        elseif typeof(s.SetValue) == "function" then
            s:SetValue(v)
        end
    end)
end

-- ============================================================================
-- CONSTANTS & SETTINGS
-- ============================================================================

local BOSS_LIST = {
    "Full Moon",
    "Mirage Island",
    "Kitsune Island",
    "Prehistoric Island",
    "Frozen Dimension",
    "rip_indra True Form",
    "Dough King",
    "Darkbeard",
    "Cursed Captain",
    "Tyrant of the Skies",
    "Cake Prince",
    "Cake Queen",
    "Elite Hunter",
    "Soul Reaper",
    "Longma",
    "Leviathan",
    "Terror Shark",
}

local BOSS_NAME_ALIASES = {
    ["Fullmoon"] = "Full Moon",
    ["Mirage"] = "Mirage Island",
    ["Rip_indra"] = "rip_indra True Form",
    ["Tyrant Of the Sky"] = "Tyrant of the Skies",
    ["Tyrant of the Sky"] = "Tyrant of the Skies",
    ["Terrorshark"] = "Terror Shark",
}

local BOSS_NAME_PATTERNS = {
    ["rip_indra True Form"] = { "rip_indra true form", "rip_indra" },
    ["Dough King"] = { "dough king" },
    ["Darkbeard"] = { "darkbeard" },
    ["Cursed Captain"] = { "cursed captain" },
    ["Tyrant of the Skies"] = { "tyrant of the skies", "tyrant of the sky" },
    ["Cake Prince"] = { "cake prince" },
    ["Cake Queen"] = { "cake queen" },
    ["Elite Hunter"] = { "diablo", "deandre", "urban" },
    ["Soul Reaper"] = { "soul reaper" },
    ["Longma"] = { "longma" },
    ["Terror Shark"] = { "terrorshark", "terror shark" },
}

local FULL_MOON_TEXTURE_ID = "9709149431"

local SEA3_PORTALS = {
    { name = "Castle", pos = Vector3.new(-5085.24, 314.55, -3156.2) },
    { name = "Mansion", pos = Vector3.new(-12463.6, 374.91, -7550.23) },
    { name = "Hydra", pos = Vector3.new(5661.53, 1013.36, -334.96) },
    { name = "Tiki", pos = Vector3.new(-16218, 9, 445) },
}

local MIRROR_PORTAL_POS = Vector3.new(-2151.8, 149.3, -12404.9)
local MIRROR_PORTAL_ALT = Vector3.new(-2168, 84, -12397)

local TEMPLE_ENTRANCE_POS = Vector3.new(28283, 14897, 105)
local TEMPLE_INSIDE_POS = Vector3.new(28610, 14897, 106)
local GREAT_TREE_POS = Vector3.new(2956, 2282, -7216)
local LEVER_POS = Vector3.new(28575, 14937, 72)
local CLOCK_POS = Vector3.new(29552, 15069, -86)
local ANCIENT_ONE_POS = Vector3.new(28982, 14888, -120)

local RACE_DOORS = {
    Fishman = Vector3.new(28224.057, 14889.427, -210.587),
    Human = Vector3.new(29237.295, 14889.427, -206.95),
    Cyborg = Vector3.new(28492, 14901, -426),
    Skypiea = Vector3.new(28967.408, 14918.075, 234.312),
    Ghoul = Vector3.new(28672.721, 14889.128, 454.596),
    Mink = Vector3.new(29020.66, 14889.427, -379.268),
}

local DEFAULT_HOP_API_URL = "http://163.61.183.164:8080"

local STATS_LIST = { "Melee", "Defense", "Sword", "Gun", "Demon Fruit" }

local DEFAULT_SETTINGS = {
    SelectedBosses = { ["Dough King"] = true },
    AutoHop = false,
    HopApiUrl = DEFAULT_HOP_API_URL,
    HopKey = "",
    ApiPollInterval = 5.0,
    MaxPlayers = 11,
    FilterSameSea = true,
    ScanInterval = 0.5,
    ClickCooldown = 3.5,
    FullServerCooldown = 2.0,
    OldServerWaitSeconds = 25,
    VisitedExpireMinutes = 10,
    AutoDismissError = true,
    DismissInterval = 0.25,
    StopWhenBossFound = true,
    FullMoonHoldStart = 15,
    InitialCheckDelay = 3.0,
    AfterBossGoneDelay = 2.0,
    AutoFarmBoss = true,
    AutoRaceV3V4Boss = true,
    WeaponType = "Melee",
    FastAttackMode = "Smooth",
    TweenSpeed = 240,
    HoverHeight = 20,
    AttackDelay = 0.09,
    AutoStats = false,
    AutoStatsTargets = { ["Melee"] = true, ["Defense"] = true },
    AutoStatsStep = 3,
    AutoPullLever = false,
    AutoTeleportMirage = false,
    MirageEsp = false,
    AutoFinishTrial = false,
    AutoChooseGear = false,
    AutoTrainGear = false,
    AutoActivateRace = false,
    AutoSelectTeam = true,
    PreferredTeam = "Pirates",
    Theme = "Mellowsi",
}

local function deepCopy(t)
    local out = {}
    for k, v in pairs(t) do
        out[k] = type(v) == "table" and deepCopy(v) or v
    end
    return out
end

local function loadSettings()
    local cfg = deepCopy(DEFAULT_SETTINGS)
    if typeof(isfile) == "function" and typeof(readfile) == "function" then
        local okE, exists = pcall(isfile, CONFIG_FILE)
        if okE and exists then
            local okR, raw = pcall(readfile, CONFIG_FILE)
            if okR and type(raw) == "string" and raw ~= "" then
                local okD, dec = pcall(function() return HttpService:JSONDecode(raw) end)
                if okD and type(dec) == "table" then
                    for k, v in pairs(dec) do
                        if (k == "SelectedBosses" or k == "AutoStatsTargets") and type(v) == "table" then
                            cfg[k] = {}
                            for bk, bv in pairs(v) do
                                cfg[k][bk] = bv == true
                            end
                        elseif cfg[k] ~= nil then
                            cfg[k] = v
                        end
                    end
                end
            end
        end
    end
    -- Apply external loader config (getgenv().Config / getgenv().BossHopperConfig / getgenv().Team)
    local extCfg = getExternalConfig()
    if extCfg then
        local extTeam = normalizeTeamName(extCfg.Team or extCfg.PreferredTeam)
        if extTeam then cfg.PreferredTeam = extTeam end
        local extKey = extCfg.HopKey or extCfg.HOP_KEY or extCfg.Key
        if type(extKey) == "string" and extKey ~= "" then cfg.HopKey = extKey end
        for k, v in pairs(extCfg) do
            if k == "Team" or k == "PreferredTeam" or k == "HopKey" or k == "HOP_KEY" or k == "Key" then
                -- handled above
            elseif (k == "SelectedBosses" or k == "AutoStatsTargets") and type(v) == "table" then
                cfg[k] = {}
                for bk, bv in pairs(v) do
                    cfg[k][bk] = bv == true
                end
            elseif cfg[k] ~= nil then
                cfg[k] = v
            end
        end
    end

    -- Migrate old Dynex target aliases cleanly to Lucious Hub names
    local migrated = {}
    for bk, bv in pairs(cfg.SelectedBosses or {}) do
        if bv then
            local canonical = BOSS_NAME_ALIASES[bk] or bk
            migrated[canonical] = true
        end
    end
    cfg.SelectedBosses = migrated

    if type(cfg.HopApiUrl) ~= "string" or cfg.HopApiUrl:match("^%s*$") then
        cfg.HopApiUrl = DEFAULT_HOP_API_URL
    end

    -- Migrate old Fluent Renewed theme names to WindUI Mellowsi
    if not WINDUI_THEME_SET[cfg.Theme] then
        cfg.Theme = "Mellowsi"
    end

    -- Migrate old Vietnamese mode names cleanly
    if cfg.FastAttackMode == "Siêu mượt" then cfg.FastAttackMode = "Smooth"
    elseif cfg.FastAttackMode == "Cân bằng" then cfg.FastAttackMode = "Balanced"
    elseif cfg.FastAttackMode == "Tối đa" then cfg.FastAttackMode = "Max" end
    return cfg
end

local Settings = loadSettings()
local initializing = true

local function saveSettings()
    if initializing or typeof(writefile) ~= "function" then return end
    local ok, enc = pcall(function() return HttpService:JSONEncode(Settings) end)
    if ok and enc then pcall(writefile, CONFIG_FILE, enc) end
end

-- Visited server cache (JobId) with auto-expiry for boss respawns
local function getVisitedMaxAge()
    return math.max(60, (tonumber(Settings.VisitedExpireMinutes) or 10) * 60)
end

local function loadVisited()
    local list = {}
    if typeof(isfile) == "function" and typeof(readfile) == "function" then
        local okE, exists = pcall(isfile, VISITED_FILE)
        if okE and exists then
            local okR, raw = pcall(readfile, VISITED_FILE)
            if okR and type(raw) == "string" and raw ~= "" then
                local okD, dec = pcall(function() return HttpService:JSONDecode(raw) end)
                if okD and type(dec) == "table" then
                    local now = os.time()
                    local maxAge = getVisitedMaxAge()
                    for jid, ts in pairs(dec) do
                        if type(jid) == "string" and type(ts) == "number" and (now - ts) < maxAge then
                            list[jid] = ts
                        end
                    end
                end
            end
        end
    end
    return list
end

local visitedServers = loadVisited()

local function saveVisited()
    if typeof(writefile) ~= "function" then return end
    local ok, enc = pcall(function() return HttpService:JSONEncode(visitedServers) end)
    if ok and enc then pcall(writefile, VISITED_FILE, enc) end
end

local function pruneVisited(writeIfChanged)
    local now = os.time()
    local maxAge = getVisitedMaxAge()
    local changed = false
    local arr = {}
    for jid, ts in pairs(visitedServers) do
        if type(jid) ~= "string" or type(ts) ~= "number" or (now - ts) >= maxAge then
            visitedServers[jid] = nil
            changed = true
        else
            table.insert(arr, { id = jid, ts = ts })
        end
    end
    if #arr > VISITED_MAX_ITEMS then
        table.sort(arr, function(a, b) return a.ts > b.ts end)
        local trimmed = {}
        for i = 1, VISITED_MAX_ITEMS do trimmed[arr[i].id] = arr[i].ts end
        visitedServers = trimmed
        changed = true
    end
    if changed and writeIfChanged then
        saveVisited()
    end
    return changed
end

local function isServerVisited(jid)
    pruneVisited(false)
    local ts = (type(jid) == "string" and jid ~= "") and visitedServers[jid] or nil
    return ts ~= nil and (os.time() - ts) < getVisitedMaxAge()
end

local function markServerVisited(jid)
    if type(jid) ~= "string" or jid == "" then return end
    visitedServers[jid] = os.time()
    pruneVisited(false)
    saveVisited()
end

-- Clean expired entries on startup immediately using the loaded TTL
pruneVisited(true)

-- ============================================================================
-- RUNTIME STATE
-- ============================================================================

local STATE = {
    Running = true,
    StartTime = os.clock(),
    TeleportFailedMsg = nil,
    LastDismissTime = 0,
    DismissCount = 0,
    LastHopText = "None",
    ApiData = {},
    ApiStatusText = "Waiting for API...",
    LastApiFetch = 0,
    LastTeleportedJobId = nil,
    FailedJobs = {},
    LastFoundNotifyKey = "",
    WasHoldingBoss = false,
    BossGoneAt = nil,
    InOldServer = isServerVisited(game.JobId),
    OldServerRefCount = nil,
    OldServerSince = os.clock(),
    OldServerNotified = false,
    LastPruneTime = os.clock(),
}

local CombatState = {
    Target = nil,
    TargetKey = nil,
    Flying = false,
    AllowTouch = false,
    MoveTarget = nil,
    MoveSpeed = 240,
    SteppedConn = nil,
    HeartbeatConn = nil,
    LastBusoCheck = 0,
    LastPortalTry = 0,
    LastActivate = 0,
    LastAttackErr = 0,
    LastUiStatus = "",
    LastUiUpdate = 0,
    Status = "Idle",
}

local LeverState = {
    Status = "Off",
    DebugText = "🔴 Checking...",
    Active = false,
    LastLookMoon = 0,
    LastStepTime = 0,
    LastPortalUse = nil,
    HadMirage = false,
    MirageGoneAt = nil,
    DespawnHopTriggered = false,
    NotifiedGear = false,
    NotifiedPullSuccess = false,
}

local V4State = {
    Status = "Idle",
    Active = false,
    LastClockTry = 0,
    LastBuyTry = 0,
    LastAwakenTry = 0,
}

local EspState = {
    MiragePart = nil, MirageLabel = nil,
    GearPart = nil, GearLabel = nil,
}

-- ============================================================================
-- HELPERS
-- ============================================================================

local function normalize(str)
    if type(str) ~= "string" then return "" end
    return string.lower(str:gsub("<[^>]+>", "")):gsub("_", " "):gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
end

local function getUiRoots()
    local roots = {}
    if typeof(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then table.insert(roots, hui) end
    end
    table.insert(roots, CoreGui)
    local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if pg then table.insert(roots, pg) end
    return roots
end

local function getCharRootHum()
    local c = LocalPlayer.Character
    if not c then return nil, nil, nil end
    return c, c:FindFirstChild("HumanoidRootPart"), c:FindFirstChildOfClass("Humanoid")
end

local function getModelPos(model)
    if not model then return nil end
    local r = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Head") or model.PrimaryPart
    if r then return r.Position end
    local ok, cf = pcall(function() return model:GetPivot() end)
    return (ok and cf) and cf.Position or nil
end

local function isAliveBossModel(inst)
    if not inst or not inst:IsA("Model") then return false end
    local hum = inst:FindFirstChildOfClass("Humanoid")
    return not hum or hum.Health > 0
end

local function invokeCommF(...)
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local commF = remotes and remotes:FindFirstChild("CommF_")
    if not commF then return false, "CommF_ missing" end
    local args = { ... }
    return pcall(function() return commF:InvokeServer(table.unpack(args)) end)
end

local function activateGuiButton(btn)
    if not btn then return false end
    if typeof(firesignal) == "function" and btn:IsA("GuiButton") then
        local ok = pcall(firesignal, btn.MouseButton1Click)
        if ok then return true end
    end
    if typeof(getconnections) == "function" and btn:IsA("GuiButton") then
        local ok, conns = pcall(getconnections, btn.MouseButton1Click)
        if ok and type(conns) == "table" and #conns > 0 then
            for _, c in ipairs(conns) do
                pcall(function()
                    if c.Fire then c:Fire() elseif c.Function then c.Function() end
                end)
            end
            return true
        end
    end
    local pos, size = btn.AbsolutePosition, btn.AbsoluteSize
    local inset = GuiService:GetGuiInset()
    local x, y = pos.X + size.X * 0.5, pos.Y + size.Y * 0.5 + inset.Y
    VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
    task.wait(0.05)
    VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
    return true
end

local function ensureTeamSelected(teamName)
    teamName = (teamName == "Marines") and "Marines" or "Pirates"
    if LocalPlayer.Team then return true end
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    local minimal = pg and pg:FindFirstChild("Main (minimal)")
    local btn = minimal
        and minimal:FindFirstChild("ChooseTeam")
        and minimal.ChooseTeam:FindFirstChild("Container")
        and minimal.ChooseTeam.Container:FindFirstChild(teamName)
        and minimal.ChooseTeam.Container[teamName]:FindFirstChild("Frame")
        and minimal.ChooseTeam.Container[teamName].Frame:FindFirstChild("TextButton")
    if btn then
        if typeof(firesignal) == "function" then
            pcall(firesignal, btn.Activated)
            pcall(firesignal, btn.MouseButton1Click)
        end
        pcall(activateGuiButton, btn)
    end
    invokeCommF("SetTeam", teamName)
    invokeCommF("SetTeam2", teamName)
    return LocalPlayer.Team ~= nil
end

-- ============================================================================
-- UNIFIED ZERO-JITTER HEARTBEAT MOVEMENT & PORTALS
-- ============================================================================

local function stopMove()
    CombatState.MoveTarget = nil
end

local function setFloat(on)
    local c, r, h = getCharRootHum()
    if not r then
        CombatState.Flying = on
        return
    end
    local bv = r:FindFirstChild("BH_Float")
    local bg = r:FindFirstChild("BH_Gyro")
    if bg then bg:Destroy() end
    if on then
        if h then h.Sit = false; h.PlatformStand = false end
        if not bv then
            bv = Instance.new("BodyVelocity")
            bv.Name = "BH_Float"
            bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
            bv.Velocity = Vector3.zero
            bv.P = 1e4
            bv.Parent = r
        end
        r.AssemblyLinearVelocity = Vector3.zero
        r.AssemblyAngularVelocity = Vector3.zero
    else
        stopMove()
        if bv then bv:Destroy() end
        if c then
            for _, p in ipairs(c:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = true; p.CanTouch = true end
            end
        end
    end
    CombatState.Flying = on
end

local function tryUseBestPortalFor(targetPos)
    local _, r, h = getCharRootHum()
    if not r or not h or h.Health <= 0 then return false end
    local now = os.clock()
    if LeverState.LastPortalUse and (now - LeverState.LastPortalUse) < 10 then return false end

    local directDist = (r.Position - targetPos).Magnitude
    local bestPortal, bestDist = nil, directDist
    for _, p in ipairs(SEA3_PORTALS) do
        local d = (p.pos - targetPos).Magnitude
        if d + 600 < bestDist then
            bestDist, bestPortal = d, p
        end
    end
    if not bestPortal then return false end

    LeverState.LastPortalUse = now
    invokeCommF("requestEntrance", bestPortal.pos)
    task.wait(0.45)
    local _, r2 = getCharRootHum()
    if r2 and (r2.Position - targetPos).Magnitude + 300 < directDist then
        stopMove()
        return true, bestPortal.name
    end
    return false
end

local function flyTo(targetPos, speedOverride)
    local _, r, h = getCharRootHum()
    if not r or not h or h.Health <= 0 then return false end
    local dist = (r.Position - targetPos).Magnitude
    if dist <= 14 then
        stopMove()
        r.CFrame = CFrame.new(targetPos) * r.CFrame.Rotation
        r.AssemblyLinearVelocity = Vector3.zero
        return true
    end
    if dist > 1500 then
        tryUseBestPortalFor(targetPos)
    end
    setFloat(true)
    CombatState.MoveSpeed = math.clamp(speedOverride or Settings.TweenSpeed or 240, 100, 350)
    CombatState.MoveTarget = targetPos
    return false
end

-- ============================================================================
-- INVENTORY API (POST-UPDATE ItemReplicationService) & DETECTION
-- ============================================================================

local function readPlayerInventory()
    local invMap = {}
    pcall(function()
        local irsMod = ReplicatedStorage:FindFirstChild("ItemReplicationService")
        local keysMod = irsMod and irsMod:FindFirstChild("KEYS")
        local cfgMod = ReplicatedStorage:FindFirstChild("ItemConfig")
        if not (irsMod and keysMod and cfgMod) then return end
        local IRS, KEYS, ItemConfig = require(irsMod), require(keysMod), require(cfgMod)
        if not (IRS and KEYS and ItemConfig and ItemConfig.tryGet) then return end
        for _, key in ipairs({ KEYS.QUANTITY, KEYS.IS_OWNED }) do
            if key then
                local okI, items = pcall(function() return IRS:GetItems(key) end)
                if okI and type(items) == "table" then
                    for _, entry in ipairs(items) do
                        local qty = tonumber(entry.Value) or (entry.Value == true and 1 or 0)
                        if qty > 0 then
                            local okC, cfg = pcall(ItemConfig.tryGet, entry.ItemId)
                            local idx = okC and type(cfg) == "table" and cfg.Index
                            if idx and idx.StorageKey then
                                local prev = invMap[idx.StorageKey]
                                invMap[idx.StorageKey] = {
                                    name = idx.StorageKey,
                                    qty = math.max(qty, prev and prev.qty or 0),
                                }
                            end
                        end
                    end
                end
            end
        end
    end)

    if next(invMap) == nil then
        local okO, inv = invokeCommF("getInventory")
        if okO and type(inv) == "table" then
            for _, item in pairs(inv) do
                if type(item) == "table" and item.Name then
                    invMap[item.Name] = { name = item.Name, qty = tonumber(item.Count or item.Value) or 1 }
                end
            end
        end
    end

    for _, cont in ipairs({ LocalPlayer.Character, LocalPlayer:FindFirstChildOfClass("Backpack") }) do
        if cont then
            for _, ch in ipairs(cont:GetChildren()) do
                if (ch:IsA("Tool") or ch:IsA("Accessory")) and not invMap[ch.Name] then
                    invMap[ch.Name] = { name = ch.Name, qty = 1 }
                end
            end
        end
    end
    return invMap
end

local function findMirageCenterPos()
    local map = Workspace:FindFirstChild("Map")
    local mystic = map and map:FindFirstChild("MysticIsland")
    if mystic then
        local center = mystic:FindFirstChild("Center")
        if center and center:IsA("BasePart") then
            return Vector3.new(center.Position.X, 500, center.Position.Z), mystic
        end
        local ok, cf = pcall(function() return mystic:GetPivot() end)
        if ok and cf then return Vector3.new(cf.Position.X, 500, cf.Position.Z), mystic end
    end
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    local locs = wo and wo:FindFirstChild("Locations")
    local mLoc = locs and locs:FindFirstChild("Mirage Island")
    if mLoc then return mLoc.Position + Vector3.new(0, 333, 0), nil end
    return nil, nil
end

local function findBlueGear()
    local map = Workspace:FindFirstChild("Map")
    local mystic = map and map:FindFirstChild("MysticIsland")
    if not mystic then return nil end
    for _, obj in ipairs(mystic:GetChildren()) do
        if obj.Name == "Part" and obj:IsA("MeshPart") and obj.Transparency == 0 then return obj end
    end
    for _, obj in ipairs(mystic:GetDescendants()) do
        if obj.Name == "Part" and obj:IsA("MeshPart") and obj.Transparency == 0 then return obj end
    end
    return nil
end

local function detectCurrentServerTargets()
    local found = {}
    local function mark(k, d) if not found[k] then found[k] = d or true end end

    for _, cont in ipairs({ Workspace:FindFirstChild("Enemies"), ReplicatedStorage }) do
        if cont then
            for _, ch in ipairs(cont:GetChildren()) do
                if ch:IsA("Model") then
                    local nl = string.lower(ch.Name)
                    for key, pats in pairs(BOSS_NAME_PATTERNS) do
                        for _, pat in ipairs(pats) do
                            if nl:find(pat, 1, true) then
                                if isAliveBossModel(ch) then mark(key, ch.Name) end
                                break
                            end
                        end
                    end
                end
            end
        end
    end

    if findMirageCenterPos() then mark("Mirage Island", "Mirage Island") end
    local mapObj = Workspace:FindFirstChild("Map")
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    local locs = wo and wo:FindFirstChild("Locations")
    for _, islandName in ipairs({ "Kitsune Island", "Prehistoric Island", "Frozen Dimension" }) do
        if (mapObj and mapObj:FindFirstChild(islandName)) or (locs and locs:FindFirstChild(islandName)) then
            mark(islandName, islandName)
        end
    end

    local mp = Lighting:GetAttribute("MoonPhase")
    local sky = Lighting:FindFirstChild("FantasySky") or Lighting:FindFirstChild("Sky") or Lighting:FindFirstChildWhichIsA("Sky")
    local fmTex = sky and tostring(sky.MoonTextureId or ""):find(FULL_MOON_TEXTURE_ID, 1, true) ~= nil
    local ct = Lighting.ClockTime
    local holdStart = math.clamp(tonumber(Settings.FullMoonHoldStart) or 15, 6, 18)
    if mp == 5 or fmTex then
        if ct >= 18 or ct <= 5.5 then
            mark("Full Moon", string.format("Full Moon (%.1fh)", ct))
        elseif ct >= holdStart then
            local secs = math.max(0, math.floor((18 - ct) * 60))
            mark("Full Moon", string.format("Full Moon Soon (%.1fh • ~%dm%02ds)", ct, math.floor(secs / 60), secs % 60))
        end
    end
    return found
end

-- ============================================================================
-- LUCIOUS HUB HTTP API HOPPER & ERROR 772 HANDLER
-- ============================================================================

local function getSeaNumber(placeId)
    local p = tostring(placeId or "")
    if p == "2753915549" then return 1 end
    if p == "4442272629" or p == "4442272183" or p == "79091703265657" then return 2 end
    return 3
end

local function httpRequestRaw(url)
    local reqFn = (typeof(request) == "function" and request)
        or (typeof(http_request) == "function" and http_request)
        or (syn and typeof(syn.request) == "function" and syn.request)
        or (http and typeof(http.request) == "function" and http.request)
    if reqFn then
        local ok, res = pcall(reqFn, { Url = url, Method = "GET" })
        if ok and type(res) == "table" then
            local code = tonumber(res.StatusCode or res.Status) or 0
            return code, tostring(res.Body or "")
        end
    end
    local okG, body = pcall(function() return game:HttpGetAsync(url) end)
    if not okG or type(body) ~= "string" then
        okG, body = pcall(function() return game:HttpGet(url) end)
    end
    if okG and type(body) == "string" then
        return 200, body
    end
    return 0, ""
end

local function fetchHopApiData(force)
    local now = os.clock()
    local interval = math.max(2, tonumber(Settings.ApiPollInterval) or 5)
    if not force and (now - (STATE.LastApiFetch or 0)) < interval then
        return STATE.ApiData, STATE.ApiStatusText
    end
    STATE.LastApiFetch = now

    local key = tostring(Settings.HopKey or ""):match("^%s*(.-)%s*$")
    if key == "" then
        STATE.ApiData = {}
        STATE.ApiStatusText = "Missing Hop Key (set in Settings or Config.HopKey)"
        return STATE.ApiData, STATE.ApiStatusText
    end

    local base = tostring(Settings.HopApiUrl or DEFAULT_HOP_API_URL):match("^%s*(.-)%s*$"):gsub("/+$", "")
    if base == "" then base = DEFAULT_HOP_API_URL end
    local encodedKey = HttpService:UrlEncode(key)
    local url = string.format("%s/all?k=%s&_t=%d", base, encodedKey, os.time())
    local status, body = httpRequestRaw(url)

    if status == 401 then
        STATE.ApiData = {}
        STATE.ApiStatusText = "Invalid HOP_KEY (HTTP 401)"
        return STATE.ApiData, STATE.ApiStatusText
    elseif status < 200 or status >= 300 or body == "" then
        STATE.ApiStatusText = status > 0 and ("API HTTP " .. tostring(status)) or "API unreachable"
        return STATE.ApiData, STATE.ApiStatusText
    end

    local okD, dec = pcall(function() return HttpService:JSONDecode(body) end)
    if not okD or type(dec) ~= "table" then
        STATE.ApiStatusText = "Invalid JSON response"
        return STATE.ApiData, STATE.ApiStatusText
    end

    STATE.ApiData = dec
    STATE.ApiStatusText = "Online"
    return dec, "Online"
end

local function pickBestApiServer(data, preferredKey)
    if type(data) ~= "table" then return nil end
    local nowC = os.clock()
    local myJob = tostring(game.JobId or "")
    local mySea = getSeaNumber(game.PlaceId)
    local maxP = tonumber(Settings.MaxPlayers) or 11
    local filterSea = Settings.FilterSameSea ~= false

    local function canonicalBossKey(name)
        if type(name) ~= "string" then return "" end
        local mapped = BOSS_NAME_ALIASES[name]
        if mapped then return normalize(mapped) end
        local n = normalize(name)
        for alias, canon in pairs(BOSS_NAME_ALIASES) do
            if normalize(alias) == n then return normalize(canon) end
        end
        return n
    end

    local want = {}
    if preferredKey then
        want[canonicalBossKey(preferredKey)] = true
    else
        for k, v in pairs(Settings.SelectedBosses or {}) do
            if v then
                want[canonicalBossKey(k)] = true
            end
        end
    end

    local candidates = {}
    for cat, list in pairs(data) do
        if type(list) == "table" and want[canonicalBossKey(cat)] then
            for _, s in ipairs(list) do
                if type(s) == "table" then
                    local jid = tostring(s.job_id or ""):match("^%s*(.-)%s*$")
                    local players = tonumber(s.players) or 0
                    local endsIn = tonumber(s.ends_in)
                    local placeNum = tonumber(s.place) or game.PlaceId
                    local failedUntil = STATE.FailedJobs[jid] or 0
                    local seaOk = (not filterSea) or (getSeaNumber(placeNum) == mySea)
                    local timeOk = (endsIn == nil) or (endsIn > 10)
                    if jid ~= "" and jid ~= myJob and not isServerVisited(jid) and nowC >= failedUntil and seaOk and players < maxP and timeOk then
                        table.insert(candidates, {
                            category = cat,
                            job_id = jid,
                            place = placeNum,
                            players = players,
                            reports = tonumber(s.reports) or 0,
                            ends_in = endsIn or 0,
                        })
                    end
                end
            end
        end
    end

    if #candidates == 0 then return nil end
    table.sort(candidates, function(a, b)
        if a.ends_in ~= b.ends_in then return a.ends_in > b.ends_in end
        if a.reports ~= b.reports then return a.reports > b.reports end
        return a.players < b.players
    end)
    return candidates[1]
end

local function hopViaApi(preferredKey, forceRefresh)
    local data, statusText = fetchHopApiData(forceRefresh == true)
    if statusText ~= "Online" then
        return false, statusText
    end
    local best = pickBestApiServer(data, preferredKey)
    if not best then
        return false, "No matching server available"
    end
    markServerVisited(game.JobId)
    STATE.TeleportFailedMsg = nil
    STATE.LastTeleportedJobId = best.job_id
    STATE.LastHopText = string.format("%s (%dp | %ds)", best.category, best.players, math.floor(best.ends_in))
    local okTp, errTp = pcall(function()
        TeleportService:TeleportToPlaceInstance(best.place, best.job_id, LocalPlayer)
    end)
    if not okTp then
        STATE.FailedJobs[best.job_id] = os.clock() + 60
        return false, tostring(errTp or "Teleport failed")
    end
    return true, STATE.LastHopText
end

local function buildApiSummaryLines(data)
    if type(data) ~= "table" then return "Waiting for API..." end
    local mySea = getSeaNumber(game.PlaceId)
    local filterSea = Settings.FilterSameSea ~= false
    local function canonKey(name)
        if type(name) ~= "string" then return "" end
        local n = normalize(name)
        for alias, canon in pairs(BOSS_NAME_ALIASES) do
            if normalize(alias) == n then return normalize(canon) end
        end
        return n
    end

    local seen, ordered, grouped = {}, {}, {}
    for _, name in ipairs(BOSS_LIST) do
        local k = canonKey(name)
        if not seen[k] then
            seen[k] = true
            table.insert(ordered, name)
            grouped[k] = {}
        end
    end
    for cat, list in pairs(data) do
        local k = canonKey(cat)
        if not seen[k] then
            seen[k] = true
            table.insert(ordered, cat)
            grouped[k] = {}
            -- Auto-add any new API boss/event to BOSS_LIST & dropdown
            table.insert(BOSS_LIST, cat)
            if STATE.TargetsDropdown and typeof(STATE.TargetsDropdown.Refresh) == "function" then
                pcall(function() STATE.TargetsDropdown:Refresh(BOSS_LIST) end)
            end
        end
        if type(list) == "table" then
            for _, s in ipairs(list) do
                if type(s) == "table" then table.insert(grouped[k], s) end
            end
        end
    end
    local lines = {}
    for _, name in ipairs(ordered) do
        local list = grouped[canonKey(name)]
        local cnt, bestEnds = 0, 0
        if type(list) == "table" then
            for _, s in ipairs(list) do
                if (not filterSea) or getSeaNumber(s.place) == mySea then
                    cnt += 1
                    local e = tonumber(s.ends_in) or 0
                    if e > bestEnds then bestEnds = e end
                end
            end
        end
        local dot = Settings.SelectedBosses[name] and "🟢" or "⚪"
        local suffix = cnt > 0 and string.format("%d (max %ds)", cnt, math.floor(bestEnds)) or "0"
        table.insert(lines, string.format("%s %s: %s", dot, name, suffix))
    end
    return table.concat(lines, "\n")
end

local function dismissTeleportErrorPrompt(force)
    local dismissed = false
    local promptGui = CoreGui:FindFirstChild("RobloxPromptGui")
    if promptGui then
        local overlay = promptGui:FindFirstChild("promptOverlay") or promptGui
        for _, obj in ipairs(overlay:GetDescendants()) do
            if obj:IsA("GuiObject") and obj.Visible and obj.Name == "ErrorPrompt" then
                local blob, okBtn = "", nil
                for _, desc in ipairs(obj:GetDescendants()) do
                    if desc:IsA("TextLabel") and desc.Text then
                        blob = blob .. " " .. string.lower(desc.Text)
                    elseif (desc:IsA("TextButton") or desc:IsA("ImageButton")) and desc.Visible then
                        local bt = desc:IsA("TextButton") and normalize(desc.Text)
                            or (desc:FindFirstChildWhichIsA("TextLabel", true) and normalize(desc:FindFirstChildWhichIsA("TextLabel", true).Text) or "")
                        local bn = normalize(desc.Name)
                        if bt == "ok" or bt == "okay" or bn == "confirmbutton" or bn == "button" or bn:find("ok") then
                            okBtn = desc
                        end
                    end
                end
                if force or blob:find("teleport failed", 1, true) or blob:find("server is full", 1, true) or blob:find("772", 1, true) or blob:find("error code", 1, true) then
                    if okBtn then activateGuiButton(okBtn) end
                    pcall(function() GuiService:ClearError() end)
                    dismissed = true
                end
            end
        end
    end
    if not dismissed and force then pcall(function() GuiService:ClearError() end) end
    if dismissed then
        local now = os.clock()
        if now - STATE.LastDismissTime > 0.35 then
            STATE.LastDismissTime = now
            STATE.DismissCount += 1
            STATE.TeleportFailedMsg = "772"
        end
    end
    return dismissed
end

-- ============================================================================
-- COMBAT (SAFE FAST ATTACK & MIRROR PORTAL)
-- ============================================================================

local NetFolder = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
local RegisterAttackRemote = NetFolder and NetFolder:FindFirstChild("RE/RegisterAttack")
local RegisterHitRemote = NetFolder and NetFolder:FindFirstChild("RE/RegisterHit")

local function ensureBuso()
    local c = LocalPlayer.Character
    if not c or c:FindFirstChild("HasBuso") then return end
    local now = os.clock()
    if now - CombatState.LastBusoCheck < 1.5 then return end
    CombatState.LastBusoCheck = now
    invokeCommF("Buso")
end

local function equipWeapon(preferred)
    local c, _, h = getCharRootHum()
    if not c or not h or h.Health <= 0 then return nil end
    ensureBuso()
    local cur = c:FindFirstChildOfClass("Tool")
    if cur and cur.ToolTip == preferred then return cur end
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    if bp then
        for _, item in ipairs(bp:GetChildren()) do
            if item:IsA("Tool") and item.ToolTip == preferred then h:EquipTool(item); return item end
        end
        local fb = (preferred == "Melee") and "Sword" or "Melee"
        for _, item in ipairs(bp:GetChildren()) do
            if item:IsA("Tool") and item.ToolTip == fb then h:EquipTool(item); return item end
        end
    end
    return cur
end

local function doFastAttack(targetModel)
    local now = os.clock()
    if now < CombatState.LastAttackErr then return end
    local c, r, h = getCharRootHum()
    if not c or not r or not h or h.Health <= 0 then return end
    if not RegisterAttackRemote or not RegisterHitRemote then
        local nf = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
        RegisterAttackRemote = nf and nf:FindFirstChild("RE/RegisterAttack")
        RegisterHitRemote = nf and nf:FindFirstChild("RE/RegisterHit")
        if not RegisterAttackRemote or not RegisterHitRemote then return end
    end

    local mode = Settings.FastAttackMode or "Smooth"
    local maxTargets = (mode == "Max") and 8 or ((mode == "Balanced") and 4 or 6)
    local hits, main, cands = {}, nil, {}
    local enemies = Workspace:FindFirstChild("Enemies")
    if enemies then
        local myPos = r.Position
        for _, m in ipairs(enemies:GetChildren()) do
            if m ~= c and m:IsA("Model") then
                local mh = m:FindFirstChildOfClass("Humanoid")
                if mh and mh.Health > 0 then
                    local mp = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head")
                    if mp then
                        local dist = (myPos - mp.Position).Magnitude
                        local isTarget = (m == targetModel)
                        if dist <= (isTarget and 85 or 55) and not m.Name:lower():find("reaper", 1, true) then
                            if isTarget then
                                hits[1] = { m, mp }
                                main = m:FindFirstChild("Head") or mp
                            else
                                cands[#cands + 1] = { m = m, mp = mp, d = dist }
                            end
                        end
                    end
                end
            end
        end
        if #cands > 1 then table.sort(cands, function(a, b) return a.d < b.d end) end
        for _, it in ipairs(cands) do
            if #hits >= maxTargets then break end
            hits[#hits + 1] = { it.m, it.mp }
            if not main then main = it.m:FindFirstChild("Head") or it.mp end
        end
    end
    if not main or #hits == 0 then return end

    local preferred = Settings.WeaponType or "Melee"
    local tool = c:FindFirstChildOfClass("Tool")
    if not tool or tool.ToolTip ~= preferred then tool = equipWeapon(preferred) else ensureBuso() end
    if not tool then return end

    local ok = pcall(function()
        RegisterAttackRemote:FireServer(0)
        RegisterHitRemote:FireServer(main, hits)
    end)
    if not ok then
        CombatState.LastAttackErr = now + 0.5
        return
    end
    if now - CombatState.LastActivate >= 0.22 then
        CombatState.LastActivate = now
        pcall(function() tool:Activate() end)
    end
end

local function findBossToFight(keys)
    local containers = { Workspace:FindFirstChild("Enemies"), Workspace:FindFirstChild("Characters"), ReplicatedStorage }
    for _, key in ipairs(keys) do
        local pats = BOSS_NAME_PATTERNS[key]
        if pats then
            for _, cont in ipairs(containers) do
                if cont then
                    for _, m in ipairs(cont:GetChildren()) do
                        if m:IsA("Model") and not Players:GetPlayerFromCharacter(m) then
                            local nl = string.lower(m.Name)
                            for _, pat in ipairs(pats) do
                                if nl:find(pat, 1, true) and isAliveBossModel(m) then
                                    local r = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head") or m.PrimaryPart
                                    local h = m:FindFirstChildOfClass("Humanoid")
                                    return m, key, (cont ~= ReplicatedStorage and r ~= nil and h ~= nil), getModelPos(m)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return nil, nil, false, nil
end

local function getMirrorPortalPos()
    local cake = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("CakeLoaf")
    local bm = cake and cake:FindFirstChild("BigMirror", true)
    if bm then
        if bm:IsA("BasePart") then return bm.Position end
        if bm:IsA("Model") then
            local ok, cf = pcall(function() return bm:GetPivot() end)
            if ok and cf then return cf.Position end
        end
    end
    return MIRROR_PORTAL_POS
end

local function isInDimensionalShift()
    return LocalPlayer:GetAttribute("CurrentLocation") == "Dimensional Shift"
end

local function tryRequestMirrorEntrance()
    local now = os.clock()
    if now - CombatState.LastPortalTry < 2.0 then return false end
    CombatState.LastPortalTry = now
    invokeCommF("requestEntrance", getMirrorPortalPos())
    task.wait(0.25)
    if isInDimensionalShift() then return true end
    invokeCommF("requestEntrance", MIRROR_PORTAL_ALT)
    task.wait(0.25)
    return isInDimensionalShift()
end

-- ============================================================================
-- LEVER & ESP (MIRAGE / BLUE GEAR)
-- ============================================================================

local function lookAtMoonAndActivate()
    local okD, moonDir = pcall(function() return Lighting:GetMoonDirection() end)
    if not okD or not moonDir then return false end
    local cam = Workspace.CurrentCamera
    if cam then
        local p = cam.CFrame.Position
        cam.CFrame = CFrame.lookAt(p, p + moonDir * 100)
    end
    task.wait(0.4)
    local commE = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("CommE")
    if commE then pcall(function() commE:FireServer("ActivateAbility") end); return true end
    return false
end

local function pullLeverNow()
    local _, r = getCharRootHum()
    if not r then return false, "No character" end
    if (r.Position - LEVER_POS).Magnitude > 500 then
        invokeCommF("requestEntrance", TEMPLE_ENTRANCE_POS)
        task.wait(0.5)
    end
    if not flyTo(LEVER_POS) then return false, "Flying to lever..." end
    local temple = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Temple of Time")
    local lever = temple and temple:FindFirstChild("Lever")
    local prompt = lever and lever:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt and typeof(fireproximityprompt) == "function" then
        pcall(fireproximityprompt, prompt, math.huge)
        return true, "Lever pulled!"
    end
    return false, "Waiting for lever prompt..."
end

local UPGRADE_RACE_LABELS = {
    [0] = "Ready For Trial",
    [1] = "Need More Training",
    [2] = "Can Buy Gear",
    [3] = "Need More Training",
    [4] = "Can Buy Gear",
    [5] = "Race Complete",
    [6] = "Upgrades Done",
    [7] = "Can Buy Gear",
    [8] = "Training Remaining",
}

local function checkLeverPulled()
    local c = LocalPlayer.Character
    local hasRaceV4 = c ~= nil and c:FindFirstChild("RaceTransformed") ~= nil
    local okU, uCode, uVal, uCost = invokeCommF("UpgradeRace", "Check")
    local uLabel = (okU and type(uCode) == "number" and UPGRADE_RACE_LABELS[uCode]) or nil
    if uLabel and (uCode == 2 or uCode == 4 or uCode == 7) and uCost then
        uLabel = string.format("Can Buy Gear (%s Frags)", tostring(uCost))
    elseif uLabel and uCode == 6 then
        uLabel = string.format("%d/3 Upgrades Done", (tonumber(uVal) or 2) - 2)
    elseif uLabel and uCode == 8 then
        uLabel = string.format("%d Training Left", 10 - (tonumber(uVal) or 10))
    end

    local okD, door = invokeCommF("CheckTempleDoor")
    local temple = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Temple of Time")
    local lever = temple and temple:FindFirstChild("Lever")
    local prompt = lever and lever:FindFirstChildWhichIsA("ProximityPrompt", true)
    local promptGoneOrDisabled = (temple ~= nil and lever ~= nil and (not prompt or prompt.Enabled == false))

    local pulled = hasRaceV4 or (okU and type(uCode) == "number" and uCode >= 0 and uCode <= 8) or (okD and door == true and promptGoneOrDisabled)
    return pulled, uLabel, (door == true)
end

local function runLeverDiagnostic()
    local okP, prog = invokeCommF("RaceV4Progress", "Check")
    local pulled, v4Status, doorOpen = checkLeverPulled()
    local inv = readPlayerInventory()

    local hasValk = inv["Valkyrie Helm"] ~= nil
    local hasMirror = inv["Mirror Fractal"] ~= nil
    local mp = Lighting:GetAttribute("MoonPhase")
    local sky = Lighting:FindFirstChild("FantasySky") or Lighting:FindFirstChild("Sky") or Lighting:FindFirstChildWhichIsA("Sky")
    local fmTex = sky and tostring(sky.MoonTextureId or ""):find(FULL_MOON_TEXTURE_ID, 1, true) ~= nil
    local ct = Lighting.ClockTime
    local isNight = (ct > 16 or ct < 5)
    local isFMDay = (mp == 5 or fmTex)
    local isFM = isFMDay and (ct >= 18 or ct <= 5.5)
    local holdStart = math.clamp(tonumber(Settings.FullMoonHoldStart) or 15, 6, 18)
    local isFMSoon = isFMDay and (not isFM) and (ct >= holdStart and ct < 18)
    local gear = findBlueGear() ~= nil
    local mirage = findMirageCenterPos() ~= nil
    local progOk = okP and (tonumber(prog) or 0) >= 3

    local missing = {}
    if not hasValk then table.insert(missing, "Valkyrie") end
    if not hasMirror then table.insert(missing, "Mirror Fractal") end
    if not doorOpen and not gear and not pulled then
        if not mirage then table.insert(missing, "Mirage") end
        if not isNight then table.insert(missing, "Night") end
    end

    local dot = function(ok) return ok and "🟢" or "🔴" end
    local summary
    if pulled then
        summary = "🟢 LEVER PULLED" .. (v4Status and (" • " .. v4Status) or " • V4 Unlocked")
    elseif doorOpen or (hasValk and hasMirror and gear) then
        summary = "🟢 READY TO PULL LEVER"
    else
        summary = "🔴 Not ready (missing: " .. table.concat(missing, ", ") .. ")"
    end

    local moonText
    if isFM then
        moonText = string.format("🟢 Moon (Full Moon Active | %.1fh)", ct)
    elseif isFMSoon then
        local secs = math.max(0, math.floor((18 - ct) * 60))
        moonText = string.format("🟢 Moon (Full Moon Soon ~%dm%02ds | %.1fh)", math.floor(secs / 60), secs % 60, ct)
    elseif isFMDay then
        moonText = string.format("🟡 Moon (Full Moon Tonight | %.1fh)", ct)
    else
        moonText = string.format("🔴 Moon (P%s | %.1fh)", tostring(mp or "?"), ct)
    end

    local lines = {
        summary,
        string.format("%s Lever Pulled   %s Temple Door (%s)", dot(pulled), dot(doorOpen or pulled), (doorOpen or pulled) and "Open" or "Closed"),
        string.format("%s Valkyrie Helm   %s Mirror Fractal", dot(hasValk), dot(hasMirror)),
        string.format("%s Race V4 (%s)   %s Mirage   %s Gear", dot(progOk or doorOpen or pulled), tostring(prog or "?"), dot(mirage), dot(gear)),
        moonText,
    }
    LeverState.PulledConfirmed = pulled
    LeverState.V4StatusText = v4Status
    LeverState.DebugText = table.concat(lines, "\n")
    return LeverState.DebugText
end

local function createEspBillboard(name, color)
    local part = Instance.new("Part")
    part.Name, part.Size, part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Transparency =
        name, Vector3.new(1, 1, 1), true, false, false, false, 1
    part.Parent = Workspace

    local bb = Instance.new("BillboardGui")
    bb.Name, bb.Size, bb.AlwaysOnTop, bb.MaxDistance, bb.LightInfluence, bb.Adornee =
        name .. "_Gui", UDim2.fromOffset(200, 40), true, math.huge, 0, part
    bb.Parent = part

    local bg = Instance.new("Frame")
    bg.Size, bg.BackgroundColor3, bg.BackgroundTransparency, bg.BorderSizePixel =
        UDim2.fromScale(1, 1), Color3.fromRGB(15, 23, 42), 0.25, 0
    bg.Parent = bb
    Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 8)
    local st = Instance.new("UIStroke")
    st.Color, st.Thickness = color, 1.5
    st.Parent = bg

    local lbl = Instance.new("TextLabel")
    lbl.Size, lbl.Position, lbl.BackgroundTransparency, lbl.Font, lbl.TextSize, lbl.TextColor3, lbl.TextWrapped =
        UDim2.new(1, -10, 1, 0), UDim2.fromOffset(5, 0), 1, Enum.Font.GothamBold, 12, color, true
    lbl.Parent = bg
    return part, lbl
end

local function clearMirageEsp()
    for _, k in ipairs({ "MiragePart", "GearPart" }) do
        if EspState[k] then pcall(function() EspState[k]:Destroy() end); EspState[k] = nil end
    end
    EspState.MirageLabel, EspState.GearLabel = nil, nil
end

local function updateMirageEsp()
    if not (Settings.MirageEsp or Settings.AutoPullLever) then clearMirageEsp(); return end
    local _, r = getCharRootHum()
    local mPos = findMirageCenterPos()
    if mPos then
        if not EspState.MiragePart or not EspState.MiragePart.Parent then
            EspState.MiragePart, EspState.MirageLabel = createEspBillboard("BH_MirageESP", Color3.fromRGB(56, 189, 248))
        end
        EspState.MiragePart.CFrame = CFrame.new(mPos)
        EspState.MirageLabel.Text = string.format("Mirage Island\n%s", r and string.format("%.0fm", (r.Position - mPos).Magnitude) or "?")
    elseif EspState.MiragePart then
        pcall(function() EspState.MiragePart:Destroy() end)
        EspState.MiragePart, EspState.MirageLabel = nil, nil
    end

    local gear = findBlueGear()
    if gear then
        if not EspState.GearPart or not EspState.GearPart.Parent then
            EspState.GearPart, EspState.GearLabel = createEspBillboard("BH_GearESP", Color3.fromRGB(52, 211, 153))
        end
        EspState.GearPart.CFrame = CFrame.new(gear.Position + Vector3.new(0, 3, 0))
        EspState.GearLabel.Text = string.format("BLUE GEAR!\n%s", r and string.format("%.0fm", (r.Position - gear.Position).Magnitude) or "?")
    elseif EspState.GearPart then
        pcall(function() EspState.GearPart:Destroy() end)
        EspState.GearPart, EspState.GearLabel = nil, nil
    end
end

-- ============================================================================
-- AUTO V4 HELPERS (FROM MAIN.txt)
-- ============================================================================

local function getRaceName()
    local data = LocalPlayer:FindFirstChild("Data")
    local race = data and data:FindFirstChild("Race")
    return race and race.Value or ""
end

local function isTrialActive()
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    local top = main and main:FindFirstChild("TopHUDList")
    local timer = top and top:FindFirstChild("RaidTimer")
    return timer and timer.Visible == true
end

local lastV3ActivateAt, lastV4ActivateAt = 0, 0
local function activateRaceV3()
    local rem = ReplicatedStorage:FindFirstChild("Remotes")
    local commE = rem and rem:FindFirstChild("CommE")
    if commE then pcall(function() commE:FireServer("ActivateAbility") end) end
end

local function activateRaceAwakening()
    local c = LocalPlayer.Character
    if not c then return end
    local energy = c:FindFirstChild("RaceEnergy")
    local transformed = c:FindFirstChild("RaceTransformed")
    if energy and transformed and energy.Value >= 1 and not transformed.Value then
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        local awk = (bp and bp:FindFirstChild("Awakening")) or c:FindFirstChild("Awakening")
        local rf = awk and awk:FindFirstChild("RemoteFunction")
        if rf then pcall(function() rf:InvokeServer({ true }) end) end
    end
end

local function activateRaceV3V4ForCombat()
    local now = os.clock()
    if (now - lastV3ActivateAt) >= 5.0 then
        lastV3ActivateAt = now
        activateRaceV3()
    end
    if (now - lastV4ActivateAt) >= 2.0 then
        lastV4ActivateAt = now
        activateRaceAwakening()
    end
end

local function autoChooseGearStep()
    local ok, res = invokeCommF("TempleClock", "Check")
    if (ok and res and res.HadPoint == true) or not res then
        local g4 = (res and res.RaceDetails and res.RaceDetails.B == 2) and "Omega" or "Alpha"
        for _, args in ipairs({
            {}, { "Gear1" },
            { "Gear2", "Omega" }, { "Gear2", "Alpha" }, { "Gear2", true }, { "Gear2", false },
            { "Gear3", "Alpha" }, { "Gear3", "Omega" }, { "Gear3", true }, { "Gear3", false },
            { "Gear4", g4 }, { "Gear4", true }, { "Gear4", false },
            { "Gear5", "Default" }, { "Gear5", true }, { "Gear5", false },
        }) do
            invokeCommF("TempleClock", "SpendPoint", table.unpack(args))
        end
        return true
    end
    return false
end

-- ============================================================================
-- WINDUI (MELLOWSI THEME, COMPACT, ENGLISH)
-- ============================================================================

if not isCurrentRun() then return end
local preExistingGuis = {}
for _, root in ipairs(getOwnedGuiRoots()) do
    for _, ch in ipairs(root:GetChildren()) do
        if ch:IsA("ScreenGui") then preExistingGuis[ch] = true end
    end
end

local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
local winW = math.clamp(math.floor(vp.X - 36), 480, 580)
local winH = math.clamp(math.floor(vp.Y - 90), 350, 460)
if vp.X > 0 and vp.X < 516 then winW = math.max(380, math.floor(vp.X - 24)) end
if vp.Y > 0 and vp.Y < 440 then winH = math.max(270, math.floor(vp.Y - 56)) end

local activeTheme = WINDUI_THEME_SET[Settings.Theme] and Settings.Theme or "Mellowsi"
local Window = WindUI:CreateWindow({
    Title = "Boss Hopper",
    Author = "Blox Fruits",
    Folder = "BossHopperWindUI",
    Icon = "crosshair",
    Size = UDim2.fromOffset(winW, winH),
    MinSize = Vector2.new(math.min(460, winW), math.min(340, winH)),
    MaxSize = Vector2.new(860, 620),
    Theme = activeTheme,
    Transparent = false,
    Resizable = true,
    HideSearchBar = true,
    OpenButton = { Enabled = false },
    Topbar = {
        Height = 44,
        ButtonsType = "Mac",
    },
})
pcall(function() WindUI:SetTheme(activeTheme) end)
pcall(function() Window:SetToggleKey(Enum.KeyCode.RightControl) end)

local ownedUiGuis = {}
local seenOwnedGui = {}
local function trackOwnedGui(g)
    if typeof(g) == "Instance" and g:IsA("ScreenGui") and not seenOwnedGui[g] then
        seenOwnedGui[g] = true
        pcall(function() g:SetAttribute("BossHopperOwned", true) end)
        table.insert(ownedUiGuis, g)
    end
end
for _, g in ipairs({ WindUI.ScreenGui, WindUI.NotificationGui, WindUI.DropdownGui, WindUI.TooltipGui }) do
    trackOwnedGui(g)
end
for _, root in ipairs(getOwnedGuiRoots()) do
    for _, ch in ipairs(root:GetChildren()) do
        if ch:IsA("ScreenGui") and not preExistingGuis[ch] then
            trackOwnedGui(ch)
        end
    end
end

local Tabs = {
    Main = Window:Tab({ Title = "Hop", Icon = "crosshair" }),
    Combat = Window:Tab({ Title = "Combat", Icon = "swords" }),
    Lever = Window:Tab({ Title = "Lever", Icon = "moon" }),
    V4 = Window:Tab({ Title = "Auto V4", Icon = "sparkles" }),
    Settings = Window:Tab({ Title = "Settings", Icon = "settings" }),
    UI = Window:Tab({ Title = "UI & Error", Icon = "shield" }),
}

-- TAB 1: HOP
local StatusParagraph = Tabs.Main:Paragraph({ Title = "Status", Desc = "Starting..." })
local CurrentServerParagraph = Tabs.Main:Paragraph({ Title = "Current Server", Desc = "Scanning..." })

local AutoHopToggle = Tabs.Main:Toggle({
    Title = "Auto Hop",
    Value = Settings.AutoHop,
    Callback = function(v) Settings.AutoHop = v; saveSettings() end,
})

Tabs.Main:Button({
    Title = "Refresh API Now",
    Callback = function()
        local data, st = fetchHopApiData(true)
        setParaText(LiveCountsParagraph, st == "Online" and buildApiSummaryLines(data) or st)
    end,
})
Tabs.Main:Button({
    Title = "Copy Server JobId",
    Desc = tostring(game.JobId),
    Callback = function()
        local jid = tostring(game.JobId or "")
        local copied = false
        if typeof(setclipboard) == "function" then
            copied = pcall(setclipboard, jid)
        elseif typeof(toclipboard) == "function" then
            copied = pcall(toclipboard, jid)
        end
        notify(copied and "Copied JobId" or "Server JobId", jid, 3)
    end,
})
Tabs.Main:Button({
    Title = "Copy Join Script",
    Desc = "Copy TeleportToPlaceInstance snippet",
    Callback = function()
        local snippet = string.format(
            'game:GetService("TeleportService"):TeleportToPlaceInstance(%d, "%s", game:GetService("Players").LocalPlayer)',
            game.PlaceId,
            tostring(game.JobId or "")
        )
        local copied = false
        if typeof(setclipboard) == "function" then
            copied = pcall(setclipboard, snippet)
        elseif typeof(toclipboard) == "function" then
            copied = pcall(toclipboard, snippet)
        end
        notify(copied and "Copied Join Script" or "Join Script", snippet, 3)
    end,
})

local pendingJoinInput = ""
local function parseJoinTarget(raw)
    local s = tostring(raw or ""):match("^%s*(.-)%s*$")
    if s == "" then return nil, nil end
    local snippetPlace, snippetJob = s:match("TeleportToPlaceInstance%s*%(%s*(%d+)%s*,%s*['\"]([^'\"]+)['\"]")
    if snippetJob and snippetJob ~= "" then
        return tonumber(snippetPlace) or game.PlaceId, snippetJob:match("^%s*(.-)%s*$")
    end
    local uuid = s:match("(%x+%-%x+%-%x+%-%x+%-%x+)")
    if uuid then
        return game.PlaceId, uuid
    end
    s = s:gsub("^['\"]", ""):gsub("['\"]$", ""):match("^%s*(.-)%s*$")
    if s ~= "" and not s:find("%s") then
        return game.PlaceId, s
    end
    return nil, nil
end

local JoinJobIdInput = Tabs.Main:Input({
    Title = "Paste JobId to Join",
    Value = "",
    Placeholder = "Paste JobId or join script...",
    Callback = function(v)
        pendingJoinInput = tostring(v or "")
    end,
})

Tabs.Main:Button({
    Title = "Join JobId",
    Desc = "Teleport to pasted JobId or join script",
    Callback = function()
        local raw = pendingJoinInput
        if raw == "" then
            local okV, val = pcall(function() return JoinJobIdInput and JoinJobIdInput.Value end)
            if okV and type(val) == "string" then raw = val end
        end
        local placeId, jobId = parseJoinTarget(raw)
        if not jobId then
            notify("Invalid JobId", "Paste a valid JobId or TeleportToPlaceInstance snippet.", 4)
            return
        end
        if jobId == tostring(game.JobId or "") and placeId == game.PlaceId then
            notify("Already in Server", jobId, 3)
            return
        end
        STATE.LastHopText = "JobId (" .. jobId:sub(1, 8) .. "...)"
        local okTp, errTp = pcall(function()
            TeleportService:TeleportToPlaceInstance(placeId, jobId, LocalPlayer)
        end)
        if okTp then
            notify("Joining Server...", jobId, 4)
        else
            notify("Join Failed", tostring(errTp or "Teleport error"), 5)
        end
    end,
})

Tabs.Main:Button({
    Title = "Hop Now",
    Callback = function()
        local ok, msg = hopViaApi(nil, true)
        if not ok then
            notify("Hop Failed", msg or "No server found", 4)
        end
    end,
})

local defaultSelectedList = {}
for _, b in ipairs(BOSS_LIST) do
    if Settings.SelectedBosses[b] then table.insert(defaultSelectedList, b) end
end
STATE.TargetsDropdown = Tabs.Main:Dropdown({
    Title = "Targets",
    Values = BOSS_LIST,
    Value = defaultSelectedList,
    Multi = true,
    Callback = function(val)
        local sel = {}
        if type(val) == "table" then
            for k, v in pairs(val) do
                if type(k) == "number" and type(v) == "string" then
                    sel[v] = true
                elseif type(k) == "string" and v == true then
                    sel[k] = true
                end
            end
        elseif type(val) == "string" and val ~= "" then
            sel[val] = true
        end
        Settings.SelectedBosses = sel
        saveSettings()
    end,
})

local LiveCountsParagraph = Tabs.Main:Paragraph({ Title = "Live API Servers", Desc = "Waiting for API..." })

-- TAB 2: COMBAT
local FarmStatusParagraph = Tabs.Combat:Paragraph({ Title = "Combat Status", Desc = "Idle" })

Tabs.Combat:Toggle({
    Title = "Auto Farm Boss",
    Value = Settings.AutoFarmBoss,
    Callback = function(v)
        Settings.AutoFarmBoss = v
        if not v then
            CombatState.Target, CombatState.TargetKey = nil, nil
            if not LeverState.Active and not V4State.Active then setFloat(false) end
            CombatState.Status = "Off"
        end
        saveSettings()
    end,
})

Tabs.Combat:Toggle({
    Title = "Auto V3/V4 On Boss",
    Value = Settings.AutoRaceV3V4Boss,
    Callback = function(v) Settings.AutoRaceV3V4Boss = v; saveSettings() end,
})

Tabs.Combat:Dropdown({
    Title = "Weapon",
    Values = { "Melee", "Sword" },
    Value = Settings.WeaponType or "Melee",
    Multi = false,
    Callback = function(v) Settings.WeaponType = v; saveSettings() end,
})

local AttackDelaySlider = Tabs.Combat:Slider({
    Title = "Attack Delay (s)",
    Step = 0.01,
    Value = { Min = 0.06, Max = 0.35, Default = Settings.AttackDelay },
    Callback = function(v) Settings.AttackDelay = v; saveSettings() end,
})

Tabs.Combat:Dropdown({
    Title = "Fast Attack Mode",
    Values = { "Balanced", "Smooth", "Max" },
    Value = Settings.FastAttackMode or "Smooth",
    Multi = false,
    Callback = function(v)
        Settings.FastAttackMode = v
        local d = (v == "Balanced" and 0.13) or (v == "Max" and 0.065) or 0.09
        Settings.AttackDelay = d
        setSliderVal(AttackDelaySlider, d)
        saveSettings()
    end,
})

Tabs.Combat:Slider({
    Title = "Flight Speed (studs/s)",
    Step = 1,
    Value = { Min = 100, Max = 350, Default = Settings.TweenSpeed },
    Callback = function(v) Settings.TweenSpeed = v; saveSettings() end,
})

Tabs.Combat:Slider({
    Title = "Hover Height",
    Step = 1,
    Value = { Min = 8, Max = 40, Default = Settings.HoverHeight },
    Callback = function(v) Settings.HoverHeight = v; saveSettings() end,
})

Tabs.Combat:Button({
    Title = "Enter Dough / Cake Portal",
    Callback = function()
        if isInDimensionalShift() or tryRequestMirrorEntrance() then return end
        CombatState.AllowTouch = true
        setFloat(true)
        CombatState.MoveSpeed = math.clamp(Settings.TweenSpeed or 240, 100, 350)
        CombatState.MoveTarget = getMirrorPortalPos()
    end,
})

Tabs.Combat:Toggle({
    Title = "Auto Stats",
    Value = Settings.AutoStats,
    Callback = function(v) Settings.AutoStats = v; saveSettings() end,
})

local defaultStatsList = {}
for _, sn in ipairs(STATS_LIST) do
    if Settings.AutoStatsTargets and Settings.AutoStatsTargets[sn] then
        table.insert(defaultStatsList, sn)
    end
end
Tabs.Combat:Dropdown({
    Title = "Stats Target",
    Values = STATS_LIST,
    Value = defaultStatsList,
    Multi = true,
    Callback = function(val)
        local sel = {}
        if type(val) == "table" then
            for k, v in pairs(val) do
                if type(k) == "number" and type(v) == "string" then
                    sel[v] = true
                elseif type(k) == "string" and v == true then
                    sel[k] = true
                end
            end
        elseif type(val) == "string" and val ~= "" then
            sel[val] = true
        end
        Settings.AutoStatsTargets = sel
        saveSettings()
    end,
})

Tabs.Combat:Slider({
    Title = "Points Per Step",
    Step = 1,
    Value = { Min = 1, Max = 50, Default = Settings.AutoStatsStep or 3 },
    Callback = function(v) Settings.AutoStatsStep = v; saveSettings() end,
})

-- TAB 3: LEVER (MIRAGE / BLUE GEAR)
local LeverStatusParagraph = Tabs.Lever:Paragraph({ Title = "Status", Desc = "Off" })
local LeverDebugParagraph = Tabs.Lever:Paragraph({ Title = "Pull Lever Requirements", Desc = "🔴 Checking..." })

local MirageEspToggle = Tabs.Lever:Toggle({
    Title = "Mirage & Gear ESP",
    Value = Settings.MirageEsp,
    Callback = function(v)
        Settings.MirageEsp = v
        if not v and not Settings.AutoPullLever then clearMirageEsp() end
        saveSettings()
    end,
})

Tabs.Lever:Toggle({
    Title = "Auto Pull Lever",
    Value = Settings.AutoPullLever,
    Callback = function(v)
        Settings.AutoPullLever = v
        if v then
            Settings.MirageEsp = true
            setToggleVal(MirageEspToggle, true)
        else
            stopMove(); LeverState.Active = false; LeverState.Status = "Off"
            if not Settings.MirageEsp then clearMirageEsp() end
        end
        saveSettings()
    end,
})

Tabs.Lever:Toggle({
    Title = "Auto Fly to Mirage",
    Value = Settings.AutoTeleportMirage,
    Callback = function(v) Settings.AutoTeleportMirage = v; if not v then stopMove() end; saveSettings() end,
})

Tabs.Lever:Button({ Title = "Check Requirements", Callback = function() setParaText(LeverDebugParagraph, runLeverDiagnostic()) end })
Tabs.Lever:Button({ Title = "Fly to Mirage", Callback = function() local p = findMirageCenterPos(); if p then flyTo(p) end end })
Tabs.Lever:Button({ Title = "Look Moon & Activate", Callback = function() lookAtMoonAndActivate() end })
Tabs.Lever:Button({ Title = "Fly to Blue Gear", Callback = function() local g = findBlueGear(); if g then flyTo(g.Position) end end })
Tabs.Lever:Button({
    Title = "Enter Temple & Pull Lever",
    Callback = function()
        local ok, msg = pullLeverNow()
        if ok then notify("✅ Pull Lever Success!", msg, 5) end
    end,
})

-- TAB 4: AUTO V4
local V4StatusParagraph = Tabs.V4:Paragraph({ Title = "V4 Status", Desc = "Idle" })

Tabs.V4:Toggle({
    Title = "Auto Complete Trial",
    Value = Settings.AutoFinishTrial,
    Callback = function(v) Settings.AutoFinishTrial = v; if not v then V4State.Active = false; stopMove() end; saveSettings() end,
})

Tabs.V4:Toggle({
    Title = "Auto Choose Gear",
    Value = Settings.AutoChooseGear,
    Callback = function(v) Settings.AutoChooseGear = v; saveSettings() end,
})

Tabs.V4:Toggle({
    Title = "Auto Train Gear",
    Value = Settings.AutoTrainGear,
    Callback = function(v) Settings.AutoTrainGear = v; saveSettings() end,
})

Tabs.V4:Toggle({
    Title = "Auto Activate Race",
    Value = Settings.AutoActivateRace,
    Callback = function(v) Settings.AutoActivateRace = v; saveSettings() end,
})

Tabs.V4:Button({
    Title = "Go to Race Door",
    Callback = function()
        local door = RACE_DOORS[getRaceName()]
        if door then flyTo(door) end
    end,
})
Tabs.V4:Button({ Title = "Go to Temple of Time", Callback = function() invokeCommF("requestEntrance", TEMPLE_ENTRANCE_POS); flyTo(TEMPLE_INSIDE_POS) end })
Tabs.V4:Button({ Title = "Go to Ancient Clock", Callback = function() flyTo(CLOCK_POS) end })
Tabs.V4:Button({ Title = "Go to Ancient One", Callback = function() flyTo(ANCIENT_ONE_POS) end })
Tabs.V4:Button({
    Title = "Reset Character",
    Callback = function()
        local head = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Head")
        if head then head:Destroy() end
    end,
})

-- TAB 5: SETTINGS
Tabs.Settings:Input({
    Title = "Hop API Key (HOP_KEY)",
    Value = Settings.HopKey or "",
    Placeholder = "Enter HOP_KEY for 163.61.183.164:8080",
    Callback = function(v)
        Settings.HopKey = tostring(v or ""):match("^%s*(.-)%s*$")
        saveSettings()
        STATE.LastApiFetch = 0
    end,
})

Tabs.Settings:Input({
    Title = "Hop API URL",
    Value = Settings.HopApiUrl or DEFAULT_HOP_API_URL,
    Placeholder = DEFAULT_HOP_API_URL,
    Callback = function(v)
        local cleaned = tostring(v or ""):match("^%s*(.-)%s*$")
        Settings.HopApiUrl = cleaned ~= "" and cleaned or DEFAULT_HOP_API_URL
        saveSettings()
        STATE.LastApiFetch = 0
    end,
})

Tabs.Settings:Toggle({
    Title = "Filter Same Sea",
    Value = Settings.FilterSameSea ~= false,
    Callback = function(v) Settings.FilterSameSea = v; saveSettings() end,
})

Tabs.Settings:Slider({
    Title = "Max Players (Skip Full)",
    Step = 1,
    Value = { Min = 6, Max = 12, Default = Settings.MaxPlayers or 11 },
    Callback = function(v) Settings.MaxPlayers = v; saveSettings() end,
})

Tabs.Settings:Slider({
    Title = "API Refresh Interval (s)",
    Step = 1,
    Value = { Min = 3, Max = 30, Default = Settings.ApiPollInterval or 5 },
    Callback = function(v) Settings.ApiPollInterval = v; saveSettings() end,
})

Tabs.Settings:Toggle({
    Title = "Hold When Target Present",
    Value = Settings.StopWhenBossFound,
    Callback = function(v) Settings.StopWhenBossFound = v; saveSettings() end,
})

Tabs.Settings:Slider({
    Title = "Hold Full Moon From (ClockTime)",
    Step = 1,
    Value = { Min = 6, Max = 18, Default = Settings.FullMoonHoldStart },
    Callback = function(v) Settings.FullMoonHoldStart = v; saveSettings() end,
})

Tabs.Settings:Slider({
    Title = "Initial Check Delay (s)",
    Step = 0.1,
    Value = { Min = 0, Max = 10, Default = Settings.InitialCheckDelay },
    Callback = function(v) Settings.InitialCheckDelay = v; saveSettings() end,
})

Tabs.Settings:Slider({
    Title = "After Gone Delay (s)",
    Step = 0.1,
    Value = { Min = 0.5, Max = 10, Default = Settings.AfterBossGoneDelay },
    Callback = function(v) Settings.AfterBossGoneDelay = v; saveSettings() end,
})

Tabs.Settings:Slider({
    Title = "Scan Interval (s)",
    Step = 0.1,
    Value = { Min = 0.2, Max = 5, Default = Settings.ScanInterval },
    Callback = function(v) Settings.ScanInterval = v; saveSettings() end,
})

Tabs.Settings:Slider({
    Title = "Click Cooldown (s)",
    Step = 0.1,
    Value = { Min = 1, Max = 15, Default = Settings.ClickCooldown },
    Callback = function(v) Settings.ClickCooldown = v; saveSettings() end,
})

Tabs.Settings:Slider({
    Title = "Full Server Retry (s)",
    Step = 0.1,
    Value = { Min = 0.5, Max = 10, Default = Settings.FullServerCooldown },
    Callback = function(v) Settings.FullServerCooldown = v; saveSettings() end,
})

Tabs.Settings:Toggle({
    Title = "Auto Select Team",
    Value = Settings.AutoSelectTeam,
    Callback = function(v) Settings.AutoSelectTeam = v; saveSettings() end,
})

Tabs.Settings:Dropdown({
    Title = "Default Team",
    Values = { "Pirates", "Marines" },
    Value = Settings.PreferredTeam or "Pirates",
    Multi = false,
    Callback = function(v) Settings.PreferredTeam = v; saveSettings() end,
})

Tabs.Settings:Button({ Title = "Select Team Now", Callback = function() ensureTeamSelected(Settings.PreferredTeam or "Pirates") end })

Tabs.Settings:Slider({
    Title = "Visited JobId Expire (min)",
    Step = 1,
    Value = { Min = 2, Max = 60, Default = Settings.VisitedExpireMinutes },
    Callback = function(v)
        Settings.VisitedExpireMinutes = v
        saveSettings()
        pruneVisited(true)
        if not isServerVisited(game.JobId) then
            STATE.InOldServer, STATE.OldServerRefCount, STATE.OldServerNotified = false, nil, false
        end
    end,
})

Tabs.Settings:Button({
    Title = "Clear Visited Servers",
    Desc = "Auto-cleans expired JobIds every 30s",
    Callback = function()
        visitedServers = {}
        STATE.InOldServer, STATE.OldServerRefCount, STATE.OldServerNotified = false, nil, false
        saveVisited()
    end,
})

-- TAB 6: UI & ERROR
Tabs.UI:Toggle({
    Title = "Auto Dismiss Error 772",
    Value = Settings.AutoDismissError,
    Callback = function(v) Settings.AutoDismissError = v; saveSettings() end,
})

Tabs.UI:Slider({
    Title = "Popup Check Interval (s)",
    Step = 0.05,
    Value = { Min = 0.1, Max = 2, Default = Settings.DismissInterval },
    Callback = function(v) Settings.DismissInterval = v; saveSettings() end,
})

Tabs.UI:Button({ Title = "Dismiss Error Now", Callback = function() dismissTeleportErrorPrompt(true) end })

Tabs.UI:Dropdown({
    Title = "Theme",
    Values = WINDUI_THEMES,
    Value = activeTheme,
    Multi = false,
    Callback = function(v)
        if WINDUI_THEME_SET[v] then
            Settings.Theme = v
            saveSettings()
            pcall(function() WindUI:SetTheme(v) end)
        end
    end,
})

Tabs.UI:Button({
    Title = "Reset Frag/h Tracker",
    Callback = function()
        local data = LocalPlayer:FindFirstChild("Data")
        local fragsObj = data and data:FindFirstChild("Fragments")
        local cur = fragsObj and tonumber(fragsObj.Value) or nil
        if typeof(getgenv) == "function" then
            getgenv()._BossHopperFragStats = { startTime = os.time(), lastFrags = cur, gained = 0 }
        end
    end,
})
Tabs.UI:Button({ Title = "Save Settings", Callback = function() saveSettings() end })
Tabs.UI:Button({ Title = "Unload Script", Callback = function() if getgenv()._BossHopperCleanup then getgenv()._BossHopperCleanup() end end })

initializing = false
pcall(function() Window:SelectTab(1) end)

-- ============================================================================
-- DYNAMIC ISLAND (MELLOWSI PALETTE • CLICK TO TOGGLE WINDOW)
-- ============================================================================

local toggleGui = Instance.new("ScreenGui")
toggleGui.Name = "BossHopperToggleGui"
toggleGui.ResetOnSpawn = false
toggleGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() toggleGui:SetAttribute("BossHopperOwned", true) end)
do
    local okH, hui = pcall(gethui)
    toggleGui.Parent = (okH and hui) or CoreGui
end

local islandBtn = Instance.new("TextButton")
islandBtn.Name = "DynamicIsland"
islandBtn.AnchorPoint = Vector2.new(0.5, 0)
local islandW = (vp.X > 0 and vp.X < 380) and math.max(240, math.floor(vp.X - 24)) or 340
islandBtn.Size = UDim2.fromOffset(islandW, 30)
islandBtn.Position = UDim2.new(0.5, 0, 0, 8)
islandBtn.BackgroundColor3 = Color3.fromHex("#1C1002")
islandBtn.BackgroundTransparency = 0.06
islandBtn.BorderSizePixel = 0
islandBtn.AutoButtonColor = false
islandBtn.Text = ""
islandBtn.Active = true
islandBtn.Draggable = true
islandBtn.Parent = toggleGui
Instance.new("UICorner", islandBtn).CornerRadius = UDim.new(1, 0)
local islandStroke = Instance.new("UIStroke")
islandStroke.Color, islandStroke.Thickness = Color3.fromHex("#6B5A45"), 1.2
islandStroke.Parent = islandBtn

local islandDot = Instance.new("Frame")
islandDot.Size = UDim2.fromOffset(10, 10)
islandDot.Position = UDim2.new(0, 14, 0.5, -5)
islandDot.BackgroundColor3 = Color3.fromHex("#C9A24D")
islandDot.BorderSizePixel = 0
islandDot.Parent = islandBtn
Instance.new("UICorner", islandDot).CornerRadius = UDim.new(1, 0)

local islandText = Instance.new("TextLabel")
islandText.Size = UDim2.new(1, -40, 1, 0)
islandText.Position = UDim2.fromOffset(32, 0)
islandText.BackgroundTransparency = 1
islandText.Font = Enum.Font.GothamMedium
islandText.Text = "Ready"
islandText.TextColor3 = Color3.fromHex("#F5EBDD")
islandText.TextSize = 12
islandText.TextXAlignment = Enum.TextXAlignment.Left
islandText.TextTruncate = Enum.TextTruncate.AtEnd
islandText.Parent = islandBtn

local function setIsland(text, color)
    if not toggleGui or not toggleGui.Parent then return end
    if islandText and islandText.Text ~= text then islandText.Text = text end
    if islandDot and color then islandDot.BackgroundColor3 = color end
end

local islandClickConn = islandBtn.MouseButton1Click:Connect(function()
    pcall(function() if Window.Toggle then Window:Toggle() end end)
end)

-- ============================================================================
-- EVENTS, CLEANUP & SINGLE HEARTBEAT FLIGHT DRIVER
-- ============================================================================

local teleportConn = TeleportService.TeleportInitFailed:Connect(function(_, res, err)
    STATE.TeleportFailedMsg = tostring(err or res or "772")
    if STATE.LastTeleportedJobId then
        STATE.FailedJobs[STATE.LastTeleportedJobId] = os.clock() + 90
        STATE.LastTeleportedJobId = nil
    end
    if Settings.AutoDismissError then task.defer(function() dismissTeleportErrorPrompt(true) end) end
end)

local idleConn = LocalPlayer.Idled:Connect(function()
    pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.new()) end)
end)

local unloadConns = {}
local isCleaningUp = false

local function cleanup(fromWindUI)
    if isCleaningUp then return end
    isCleaningUp = true
    STATE.Running = false
    if islandClickConn then islandClickConn:Disconnect(); islandClickConn = nil end
    if teleportConn then teleportConn:Disconnect(); teleportConn = nil end
    if idleConn then idleConn:Disconnect(); idleConn = nil end
    for _, c in ipairs(unloadConns) do
        pcall(function() c:Disconnect() end)
    end
    unloadConns = {}
    if CombatState.SteppedConn then CombatState.SteppedConn:Disconnect(); CombatState.SteppedConn = nil end
    if CombatState.HeartbeatConn then CombatState.HeartbeatConn:Disconnect(); CombatState.HeartbeatConn = nil end
    CombatState.Target, CombatState.TargetKey = nil, nil
    LeverState.Active, V4State.Active = false, false
    pcall(clearMirageEsp)
    pcall(setFloat, false)
    pcall(function() if toggleGui then toggleGui:Destroy() end end)
    toggleGui, islandBtn, islandDot, islandText = nil, nil, nil, nil
    destroyDuplicateGuis()
    for _, g in ipairs(ownedUiGuis) do
        pcall(function() g:Destroy() end)
    end
    if not fromWindUI then
        pcall(function()
            if Window and not Window.Destroyed and typeof(Window.Destroy) == "function" then
                Window:Destroy()
            end
        end)
    end
    if typeof(getgenv) == "function" and getgenv()._BossHopperRunId == RUN_ID then
        getgenv()._BossHopperCleanup = nil
    end
end

-- Ensure destroying the WindUI window via X button also removes Dynamic Island & stops loops
pcall(function()
    if Window and typeof(Window.OnDestroy) == "function" then
        Window:OnDestroy(function() cleanup(true) end)
    end
end)
if WindUI.ScreenGui then
    pcall(function()
        table.insert(unloadConns, WindUI.ScreenGui.Destroying:Connect(function() cleanup(true) end))
    end)
    pcall(function()
        table.insert(unloadConns, WindUI.ScreenGui.AncestryChanged:Connect(function(_, parent)
            if not parent then cleanup(true) end
        end))
    end)
end

if typeof(getgenv) == "function" then
    if not isCurrentRun() then
        cleanup()
        return
    end
    getgenv()._BossHopperCleanup = cleanup
end

CombatState.HeartbeatConn = RunService.Heartbeat:Connect(function(dt)
    if not STATE.Running or not CombatState.Flying then return end
    local _, r, h = getCharRootHum()
    if not r or not h or h.Health <= 0 then return end
    h.Sit = false
    r.AssemblyLinearVelocity = Vector3.zero
    r.AssemblyAngularVelocity = Vector3.zero

    local tgt = CombatState.MoveTarget
    if tgt then
        local cur = r.Position
        local diff = tgt - cur
        local dist = diff.Magnitude
        if dist <= 1.5 then
            r.CFrame = CFrame.new(tgt) * r.CFrame.Rotation
            CombatState.MoveTarget = nil
        else
            local step = math.min(dist, math.clamp(CombatState.MoveSpeed or Settings.TweenSpeed or 240, 100, 350) * math.min(dt, 0.05))
            r.CFrame = CFrame.new(cur + diff.Unit * step) * r.CFrame.Rotation
        end
    end
end)

CombatState.SteppedConn = RunService.Stepped:Connect(function()
    if not STATE.Running or not CombatState.Flying then return end
    local c = LocalPlayer.Character
    if c then
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false; p.CanTouch = CombatState.AllowTouch == true end
        end
    end
end)

-- ============================================================================
-- BACKGROUND LOOPS
-- ============================================================================

-- Fallback auto team selector
task.spawn(function()
    local attempts = 0
    while STATE.Running and attempts < 20 and not LocalPlayer.Team do
        if Settings.AutoSelectTeam then pcall(ensureTeamSelected, Settings.PreferredTeam or "Pirates") end
        attempts += 1
        task.wait(0.8)
    end
end)

-- Pull Lever requirement checklist refresh (every 5s)
task.spawn(function()
    task.wait(0.8)
    if Settings.AutoPullLever and not Settings.MirageEsp then
        Settings.MirageEsp = true
        setToggleVal(MirageEspToggle, true)
    end
    pcall(updateMirageEsp)
    while STATE.Running do
        local ok, txt = pcall(runLeverDiagnostic)
        if ok and txt then setParaText(LeverDebugParagraph, txt) end
        task.wait(5.0)
    end
end)

-- Mirage & Blue Gear ESP loop
task.spawn(function()
    while STATE.Running do
        pcall(updateMirageEsp)
        task.wait(0.25)
    end
end)

-- Error 772 auto-dismiss loop
task.spawn(function()
    while STATE.Running do
        if Settings.AutoDismissError then pcall(dismissTeleportErrorPrompt, false) end
        task.wait(Settings.DismissInterval or 0.25)
    end
end)

-- Fragment/hour session tracker (persists across server hops via getgenv)
local localFragStats = { startTime = os.time(), lastFrags = nil, gained = 0 }
local function getFragTracker()
    if typeof(getgenv) == "function" then
        local env = getgenv()
        if type(env._BossHopperFragStats) ~= "table" then
            env._BossHopperFragStats = { startTime = os.time(), lastFrags = nil, gained = 0 }
        end
        return env._BossHopperFragStats
    end
    return localFragStats
end

local function updateAndFormatFragRate()
    local st = getFragTracker()
    local data = LocalPlayer:FindFirstChild("Data")
    local fragsObj = data and data:FindFirstChild("Fragments")
    local cur = fragsObj and tonumber(fragsObj.Value) or nil
    local nowT = os.time()
    if cur ~= nil then
        if st.lastFrags == nil then
            st.lastFrags = cur
            st.startTime = nowT
        elseif cur > st.lastFrags then
            st.gained = (st.gained or 0) + (cur - st.lastFrags)
            st.lastFrags = cur
        elseif cur < st.lastFrags then
            -- Player spent fragments; track only positive gains
            st.lastFrags = cur
        end
    end
    local elapsed = math.max(0, nowT - (st.startTime or nowT))
    local rate = elapsed >= 5 and ((st.gained or 0) / elapsed * 3600) or 0
    if rate >= 1000 then
        return string.format("%.1fk f/h", rate / 1000)
    end
    return string.format("%d f/h", math.floor(rate))
end

-- Auto Stats loop (future-proof: skips maxed stats if Points doesn't decrease)
task.spawn(function()
    local cappedUntil = {}
    while STATE.Running do
        if Settings.AutoStats then
            local data = LocalPlayer:FindFirstChild("Data")
            local ptsObj = data and data:FindFirstChild("Points")
            local pts = ptsObj and tonumber(ptsObj.Value) or 0
            if pts > 0 then
                local targets = Settings.AutoStatsTargets
                local step = math.max(1, math.floor(tonumber(Settings.AutoStatsStep) or 3))
                local nowC = os.clock()
                for _, statName in ipairs(STATS_LIST) do
                    if not STATE.Running or not Settings.AutoStats then break end
                    if targets and targets[statName] and nowC >= (cappedUntil[statName] or 0) then
                        local curPts = tonumber(ptsObj.Value) or 0
                        if curPts <= 0 then break end
                        local amt = math.min(curPts, step)
                        invokeCommF("AddPoint", statName, amt)
                        task.wait(0.25)
                        local afterPts = tonumber(ptsObj.Value) or 0
                        if afterPts >= curPts then
                            cappedUntil[statName] = os.clock() + 15
                        end
                    end
                end
            end
        end
        task.wait(0.8)
    end
end)

-- Dynamic Island updater (with live fragments/hour)
task.spawn(function()
    local GREEN = Color3.fromRGB(52, 211, 153)
    local CYAN = Color3.fromRGB(56, 189, 248)
    local AMBER = Color3.fromRGB(251, 191, 36)
    local RED = Color3.fromRGB(248, 113, 113)
    local GOLD = Color3.fromHex("#C9A24D")
    while STATE.Running do
        local rateStr = updateAndFormatFragRate()
        if STATE.InOldServer then
            local rem = math.max(0, (Settings.OldServerWaitSeconds or 25) - (os.clock() - STATE.OldServerSince))
            setIsland(string.format("Old server (%.0fs) • %s", rem, rateStr), AMBER)
        elseif STATE.TeleportFailedMsg then
            setIsland("Error 772 • Retrying • " .. rateStr, RED)
        elseif Settings.AutoFarmBoss and CombatState.Target then
            setIsland(CombatState.Status .. " • " .. rateStr, GREEN)
        elseif V4State.Active then
            setIsland(V4State.Status .. " • " .. rateStr, CYAN)
        elseif LeverState.Active and LeverState.Status ~= "" then
            local good = LeverState.Status:find("Pulled") or LeverState.Status:find("Blue Gear")
            setIsland(LeverState.Status .. " • " .. rateStr, good and GREEN or CYAN)
        elseif Settings.AutoHop then
            local htxt = STATE.LastHopText ~= "None" and ("Hop: " .. STATE.LastHopText) or "Scanning..."
            setIsland(htxt .. " • " .. rateStr, CYAN)
        else
            setIsland("Ready • " .. rateStr, GOLD)
        end
        task.wait(0.35)
    end
end)

-- Auto Farm Boss loop (with Mirror Portal support & kill notifications)
task.spawn(function()
    while STATE.Running do
        if Settings.AutoFarmBoss then
            local keys = {}
            for _, name in ipairs(BOSS_LIST) do
                if Settings.SelectedBosses[name] and BOSS_NAME_PATTERNS[name] then table.insert(keys, name) end
            end
            if #keys > 0 then
                local m, key, isLive, pos = findBossToFight(keys)
                if m and pos then
                    CombatState.Target, CombatState.TargetKey = m, key
                    local _, r, h = getCharRootHum()
                    if r and h and h.Health > 0 then
                        local hover = pos + Vector3.new(0, Settings.HoverHeight or 20, 0)
                        local dist = (r.Position - hover).Magnitude
                        local bh = m:FindFirstChildOfClass("Humanoid")
                        local hpPct = (bh and bh.MaxHealth > 0) and math.floor(bh.Health / bh.MaxHealth * 100) or 100
                        setFloat(true)

                        if (key == "Dough King" or key == "Cake Prince") and not isInDimensionalShift() then
                            if tryRequestMirrorEntrance() then
                                stopMove(); CombatState.AllowTouch = false
                                CombatState.Status = "Entered Dimensional Shift"
                            else
                                local portalPos = getMirrorPortalPos()
                                local pDist = (r.Position - portalPos).Magnitude
                                CombatState.AllowTouch = true
                                CombatState.Status = string.format("Entering %s portal (%.0fm)", key, pDist)
                                if pDist > 12 then
                                    CombatState.MoveSpeed = math.clamp(Settings.TweenSpeed or 240, 100, 350)
                                    CombatState.MoveTarget = portalPos
                                else
                                    stopMove()
                                    r.CFrame = CFrame.new(portalPos) * r.CFrame.Rotation
                                    task.wait(0.3)
                                end
                            end
                        else
                            CombatState.AllowTouch = false
                            CombatState.MoveSpeed = math.clamp(Settings.TweenSpeed or 240, 100, 350)
                            CombatState.MoveTarget = hover
                            if dist > 22 then
                                CombatState.Status = string.format("Flying to %s (%d%% | %.0fm)", m.Name, hpPct, dist)
                            elseif isLive then
                                CombatState.Status = string.format("Attacking %s (%d%%)", m.Name, hpPct)
                                pcall(doFastAttack, m)
                                if Settings.AutoRaceV3V4Boss then
                                    pcall(activateRaceV3V4ForCombat)
                                end
                            else
                                CombatState.Status = string.format("Approaching %s...", m.Name)
                            end
                        end
                    else
                        stopMove(); CombatState.Status = "Respawning..."
                    end
                else
                    if CombatState.Target then
                        local prevName = CombatState.Target.Name
                        local prevHum = CombatState.Target:FindFirstChildOfClass("Humanoid")
                        if not CombatState.Target.Parent or (prevHum and prevHum.Health <= 0) then
                            notify("⚔️ Boss Killed!", "Defeated: " .. tostring(prevName), 5)
                        end
                        CombatState.Target, CombatState.TargetKey = nil, nil
                        if not LeverState.Active and not V4State.Active then setFloat(false) end
                    end
                    CombatState.Status = "No target boss in server"
                end
            else
                if CombatState.Target then CombatState.Target, CombatState.TargetKey = nil, nil end
                CombatState.Status = "No boss selected"
            end
        else
            if CombatState.Target then
                CombatState.Target, CombatState.TargetKey = nil, nil
                if not LeverState.Active and not V4State.Active then setFloat(false) end
            end
            CombatState.Status = "Off"
        end

        local nowUi = os.clock()
        if CombatState.Status ~= CombatState.LastUiStatus and (nowUi - CombatState.LastUiUpdate) >= 0.25 then
            CombatState.LastUiStatus, CombatState.LastUiUpdate = CombatState.Status, nowUi
            setParaText(FarmStatusParagraph, CombatState.Status)
        end

        local mode = Settings.FastAttackMode or "Smooth"
        local jitter = (mode == "Max") and 0.008 or 0.015
        task.wait(math.max(0.06, Settings.AttackDelay or 0.09) + math.random() * jitter)
    end
end)

-- Auto Pull Lever / Mirage loop (works day & night, handles despawn -> open panel & hop)
local function handleMirageDespawn(now)
    if not LeverState.MirageGoneAt then
        LeverState.MirageGoneAt = now
        LeverState.Status = "Mirage gone • Confirming..."
        return
    end
    if (now - LeverState.MirageGoneAt) < 1.5 then return end

    LeverState.DespawnHopTriggered = true
    LeverState.HadMirage = false
    LeverState.MirageGoneAt = nil
    LeverState.Active = false
    CombatState.Target, CombatState.TargetKey = nil, nil
    stopMove()
    pcall(clearMirageEsp)
    pcall(setFloat, false)
    markServerVisited(game.JobId)

    Settings.AutoHop = true
    setToggleVal(AutoHopToggle, true)
    saveSettings()

    LeverState.Status = "Mirage despawned • Hopping..."
    notify("🔄 Mirage Despawned", "Stopped all actions & hopping via API.", 5)

    local ok, msg = hopViaApi("Mirage Island", true)
    if not ok then
        hopViaApi(nil, false)
    end
end

task.spawn(function()
    while STATE.Running do
        local active = false
        local fightingBoss = (Settings.AutoFarmBoss and CombatState.Target ~= nil)

        if not fightingBoss then
            local now = os.clock()
            if Settings.AutoPullLever then
                local alreadyPulled, v4Info = checkLeverPulled()
                if alreadyPulled then
                    LeverState.PulledConfirmed = true
                    LeverState.V4StatusText = v4Info
                    if not LeverState.NotifiedPullSuccess then
                        LeverState.NotifiedPullSuccess = true
                        notify("✅ Lever Already Pulled!", v4Info and ("V4 Status: " .. v4Info) or "Race V4 is unlocked!", 6)
                    end
                    stopMove()
                    pcall(clearMirageEsp)
                    if not CombatState.Target and not V4State.Active then pcall(setFloat, false) end
                    LeverState.Status = "🟢 Lever Pulled!" .. (v4Info and (" • " .. v4Info) or "")
                    active = false
                else
                active = true
                local okP, prog = invokeCommF("RaceV4Progress", "Check")
                local okD, doorOpen = invokeCommF("CheckTempleDoor")
                if not okP or not okD then
                    LeverState.Status = "Remote error (CommF_)"
                elseif prog == 1 then
                    LeverState.Status = "Step 1: Beginning Race V4..."
                    if now - LeverState.LastStepTime > 2 then LeverState.LastStepTime = now; invokeCommF("RaceV4Progress", "Begin") end
                elseif prog == 2 then
                    local _, r = getCharRootHum()
                    if r then
                        if (r.Position - TEMPLE_INSIDE_POS).Magnitude > 500 then
                            LeverState.Status = "Step 2: Entering Temple..."
                            invokeCommF("requestEntrance", TEMPLE_ENTRANCE_POS)
                            flyTo(TEMPLE_INSIDE_POS)
                        elseif (r.Position - TEMPLE_INSIDE_POS).Magnitude < 25 then
                            LeverState.Status = "Step 2: Great Tree cycle..."
                            if now - LeverState.LastStepTime > 3 then
                                LeverState.LastStepTime = now
                                invokeCommF("RaceV4Progress", "TeleportBack")
                                task.wait(0.5)
                                flyTo(GREAT_TREE_POS)
                                task.wait(0.8)
                                invokeCommF("RaceV4Progress", "Teleport")
                            end
                        else
                            flyTo(TEMPLE_INSIDE_POS)
                        end
                    end
                elseif prog == 3 then
                    LeverState.Status = "Step 3: Continuing Race V4..."
                    if now - LeverState.LastStepTime > 2 then LeverState.LastStepTime = now; invokeCommF("RaceV4Progress", "Continue") end
                elseif doorOpen then
                    local pulled, msg = pullLeverNow()
                    if pulled and not LeverState.NotifiedPullSuccess then
                        LeverState.NotifiedPullSuccess = true
                        notify("✅ Pull Lever Success!", "Pulled the lever in Temple of Time.", 6)
                    end
                    LeverState.Status = pulled and "Lever Pulled!" or msg
                else
                    local mPos, mystic = findMirageCenterPos()
                    if mPos then
                        LeverState.HadMirage, LeverState.MirageGoneAt, LeverState.DespawnHopTriggered = true, nil, false
                        local _, r = getCharRootHum()
                        local dist = r and (r.Position - mPos).Magnitude or 0
                        local ct = Lighting.ClockTime
                        local isNight = (ct > 16 or ct < 5)
                        local gear = mystic and findBlueGear() or nil
                        if gear and isNight then
                            if not LeverState.NotifiedGear then
                                LeverState.NotifiedGear = true
                                notify("⚙️ Blue Gear Found!", "Flying straight to Blue Gear.", 5)
                            end
                            LeverState.Status = "Flying to Blue Gear..."
                            flyTo(gear.Position)
                        else
                            LeverState.NotifiedGear = false
                            if flyTo(mPos) then
                                if isNight then
                                    LeverState.Status = "On Mirage • Looking at moon..."
                                    if now - LeverState.LastLookMoon > 2.5 then LeverState.LastLookMoon = now; lookAtMoonAndActivate() end
                                else
                                    LeverState.Status = string.format("On Mirage • Waiting night (%.1fh)", ct)
                                end
                            else
                                LeverState.Status = string.format("Flying to Mirage (%.0fm | %.1fh)", dist, ct)
                            end
                        end
                    elseif LeverState.HadMirage and not LeverState.DespawnHopTriggered then
                        handleMirageDespawn(now)
                        active = false
                    else
                        LeverState.Status = "Waiting for Mirage Island..."
                    end
                end
                end
            elseif Settings.AutoTeleportMirage then
                local mPos = findMirageCenterPos()
                if mPos then
                    LeverState.HadMirage, LeverState.MirageGoneAt, LeverState.DespawnHopTriggered = true, nil, false
                    active = true
                    LeverState.Status = flyTo(mPos) and "Hovering Mirage Island" or "Flying to Mirage..."
                elseif LeverState.HadMirage and not LeverState.DespawnHopTriggered then
                    handleMirageDespawn(now)
                else
                    LeverState.Status = "No Mirage in server"
                end
            end
        else
            LeverState.Status = "Paused (fighting boss)"
        end

        LeverState.Active = active
        setParaText(LeverStatusParagraph, LeverState.Status)
        task.wait(0.6)
    end
end)

-- Auto V4 loop (Trials, Choose Gear, Train Gear, Activate Race)
task.spawn(function()
    while STATE.Running do
        local doingV4 = false
        local race = getRaceName()
        local trialOn = isTrialActive()
        local now = os.clock()

        if Settings.AutoActivateRace or Settings.AutoTrainGear then
            if now - V4State.LastAwakenTry > 1.0 then
                V4State.LastAwakenTry = now
                pcall(activateRaceAwakening)
            end
        end

        if Settings.AutoChooseGear and (now - V4State.LastClockTry > 3.0) then
            V4State.LastClockTry = now
            pcall(autoChooseGearStep)
        end

        if Settings.AutoTrainGear and (now - V4State.LastBuyTry > 3.0) then
            V4State.LastBuyTry = now
            if race == "Draco" then invokeCommF("UpgradeRace", "Buy", 2) else invokeCommF("UpgradeRace", "Buy") end
        end

        if Settings.AutoFinishTrial and not (Settings.AutoFarmBoss and CombatState.Target) and not LeverState.Active then
            local door = RACE_DOORS[race]
            if door then
                doingV4 = true
                local map = Workspace:FindFirstChild("Map")
                local enemies = Workspace:FindFirstChild("Enemies")
                local _, r = getCharRootHum()

                if trialOn and r then
                    if race == "Mink" and map and map:FindFirstChild("MinkTrial") then
                        local ceil = map.MinkTrial:FindFirstChild("Ceiling")
                        if ceil and (ceil.Position - r.Position).Magnitude <= 500 then
                            V4State.Status = "Mink Trial • Flying to exit"
                            flyTo(ceil.Position + Vector3.new(0, -5, 0))
                        end
                    elseif race == "Skypiea" and map and map:FindFirstChild("SkyTrial") then
                        local fin = map.SkyTrial:FindFirstChild("Model") and map.SkyTrial.Model:FindFirstChild("FinishPart")
                        if fin and (fin.Position - r.Position).Magnitude <= 1000 then
                            V4State.Status = "Sky Trial • Flying to finish"
                            flyTo(fin.Position)
                        end
                    elseif race == "Cyborg" and map and map:FindFirstChild("CyborgTrial") then
                        local fl = map.CyborgTrial:FindFirstChild("Floor")
                        if fl and (fl.Position - r.Position).Magnitude <= 250 then
                            V4State.Status = "Cyborg Trial • Hovering safely"
                            flyTo(fl.Position + Vector3.new(0, 180, 0))
                        end
                    elseif (race == "Human" or race == "Ghoul") and map then
                        local trialFolder = map:FindFirstChild(race .. "Trial")
                        local spawn = trialFolder and trialFolder:FindFirstChild("BossSpawn")
                        if spawn and enemies and (r.Position - spawn.Position).Magnitude <= 250 then
                            local target
                            for _, ch in ipairs(enemies:GetChildren()) do
                                local h = ch:FindFirstChildOfClass("Humanoid")
                                local p = ch:FindFirstChild("HumanoidRootPart")
                                if h and p and h.Health > 0 and (p.Position - spawn.Position).Magnitude <= 200 then
                                    target = ch; break
                                end
                            end
                            if target then
                                V4State.Status = race .. " Trial • Fighting " .. target.Name
                                local tp = getModelPos(target)
                                if tp then flyTo(tp + Vector3.new(0, Settings.HoverHeight or 20, 0)) end
                                pcall(doFastAttack, target)
                            end
                        end
                    elseif race == "Fishman" and map and map:FindFirstChild("FishmanTrial") then
                        local sbFolder = Workspace:FindFirstChild("SeaBeasts")
                        local wo = Workspace:FindFirstChild("_WorldOrigin")
                        local water = wo and wo:FindFirstChild("Locations") and wo.Locations:FindFirstChild("Trial of Water")
                        if sbFolder and water then
                            for _, sb in ipairs(sbFolder:GetChildren()) do
                                local hp = sb:FindFirstChild("Health")
                                local sp = sb:FindFirstChild("HumanoidRootPart")
                                if sb.Name:find("SeaBeast") and hp and sp and hp.Value > 0 and (sp.Position - water.Position).Magnitude <= 1500 then
                                    V4State.Status = "Fishman Trial • Hovering Sea Beast"
                                    flyTo(sp.Position + Vector3.new(0, 150, 5))
                                    break
                                end
                            end
                        end
                    end
                else
                    V4State.Status = string.format("Going to %s door...", race)
                    flyTo(door)
                end
            else
                V4State.Status = "Unsupported race: " .. tostring(race)
            end
        else
            local v4Extra = LeverState.V4StatusText and (" | " .. LeverState.V4StatusText) or ""
            V4State.Status = string.format("Race: %s | Trial: %s%s", race ~= "" and race or "?", trialOn and "Active" or "Idle", v4Extra)
        end

        V4State.Active = doingV4
        setParaText(V4StatusParagraph, V4State.Status)
        task.wait(0.25)
    end
end)

-- Main Auto Hop loop
task.spawn(function()
    while STATE.Running do
        local currentFound = detectCurrentServerTargets()
        local foundAll, matched = {}, {}
        for _, name in ipairs(BOSS_LIST) do
            if currentFound[name] then
                table.insert(foundAll, type(currentFound[name]) == "string" and currentFound[name] or name)
                if Settings.SelectedBosses[name] then table.insert(matched, name) end
            end
        end
        setParaText(CurrentServerParagraph, #foundAll > 0 and ("Found: " .. table.concat(foundAll, ", ")) or "None")

        local hold = Settings.StopWhenBossFound and #matched > 0
        local waitGone = false
        local waitInit = (os.clock() - STATE.StartTime) < (Settings.InitialCheckDelay or 3.0)

        if hold then
            STATE.WasHoldingBoss, STATE.BossGoneAt = true, nil
            local key = table.concat(matched, "|")
            if key ~= STATE.LastFoundNotifyKey then
                STATE.LastFoundNotifyKey = key
                notify("Target Found!", "Holding server: " .. table.concat(matched, ", "), 5)
            end
        else
            STATE.LastFoundNotifyKey = ""
            if STATE.WasHoldingBoss then
                if not STATE.BossGoneAt then STATE.BossGoneAt = os.clock() end
                if (os.clock() - STATE.BossGoneAt) < (Settings.AfterBossGoneDelay or 2.0) then
                    waitGone = true
                else
                    STATE.WasHoldingBoss, STATE.BossGoneAt = false, nil
                end
            end
        end

        local pauseHop = hold or waitGone or (Settings.StopWhenBossFound and waitInit)
        local now = os.clock()

        if (now - (STATE.LastPruneTime or 0)) >= 30 then
            STATE.LastPruneTime = now
            pruneVisited(true)
            if STATE.InOldServer and not isServerVisited(game.JobId) then
                STATE.InOldServer, STATE.OldServerRefCount, STATE.OldServerNotified = false, nil, false
            end
        end

        local data, apiStatus = fetchHopApiData(false)
        setParaText(LiveCountsParagraph, apiStatus == "Online" and buildApiSummaryLines(data) or apiStatus)

        local totalSel = 0
        if apiStatus == "Online" and type(data) == "table" then
            local mySea = getSeaNumber(game.PlaceId)
            local filterSea = Settings.FilterSameSea ~= false
            for cat, list in pairs(data) do
                if type(list) == "table" and Settings.SelectedBosses[cat] then
                    for _, s in ipairs(list) do
                        if type(s) == "table" and ((not filterSea) or getSeaNumber(s.place) == mySea) then
                            totalSel += 1
                        end
                    end
                end
            end
        end

        local statusBase = string.format("API: %s\nErrors closed: %d | Last: %s", apiStatus, STATE.DismissCount, STATE.LastHopText)

        if STATE.InOldServer and not hold then
            if not STATE.OldServerRefCount then STATE.OldServerRefCount = totalSel end
            local waitSecs = Settings.OldServerWaitSeconds or 25
            local elapsed = now - STATE.OldServerSince
            local prevRef = STATE.OldServerRefCount or 0
            if totalSel > prevRef or elapsed >= waitSecs then
                STATE.InOldServer, STATE.OldServerRefCount, STATE.OldServerNotified = false, nil, false
                if totalSel > prevRef then
                    notify("New Server Available", "Resuming Auto Hop.", 3)
                end
            else
                if not STATE.OldServerNotified then
                    STATE.OldServerNotified = true
                    notify("Old Server Detected", string.format("Pausing %ds for a new server.", waitSecs), 4)
                end
                setParaText(StatusParagraph, statusBase .. string.format("\nOld server • Waiting %.0fs", waitSecs - elapsed))
            end
        end

        if hold then
            STATE.InOldServer = false
            setParaText(StatusParagraph, statusBase .. "\nHolding: " .. table.concat(matched, ", "))
        elseif waitGone then
            setParaText(StatusParagraph, statusBase .. string.format("\nTarget gone • Waiting %.1fs", math.max(0, (Settings.AfterBossGoneDelay or 2) - (os.clock() - STATE.BossGoneAt))))
        elseif Settings.StopWhenBossFound and waitInit then
            setParaText(StatusParagraph, statusBase .. string.format("\nChecking server (%.1fs)...", math.max(0, (Settings.InitialCheckDelay or 3) - (os.clock() - STATE.StartTime))))
        elseif STATE.InOldServer then
            -- Waiting for new server
        elseif Settings.AutoHop then
            local anySel = false
            for _, v in pairs(Settings.SelectedBosses or {}) do if v then anySel = true; break end end
            if not anySel then
                setParaText(StatusParagraph, statusBase .. "\nNo target selected")
            elseif apiStatus ~= "Online" then
                setParaText(StatusParagraph, statusBase .. "\nWaiting for API...")
            else
                local hopped, hopMsg = hopViaApi(nil, false)
                if not hopped then
                    setParaText(StatusParagraph, statusBase .. "\n" .. tostring(hopMsg))
                else
                    setParaText(StatusParagraph, statusBase .. "\nHopping: " .. tostring(hopMsg))
                    local waited, cd, fcd = 0, Settings.ClickCooldown or 3.5, Settings.FullServerCooldown or 2.0
                    while STATE.Running and Settings.AutoHop and waited < cd do
                        if STATE.TeleportFailedMsg then
                            STATE.TeleportFailedMsg = nil
                            setParaText(StatusParagraph, statusBase .. string.format("\nServer full (772) • Retry in %.1fs", fcd))
                            task.wait(fcd)
                            break
                        end
                        task.wait(0.2); waited += 0.2
                    end
                end
            end
        else
            setParaText(StatusParagraph, statusBase .. "\nAuto Hop: Off")
        end

        task.wait(Settings.ScanInterval or 0.5)
    end
end)
