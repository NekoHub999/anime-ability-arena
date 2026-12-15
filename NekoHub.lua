-- ============================================================
-- NekoHub · module: src/00_head.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local VirtualUser = game:GetService("VirtualUser")
local GuiService = game:GetService("GuiService")

local StatsService = nil
pcall(function() StatsService = game:GetService("Stats") end)

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local function ApplyFont(obj, weight)
    local ok = pcall(function()
        obj.FontFace = Font.new(
            "rbxasset://fonts/families/BuilderSans.json",
            weight or Enum.FontWeight.Medium,
            Enum.FontStyle.Normal
        )
    end)
    if not ok then
        if weight == Enum.FontWeight.Bold or weight == Enum.FontWeight.ExtraBold then
            obj.Font = Enum.Font.SourceSansBold
        else
            obj.Font = Enum.Font.SourceSansSemibold
        end
    end
end

local Config = {
    AutoKill = false,
    AutoAttack = false,
    AttackPosition = "Under",
    AttackDistance = 7,
    ClickKillPlayer = false,
    TargetKill = false,
    TargetPlayer = "",
    FastAttack = false,
    AntiRagdoll = false,
    AntiVoid = false,
    DashNoCooldown = false,
    WalkSpeedEnabled = false,
    WalkSpeed = 16,
    InfJump = false,
    ESPEnabled = false,
    AimlockEnabled = false,
    AimlockKeybind = "T",
    AimlockFloatVisible = false,
    AimlockFloatPos = { xs = 0.88, xo = 0, ys = 0.44, yo = 0 },
    FloatSize = 46,
    VoidTPKeybind = "G",
    VoidTPFloatVisible = false,
    VoidTPFloatPos = { xs = 0.88, xo = 0, ys = 0.54, yo = 0 },
    FlingFloatVisible = false,
    FlingFloatPos = { xs = 0.88, xo = 0, ys = 0.34, yo = 0 },
    LogoPos = { xs = 0, xo = 14, ys = 0.5, yo = -25 },
    CustomLogoId = "",
    DisableKeybinds = false,
    FlingEnabled = false,
    AllowLobbyTele = false,
    FlingPower = 35000,
    FlingSpin = true,
    FlingMethod = "Auto",
    FlingTarget = "",
    FlingKeybind = "F",
    FlingBlockPortal = true,
    FlingPortalRadius = 26,
    NmHideTag = true,
    NmInvisible = false,
    NmBehind = true,
    NmRetreat = 0,
    NmCooldown = 0.8,
}

local SAVE_FOLDER = "NekoHub"
local OLD_SAVE_FOLDER = "AnonyHub"
local SAVE_FILE = SAVE_FOLDER .. "/Anime Ability Arena.json"

local function SaveConfig()
    pcall(function()
        if not isfolder(SAVE_FOLDER) then makefolder(SAVE_FOLDER) end
        writefile(SAVE_FILE, HttpService:JSONEncode(Config))
    end)
end

local function LoadConfig()
    pcall(function()
        local oldFile = OLD_SAVE_FOLDER .. "/Anime Ability Arena.json"
        if not isfile(SAVE_FILE) and isfile(oldFile) then
            if not isfolder(SAVE_FOLDER) then makefolder(SAVE_FOLDER) end
            writefile(SAVE_FILE, readfile(oldFile))
        end
    end)
    pcall(function()
        if isfile(SAVE_FILE) then
            local decoded = HttpService:JSONDecode(readfile(SAVE_FILE))
            for k, v in pairs(decoded) do
                if Config[k] ~= nil then
                    Config[k] = v
                end
            end
        end
    end)
end

LoadConfig()

local TP = {
    enabled       = false,
    power         = Config.FlingPower or 35000,
    spin          = (Config.FlingSpin ~= false),
    method        = Config.FlingMethod or "Auto",
    targetName    = Config.FlingTarget or "",
    targetUserId  = nil,
    hits          = 0,
    score         = { Tele = 0, ["Tele+Quyền"] = 0, Spin = 0 },
    best          = nil,
    idx           = 1,
    lastSwitch    = 0,
    errCount      = 0,
    awaitPick     = false,
    blockPortal   = (Config.FlingBlockPortal ~= false),
    portalRadius  = Config.FlingPortalRadius or 26,
    spawnWaitTill = 0,
    flingPauseTill= 0,
    safeReturnCF  = nil,
    bvTag         = "AnonyTP_BV",
    bavTag        = "AnonyTP_BAV",
    bgTag         = "AnonyTP_BG",
    toggleObj     = nil,
    statusText    = "Đang tắt",
}
local tpPrePhysicsStep = nil
local tpPostPhysicsStep = nil
local flingFloatBtn = nil
local flingFloatStroke = nil

----------------------------------------------------------------
-- TRẠNG THÁI SỐNG + DỌN DẸP
-- Mọi vòng lặp của hub đều chạy bằng `while HUB.running do`, nhờ vậy
-- cleanup chỉ cần đặt cờ này về false là toàn bộ vòng lặp tự dừng.
----------------------------------------------------------------
local HUB = {
    version = "1.0.0",
    running = true,
    startedAt = os.clock(),
}
local NekoCleanupFn = nil

-- Nếu script được chạy lại mà bản cũ chưa dọn, dọn bản cũ trước.
do
    local okGenv, genv = pcall(function() return getgenv() end)
    if okGenv and type(genv) == "table" and type(genv.NekoHubCleanup) == "function" then
        pcall(genv.NekoHubCleanup)
    end
end

-- ============================================================
-- NekoHub · module: src/core/anti_afk.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- CHỐNG AFK
----------------------------------------------------------------
LocalPlayer.Idled:Connect(function()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new(0, 0))
    end)
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 2, true, game, 1)
        task.wait(0.05)
        VirtualInputManager:SendMouseButtonEvent(0, 0, 2, false, game, 1)
    end)
end)

task.spawn(function()
    while HUB.running do
        task.wait(300)
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end
end)

-- ============================================================
-- NekoHub · module: src/core/game_hooks.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- HOOK HỆ THỐNG GAME (DASH / ATTACK / RAGDOLL)
----------------------------------------------------------------
local setUpval = debug.setupvalue or setupvalue
local getUpvals = debug.getupvalues or getupvalues

local origChargesUpvalIdx = nil
local origChargesUpvalVal = 1
local origCooldownUpvalIdx = nil
local origCooldownUpvalVal = 1
local origDashUpvalsSaved = false

local function saveOrigDashUpvals(dashCtrl)
    if origDashUpvalsSaved or not dashCtrl or not getUpvals then return end
    pcall(function()
        if dashCtrl.GetCharges then
            for idx, val in pairs(getUpvals(dashCtrl.GetCharges)) do
                if type(val) == "number" then
                    origChargesUpvalIdx = idx
                    origChargesUpvalVal = val
                end
            end
        end
        if dashCtrl.GetCooldown then
            for idx, val in pairs(getUpvals(dashCtrl.GetCooldown)) do
                if type(val) == "number" then
                    origCooldownUpvalIdx = idx
                    origCooldownUpvalVal = val
                end
            end
        end
        origDashUpvalsSaved = true
    end)
end

local function resetDashState(dashCtrl)
    if not dashCtrl or not setUpval or not getUpvals then return end
    saveOrigDashUpvals(dashCtrl)
    pcall(function()
        if dashCtrl.GetCharges then
            for idx, val in pairs(getUpvals(dashCtrl.GetCharges)) do
                if type(val) == "number" then
                    setUpval(dashCtrl.GetCharges, idx, 999)
                end
            end
        end
        if dashCtrl.GetCooldown then
            for idx, val in pairs(getUpvals(dashCtrl.GetCooldown)) do
                if type(val) == "number" and val > 0 then
                    setUpval(dashCtrl.GetCooldown, idx, 0)
                end
            end
        end
    end)
end

local function restoreDashState(dashCtrl)
    if not dashCtrl or not setUpval then return end
    pcall(function()
        if dashCtrl.GetCharges and origChargesUpvalIdx then
            setUpval(dashCtrl.GetCharges, origChargesUpvalIdx, origChargesUpvalVal)
        end
        if dashCtrl.GetCooldown and origCooldownUpvalIdx then
            setUpval(dashCtrl.GetCooldown, origCooldownUpvalIdx, origCooldownUpvalVal)
        end
    end)
end

-- Gán thật trong khối PORTAL GUARD; stub ở đây để các vòng lặp chạy sớm
-- (task.spawn ngay khi load) không gọi phải nil.
local tpInsidePortal = function() return false end
local tpAvoidPortal = function(pos) return pos, false end
local tpIsPosNearPortal = function() return false end
local tpIsNearPortal = function() return false end
local tpNoteDest = function() end

-- Khối PORTAL GUARD được đặt trong do...end để nhả slot biến cục bộ:
-- main chunk của file này đã sát trần 200 register của Luau, vượt là cả
-- script không compile và menu không hiện.
local tpRestorePortalTouch = nil
local tpScanPortals = nil
local tpPortalReady = nil
local tpFlingHitsPortal = nil

local restoreAllDash = nil
local restoreAllGameHooks = nil
local AbilityControllerMod = nil
local CasterBusyMod = nil
local RegistryMod = nil
local DashControllerMod = nil
local singleTargetChar = nil
local currentAutoKillChar = nil
local aimlockTargetChar = nil
local aimlockFloatBtn = nil
local aimlockFloatStroke = nil
local voidTPFloatBtn = nil
local voidTPFloatStroke = nil
local getAutoAttackTarget = nil
local lastSkillUseTick = 0
local currentSkillEndTime = 0
local activeSkillTrack = nil
local voidTargetCF = CFrame.new(-50.93, 397.96, -133.75)
local susanooVoidCF = CFrame.new(145.42, 325.06, -309.92)
local voidTPActive = false
local voidTPSafeCF = nil

local function triggerVoidTP()
    if voidTPActive then return end
    task.spawn(function()
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local spot = susanooVoidCF
        local safe = hrp.CFrame
        if tpAvoidPortal then
            local p = tpAvoidPortal(spot.Position)
            if p and p ~= spot.Position then spot = CFrame.new(p) * (spot - spot.Position) end
            local q = tpAvoidPortal(safe.Position)
            if q and q ~= safe.Position then safe = CFrame.new(q) * (safe - safe.Position) end
            if tpInsidePortal(spot.Position) or tpInsidePortal(safe.Position) then return end
        end
        voidTPSafeCF = safe
        voidTPActive = true
        local startTime = os.clock()
        while voidTPActive and os.clock() - startTime < 5 do
            local c = LocalPlayer.Character
            local h = c and c:FindFirstChild("HumanoidRootPart")
            if h then
                h.CFrame = spot
                h.AssemblyLinearVelocity = Vector3.zero
                h.AssemblyAngularVelocity = Vector3.zero
            end
            task.wait(0.03)
        end
        for _ = 1, 10 do
            local c = LocalPlayer.Character
            local h = c and c:FindFirstChild("HumanoidRootPart")
            if h and voidTPSafeCF then
                h.CFrame = voidTPSafeCF + Vector3.new(0, 5, 0)
                h.AssemblyLinearVelocity = Vector3.zero
                h.AssemblyAngularVelocity = Vector3.zero
            end
            task.wait(0.03)
        end
        voidTPActive = false
    end)
end

local function isUsingSkill()
    local now = os.clock()
    if now - lastSkillUseTick < 0.45 then return true end
    if activeSkillTrack and activeSkillTrack.IsPlaying then
        if now - lastSkillUseTick < 3.5 then
            return true
        else
            activeSkillTrack = nil
        end
    end
    if now < currentSkillEndTime then return true end
    return false
end

local function isCombatActive()
    return Config.AutoKill or Config.TargetKill or singleTargetChar ~= nil
end

local function isAntiRagdollActive()
    return Config.AntiRagdoll or Config.AutoKill or Config.ClickKillPlayer
end

local function isAntiVoidActive()
    return Config.AntiVoid or Config.AutoKill or Config.ClickKillPlayer
end

local cachedPrimaryAbilityId = nil
local lastMovesetName = nil
local punchAbilityCache = {}
local cachedAnimator = nil
local cachedCharacter = nil
local hookedAnimators = {}

local function hookAnimator(anim)
    if not anim or hookedAnimators[anim] then return end
    hookedAnimators[anim] = true
    anim.AnimationPlayed:Connect(function(track)
        local now = os.clock()
        if now - lastSkillUseTick < 0.4 then
            local name = track.Name and track.Name:lower() or ""
            local aObj = track.Animation
            local aName = aObj and aObj.Name and aObj.Name:lower() or ""
            if not name:find("dash") and not aName:find("dash") and not name:find("walk") and not name:find("run") and not name:find("idle") then
                activeSkillTrack = track
            end
        end
    end)
end

local function getAnimator()
    local char = LocalPlayer.Character
    if not char then
        cachedAnimator = nil
        cachedCharacter = nil
        return nil
    end
    if char == cachedCharacter and cachedAnimator and cachedAnimator.Parent then
        return cachedAnimator
    end
    cachedCharacter = char
    local hum = char:FindFirstChildOfClass("Humanoid")
    cachedAnimator = hum and hum:FindFirstChildOfClass("Animator")
    if cachedAnimator then hookAnimator(cachedAnimator) end
    return cachedAnimator
end

local function getPrimaryAbilityId()
    if not RegistryMod then return nil end
    local movesetName = LocalPlayer:GetAttribute("Moveset")
    if not movesetName and LocalPlayer.Character then
        movesetName = LocalPlayer.Character:GetAttribute("Moveset")
    end
    if not movesetName then return nil end
    if movesetName == lastMovesetName and cachedPrimaryAbilityId then
        return cachedPrimaryAbilityId
    end
    lastMovesetName = movesetName
    table.clear(punchAbilityCache)
    local moveset = RegistryMod.GetMoveset and RegistryMod.GetMoveset(movesetName)
    if moveset and moveset.Abilities and moveset.Abilities[1] then
        cachedPrimaryAbilityId = moveset.Abilities[1].Id
        return cachedPrimaryAbilityId
    end
    return nil
end

local function stopExcessActionTracks()
    local animator = getAnimator()
    if not animator then return end
    local playing = animator:GetPlayingAnimationTracks()
    for _, track in ipairs(playing) do
        local name = track.Name and track.Name:lower() or ""
        local anim = track.Animation
        local animName = anim and anim.Name and anim.Name:lower() or ""
        if not name:find("dash") and not animName:find("dash") then
            if track.Priority and track.Priority.Value >= Enum.AnimationPriority.Action.Value then
                track:Stop(0)
            end
        end
    end
end

local lastAttackTick = 0
local ATTACK_INTERVAL = 0.01

local function doAttack(aid)
    if isUsingSkill() then return end
    aid = aid or getPrimaryAbilityId()
    if not (aid and AbilityControllerMod) then return end
    local now = os.clock()
    local interval = Config.FastAttack and ATTACK_INTERVAL or 0.35
    if now - lastAttackTick < interval then return end
    lastAttackTick = now
    pcall(function()
        if Config.FastAttack then
            stopExcessActionTracks()
            if CasterBusyMod then CasterBusyMod.Release() end
        end
        AbilityControllerMod.Activate(aid)
    end)
end

local function isPunchAbility(res, ability, id)
    local checkId = id or (type(ability) == "string" and ability) or (type(ability) == "table" and ability.Id)
    if checkId and punchAbilityCache[checkId] ~= nil then
        return punchAbilityCache[checkId]
    end
    local primId = getPrimaryAbilityId()
    if checkId and primId and checkId == primId then
        if checkId then punchAbilityCache[checkId] = true end
        return true
    end
    if type(res) == "table" and (res.Kind == "Attack" or res.Name == "Attack") then
        if checkId then punchAbilityCache[checkId] = true end
        return true
    end
    if type(ability) == "table" then
        if ability.Kind == "Attack" or ability.Name == "Attack" then
            if checkId then punchAbilityCache[checkId] = true end
            return true
        end
        if ability.Config and type(ability.Config) == "table" and (ability.Config.Kind == "Attack" or ability.Config.Name == "Attack") then
            if checkId then punchAbilityCache[checkId] = true end
            return true
        end
        if primId and ability.Id == primId then
            if checkId then punchAbilityCache[checkId] = true end
            return true
        end
    end
    if type(ability) == "string" and primId and ability == primId then
        punchAbilityCache[ability] = true
        return true
    end
    if RegistryMod and RegistryMod.GetAbilityById and checkId then
        local ab = RegistryMod.GetAbilityById(checkId)
        if ab then
            if ab.Kind == "Attack" or ab.Name == "Attack" or (ab.Config and (ab.Config.Kind == "Attack" or ab.Config.Name == "Attack")) then
                punchAbilityCache[checkId] = true
                return true
            end
        end
    end
    if checkId then punchAbilityCache[checkId] = false end
    return false
end

task.spawn(function()
    pcall(function()
        local Shared = ReplicatedStorage:WaitForChild("Shared", 5)
        if Shared then
            local AbilityController = require(Shared:WaitForChild("Client"):WaitForChild("AbilityController"))
            local CasterBusy = require(Shared:WaitForChild("Client"):WaitForChild("CasterBusy"))
            local Overrides = require(Shared:WaitForChild("Abilities"):WaitForChild("Overrides"))
            local DashController = require(Shared:WaitForChild("Client"):WaitForChild("DashController"))
            local Controls = require(Shared:WaitForChild("Client"):WaitForChild("Controls"))
            local GameConfig = require(Shared:WaitForChild("Config"))
            local Registry = require(Shared:WaitForChild("Abilities"):WaitForChild("Registry"))
            local RagdollUtil = require(Shared:WaitForChild("Util"):WaitForChild("RagdollUtil"))
            local RagdollCancelCtrl = require(Shared:WaitForChild("Client"):WaitForChild("RagdollCancelController"))
            local Network = require(Shared:WaitForChild("Network"))
            AbilityControllerMod = AbilityController
            CasterBusyMod = CasterBusy
            RegistryMod = Registry
            DashControllerMod = DashController

            local oldActivate = AbilityController.Activate
            AbilityController.Activate = function(id)
                local isPunch = isPunchAbility(nil, nil, id)
                if not isPunch then
                    lastSkillUseTick = os.clock()
                    local castDur = 0.8
                    if RegistryMod and RegistryMod.GetAbilityById then
                        pcall(function()
                            local ab = RegistryMod.GetAbilityById(id)
                            if type(ab) == "table" then
                                local d = ab.Duration or (ab.Config and ab.Config.Duration) or ab.CastTime or (ab.Config and ab.Config.CastTime) or ab.HoldTime or (ab.Config and ab.HoldTime) or (ab.Config and ab.Config.MaxDuration)
                                if type(d) == "number" and d > 0 then castDur = d end
                            end
                        end)
                    end
                    currentSkillEndTime = os.clock() + castDur
                end
                if Config.FastAttack and not isUsingSkill() and isPunch then
                    stopExcessActionTracks()
                    pcall(function() CasterBusy.Release() end)
                end
                return oldActivate(id)
            end

            local oldRelease = CasterBusy.Release
            if oldRelease then
                CasterBusy.Release = function(...)
                    if os.clock() - lastSkillUseTick > 0.3 then
                        currentSkillEndTime = 0
                        activeSkillTrack = nil
                        if voidTPActive then voidTPActive = false end
                    end
                    return oldRelease(...)
                end
            end

            local cachedPunchConfig = nil
            local lastPunchRes = nil
            local oldConfig = Overrides.Config
            Overrides.Config = function(player, ability)
                local res = oldConfig(player, ability)
                if Config.FastAttack and type(res) == "table" and isPunchAbility(res, ability, nil) then
                    if res ~= lastPunchRes or not cachedPunchConfig then
                        lastPunchRes = res
                        cachedPunchConfig = {}
                        for k, v in pairs(res) do cachedPunchConfig[k] = v end
                        cachedPunchConfig.Cooldown = 0
                    end
                    return cachedPunchConfig
                end
                return res
            end

            local origDashCooldown = GameConfig.Dash and GameConfig.Dash.Cooldown or 1
            local origDashCharges = GameConfig.Dash and GameConfig.Dash.Charges or 1
            local movesetOrigData = {}

            restoreAllDash = function()
                if GameConfig and GameConfig.Dash then
                    GameConfig.Dash.Cooldown = origDashCooldown
                    GameConfig.Dash.Charges = origDashCharges
                end
                for m, data in pairs(movesetOrigData) do
                    if data then
                        m.DashRefill = data.DashRefill
                        m.Dashes = data.Dashes
                    end
                end
                if DashControllerMod then restoreDashState(DashControllerMod) end
            end

            local oldGetMoveset = Registry.GetMoveset
            Registry.GetMoveset = function(name)
                local m = oldGetMoveset(name)
                if m then
                    if not movesetOrigData[m] then
                        movesetOrigData[m] = { DashRefill = m.DashRefill, Dashes = m.Dashes }
                    end
                    if Config.DashNoCooldown then
                        m.DashRefill = 0.001
                        m.Dashes = 999
                    else
                        m.DashRefill = movesetOrigData[m].DashRefill
                        m.Dashes = movesetOrigData[m].Dashes
                    end
                end
                return m
            end

            local oldGetDashCooldown = DashController.GetCooldown
            local lastNormalDashTick = 0

            DashController.GetCooldown = function(...)
                if Config.DashNoCooldown then return 0, 0 end
                return oldGetDashCooldown(...)
            end

            local function isNormalCooldownActive()
                if Config.DashNoCooldown then return false end
                local cd = 0
                if oldGetDashCooldown then
                    local s, r = pcall(oldGetDashCooldown)
                    if s and type(r) == "number" then cd = r end
                end
                if cd > 0.05 then return true end
                local baseCD = (GameConfig.Dash and GameConfig.Dash.Cooldown) or origDashCooldown or 1
                if os.clock() - lastNormalDashTick < baseCD then return true end
                return false
            end

            local oldIsDashLocked = Controls.IsDashLocked
            if oldIsDashLocked then
                Controls.IsDashLocked = function(...)
                    if Config.DashNoCooldown then return false end
                    if isNormalCooldownActive() then return true end
                    return oldIsDashLocked(...)
                end
            end

            local oldIsDashing = Controls.IsDashing
            if oldIsDashing then
                Controls.IsDashing = function(...)
                    if Config.DashNoCooldown then return false end
                    return oldIsDashing(...)
                end
            end

            local lastDashTick = 0
            local oldTryDash = DashController.TryDash
            DashController.TryDash = function(...)
                if not Config.DashNoCooldown then
                    if isNormalCooldownActive() then return false end
                    if GameConfig.Dash then
                        GameConfig.Dash.Cooldown = origDashCooldown
                        GameConfig.Dash.Charges = origDashCharges
                    end
                    restoreDashState(DashController)
                    local res = oldTryDash(...)
                    if res then lastNormalDashTick = os.clock() end
                    return res
                end

                local now = os.clock()
                if now - lastDashTick < 0.08 then return false end
                lastDashTick = now
                if GameConfig.Dash then
                    GameConfig.Dash.Cooldown = 0
                    GameConfig.Dash.Charges = 999
                end
                resetDashState(DashController)
                pcall(function() CasterBusy.Release() end)
                local res = oldTryDash(...)
                if Config.DashNoCooldown then resetDashState(DashController) end
                return res
            end

            local oldIsRagdolled = RagdollUtil.IsRagdolled
            RagdollUtil.IsRagdolled = function(char)
                if (isAntiRagdollActive() or TP.enabled) and char == LocalPlayer.Character then return false end
                return oldIsRagdolled(char)
            end

            local oldIsIncapacitated = RagdollUtil.IsIncapacitated
            RagdollUtil.IsIncapacitated = function(char)
                if (isAntiRagdollActive() or TP.enabled) and char == LocalPlayer.Character then return false end
                return oldIsIncapacitated(char)
            end

            local oldSetState = RagdollUtil.SetState
            RagdollUtil.SetState = function(char, state)
                if (isAntiRagdollActive() or TP.enabled) and char == LocalPlayer.Character and state == "Ragdoll" then
                    return oldSetState(char, "None")
                end
                return oldSetState(char, state)
            end

            local oldAttempt = RagdollCancelCtrl.Attempt
            RagdollCancelCtrl.Attempt = function(...)
                if isAntiRagdollActive() or TP.enabled then
                    pcall(function() Network.Combat.packets.RagdollCancel.send({ Active = true }) end)
                    return true
                end
                return oldAttempt(...)
            end

            CollectionService:GetInstanceAddedSignal("BG_RagdollActive"):Connect(function(char)
                if (isAntiRagdollActive() or TP.enabled) and char == LocalPlayer.Character then
                    task.defer(function()
                        CollectionService:RemoveTag(char, "BG_RagdollActive")
                        local hum = char:FindFirstChildOfClass("Humanoid")
                        if hum then
                            hum.PlatformStand = false
                            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
                        end
                        pcall(function() Network.Combat.packets.RagdollCancel.send({ Active = true }) end)
                    end)
                end
            end)

            -- Trả toàn bộ hàm của game về bản gốc. Chỉ trả khi hàm hiện tại
            -- đúng là hàm của hub, tránh đè lên script khác hook sau mình.
            restoreAllGameHooks = function()
                local function restore(tbl, key, original)
                    if not tbl or not original then return end
                    pcall(function()
                        if tbl[key] ~= original then return end
                        tbl[key] = original
                    end)
                end
                restore(AbilityController, "Activate", oldActivate)
                restore(CasterBusy, "Release", oldRelease)
                restore(Overrides, "Config", oldConfig)
                restore(Registry, "GetMoveset", oldGetMoveset)
                restore(DashController, "GetCooldown", oldGetDashCooldown)
                restore(DashController, "TryDash", oldTryDash)
                restore(Controls, "IsDashLocked", oldIsDashLocked)
                restore(Controls, "IsDashing", oldIsDashing)
                restore(RagdollUtil, "IsRagdolled", oldIsRagdolled)
                restore(RagdollUtil, "IsIncapacitated", oldIsIncapacitated)
                restore(RagdollUtil, "SetState", oldSetState)
                restore(RagdollCancelCtrl, "Attempt", oldAttempt)
                if restoreAllDash then pcall(restoreAllDash) end
            end
        end
    end)
end)

-- ============================================================
-- NekoHub · module: src/core/lobby_combat.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- KIỂM TRA SẢNH CHỜ (HỖ TRỢ TELE Ở SẢNH CHỜ / MỌI NƠI)
----------------------------------------------------------------
local cachedLobby = workspace:FindFirstChild("Lobby")

local function isInsideLobby(targetPart)
    if not targetPart then return true end
    local char = targetPart:IsA("Model") and targetPart or targetPart:FindFirstAncestorOfClass("Model")
    if not char then return false end
    local plr = Players:GetPlayerFromCharacter(char)
    if plr then
        local inGame = plr:GetAttribute("InGame")
        if inGame == false then return true end
        if inGame == true then return false end
    end
    if not cachedLobby or not cachedLobby.Parent then
        cachedLobby = workspace:FindFirstChild("Lobby")
    end
    if cachedLobby and char:IsDescendantOf(cachedLobby) then
        return true
    end
    return false
end

local function isBlockedByLobby(targetPart)
    if Config.AllowLobbyTele then return false end
    return isInsideLobby(targetPart)
end

local cachedPlayBtn = nil
local lastPlayClick = 0
local function clickPlayButton()
    local now = os.clock()
    if now - lastPlayClick < 1.2 then return false end
    lastPlayClick = now
    if cachedPlayBtn and cachedPlayBtn.Parent and cachedPlayBtn.Visible and cachedPlayBtn.AbsoluteSize.X > 0 and cachedPlayBtn.AbsoluteSize.Y > 0 then
        local btn = cachedPlayBtn
        if firesignal then
            pcall(function() firesignal(btn.MouseButton1Down) end)
            pcall(function() firesignal(btn.MouseButton1Click) end)
            pcall(function() firesignal(btn.Activated) end)
            pcall(function() firesignal(btn.MouseButton1Up) end)
        end
        if getconnections then
            for _, sig in ipairs({"Activated", "MouseButton1Click", "MouseButton1Up"}) do
                pcall(function()
                    for _, c in ipairs(getconnections(btn[sig])) do c:Fire() end
                end)
            end
        end
        pcall(function()
            local center = btn.AbsolutePosition + (btn.AbsoluteSize / 2)
            local inset = GuiService:GetGuiInset()
            VirtualInputManager:SendMouseButtonEvent(center.X, center.Y + inset.Y, 0, true, game, 1)
            task.wait(0.05)
            VirtualInputManager:SendMouseButtonEvent(center.X, center.Y + inset.Y, 0, false, game, 1)
        end)
        return true
    end

    local pGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
    if not pGui then return false end
    for _, obj in ipairs(pGui:GetDescendants()) do
        if obj.Name == "PlayButton" or obj.Name == "Play" or (obj:IsA("TextButton") and obj.Text:lower():find("play")) then
            local btn = obj:IsA("GuiButton") and obj or obj:FindFirstChildWhichIsA("GuiButton", true)
            if btn and btn.Visible and btn.AbsoluteSize.X > 0 and btn.AbsoluteSize.Y > 0 then
                cachedPlayBtn = btn
                if firesignal then
                    pcall(function() firesignal(btn.MouseButton1Down) end)
                    pcall(function() firesignal(btn.MouseButton1Click) end)
                    pcall(function() firesignal(btn.Activated) end)
                    pcall(function() firesignal(btn.MouseButton1Up) end)
                end
                if getconnections then
                    for _, sig in ipairs({"Activated", "MouseButton1Click", "MouseButton1Up"}) do
                        pcall(function()
                            for _, c in ipairs(getconnections(btn[sig])) do c:Fire() end
                        end)
                    end
                end
                pcall(function()
                    local center = btn.AbsolutePosition + (btn.AbsoluteSize / 2)
                    local inset = GuiService:GetGuiInset()
                    VirtualInputManager:SendMouseButtonEvent(center.X, center.Y + inset.Y, 0, true, game, 1)
                    task.wait(0.05)
                    VirtualInputManager:SendMouseButtonEvent(center.X, center.Y + inset.Y, 0, false, game, 1)
                end)
                return true
            end
        end
    end
    return false
end

-- CanCollide chỉ được áp lại khi chế độ đổi hoặc danh sách bộ phận vừa làm mới,
-- không ghi lại toàn bộ mỗi physics step. Giá trị gốc được lưu lại để
-- cleanup trả về đúng trạng thái ban đầu.
local colliderCache = { char = nil, parts = {}, mode = nil, refreshAt = 0, orig = setmetatable({}, { __mode = "k" }) }

local function applyColliderMode(mode)
    local char = LocalPlayer.Character
    if not char then return end

    local rebuilt = false
    if colliderCache.char ~= char then
        colliderCache.char = char
        colliderCache.mode = nil
        colliderCache.refreshAt = 0
    end
    if os.clock() >= colliderCache.refreshAt then
        local list = {}
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") then
                list[#list + 1] = d
                if colliderCache.orig[d] == nil then
                    pcall(function() colliderCache.orig[d] = d.CanCollide end)
                end
            end
        end
        colliderCache.parts = list
        colliderCache.refreshAt = os.clock() + 1
        rebuilt = true
    end

    if colliderCache.mode == mode and not rebuilt then return end
    colliderCache.mode = mode
    for _, p in ipairs(colliderCache.parts) do
        if mode == "tp" then
            local core = (p.Name == "HumanoidRootPart" or p.Name == "Torso" or p.Name == "UpperTorso")
            if p.CanCollide ~= core then p.CanCollide = core end
        elseif p.CanCollide then
            p.CanCollide = false
        end
    end
end

-- Trả CanCollide của nhân vật về giá trị ghi được lúc hub bắt đầu sửa.
local function restoreColliders()
    for part, orig in pairs(colliderCache.orig) do
        if part and part.Parent then
            pcall(function() part.CanCollide = orig end)
        end
    end
    colliderCache.orig = setmetatable({}, { __mode = "k" })
    colliderCache.parts = {}
    colliderCache.mode = nil
    colliderCache.char = nil
end

RunService.Stepped:Connect(function()
    if not HUB.running then return end
    if TP.enabled then
        applyColliderMode("tp")
        if tpPrePhysicsStep then tpPrePhysicsStep() end
        return
    end

    if isCombatActive() then
        applyColliderMode("combat")
    else
        colliderCache.mode = nil
    end
end)

RunService.Heartbeat:Connect(function()
    if not HUB.running then return end
    if TP.enabled and tpPostPhysicsStep then
        tpPostPhysicsStep()
    end

    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 then
            if isAntiRagdollActive() and not TP.enabled then
                if hum.PlatformStand then
                    hum.PlatformStand = false
                    hum:ChangeState(Enum.HumanoidStateType.GettingUp)
                end
            end

            if isAntiVoidActive() and not isInsideLobby(hrp) and not voidTPActive then
                local fallenHeight = workspace.FallenPartsDestroyHeight or -500
                if hrp.Position.Y <= 323.52 or hrp.Position.Y < fallenHeight + 60 then
                    local dest = voidTargetCF
                    local safePos = tpAvoidPortal and tpAvoidPortal(dest.Position, 8)
                    if safePos and safePos ~= dest.Position then
                        dest = CFrame.new(safePos) * (dest - dest.Position)
                    end
                    if not tpInsidePortal or not tpInsidePortal(dest.Position) then
                        hrp.CFrame = dest
                        hrp.AssemblyLinearVelocity = Vector3.zero
                        hrp.AssemblyAngularVelocity = Vector3.zero
                        hum.PlatformStand = false
                        hum:ChangeState(Enum.HumanoidStateType.GettingUp)
                    end
                end
            end

            if Config.WalkSpeedEnabled and not TP.enabled then
                if HUB.baseWalkSpeed == nil then
                    local okWs, ws = pcall(function() return hum.WalkSpeed end)
                    if okWs and type(ws) == "number" then HUB.baseWalkSpeed = ws end
                end
                hum.WalkSpeed = Config.WalkSpeed
                if hum.MoveDirection.Magnitude > 0 then
                    local dir = hum.MoveDirection
                    hrp.AssemblyLinearVelocity = Vector3.new(dir.X * Config.WalkSpeed, hrp.AssemblyLinearVelocity.Y, dir.Z * Config.WalkSpeed)
                end
            end
        end
    end
end)

local function getPlayerNames()
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then table.insert(list, p.Name) end
    end
    return list
end

local npcCache = setmetatable({}, { __mode = "k" })

local function registerNPC(model)
    if not model or not model:IsA("Model") then return end
    if model == LocalPlayer.Character then return end
    if Players:GetPlayerFromCharacter(model) then return end
    local hum = model:FindFirstChildOfClass("Humanoid")
    local hrp = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
    if hum and hrp then npcCache[model] = true end
end

for _, desc in ipairs(workspace:GetDescendants()) do
    if desc:IsA("Humanoid") and desc.Parent and desc.Parent:IsA("Model") then
        registerNPC(desc.Parent)
    end
end

workspace.DescendantAdded:Connect(function(desc)
    if desc:IsA("Humanoid") and desc.Parent and desc.Parent:IsA("Model") then
        registerNPC(desc.Parent)
    elseif desc:IsA("Model") then
        task.defer(function() registerNPC(desc) end)
    end
end)

local function getAutoKillTarget()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end

    local bestTarget = nil
    local bestDist = math.huge

    local function checkTarget(tChar)
        if tChar and tChar ~= char and tChar.Parent then
            local tHum = tChar:FindFirstChildOfClass("Humanoid")
            local tHrp = tChar:FindFirstChild("HumanoidRootPart") or tChar:FindFirstChild("Torso") or tChar:FindFirstChild("UpperTorso")
            if tHum and tHrp and tHum.Health > 0 and not isBlockedByLobby(tHrp)
                and not tpInsidePortal(tHrp.Position) then
                local dist = (tHrp.Position - hrp.Position).Magnitude
                if dist < bestDist then
                    bestDist = dist
                    bestTarget = tChar
                end
            end
        end
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then checkTarget(player.Character) end
    end
    return bestTarget
end

getAutoAttackTarget = function(customRange)
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp or isBlockedByLobby(hrp) then return nil end

    local maxRange = customRange or ((tonumber(Config.AttackDistance) or 7) + 5)
    local bestTarget = nil
    local bestDist = maxRange

    local function checkTarget(tChar)
        if tChar and tChar ~= char and tChar.Parent then
            local tHum = tChar:FindFirstChildOfClass("Humanoid")
            local tHrp = tChar:FindFirstChild("HumanoidRootPart") or tChar:FindFirstChild("Torso") or tChar:FindFirstChild("UpperTorso")
            if tHum and tHrp and tHum.Health > 0 and not isBlockedByLobby(tHrp)
                and not tpInsidePortal(tHrp.Position) then
                local dist = (tHrp.Position - hrp.Position).Magnitude
                if dist <= bestDist then
                    bestDist = dist
                    bestTarget = tChar
                end
            end
        end
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then checkTarget(player.Character) end
    end
    for npc in pairs(npcCache) do checkTarget(npc) end
    return bestTarget
end

local function executeAttackUnder(target)
    if not target then return end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (char and hrp and hum and hum.Health > 0) then return end

    local tHum = target:FindFirstChildOfClass("Humanoid")
    local tHrp = target:FindFirstChild("HumanoidRootPart")
    if tHum and tHrp and tHum.Health > 0 and not isBlockedByLobby(tHrp) then
        local targetPos = tHrp.Position
        -- Mục tiêu đứng trong vùng cổng thì không áp sát được: chạm cổng là
        -- bị đưa sang chế độ khác, nên bỏ qua thay vì dịch vào.
        if tpInsidePortal(targetPos) then return end
        local dist = tonumber(Config.AttackDistance) or 7
        local dest
        if Config.AttackPosition == "Behind" then
            local behindPos = targetPos - (tHrp.CFrame.LookVector * dist)
            dest = CFrame.lookAt(behindPos, targetPos)
        elseif Config.AttackPosition == "Above" then
            local abovePos = targetPos + Vector3.new(0, dist, 0)
            local forward = tHrp.CFrame.LookVector * Vector3.new(1, 0, 1)
            forward = (forward.Magnitude > 0.01) and forward.Unit or Vector3.new(0, 0, -1)
            dest = CFrame.lookAt(abovePos, targetPos, forward)
        else
            local underPos = targetPos - Vector3.new(0, dist, 0)
            local lookPos = targetPos + (tHrp.CFrame.LookVector * 0.1)
            dest = CFrame.lookAt(underPos, lookPos)
        end
        if tpInsidePortal(dest.Position) then return end
        hrp.CFrame = dest
        tpNoteDest(dest.Position)
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero

        local aid = getPrimaryAbilityId()
        if aid then doAttack(aid) end
    end
end

UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if not Config.ClickKillPlayer then return end
    if singleTargetChar ~= nil then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        local mouse = LocalPlayer:GetMouse()
        local target = mouse and mouse.Target
        if target then
            local model = target:FindFirstAncestorOfClass("Model")
            if model and model ~= LocalPlayer.Character then
                local plr = Players:GetPlayerFromCharacter(model)
                if plr then
                    local hum = model:FindFirstChildOfClass("Humanoid")
                    local hrp = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
                    if hum and hrp and hum.Health > 0 and not isBlockedByLobby(hrp) then
                        singleTargetChar = model
                        executeAttackUnder(model)
                    end
                end
            end
        end
    end
end)

local mobileAttackHolding = false
local lastHookedAttackBtn = nil
local activeAttackTouch = nil
local cachedAttackBtn = nil

local function getMobileAttackButton()
    if cachedAttackBtn and cachedAttackBtn.Parent then return cachedAttackBtn end
    local pGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
    if not pGui then return nil end
    local mainUI = pGui:FindFirstChild("MainUI")
    local hud = mainUI and mainUI:FindFirstChild("HUD")
    if not hud then return nil end
    local mobileHud = hud:FindFirstChild("MobileHUD")
    if mobileHud then
        local btn = mobileHud:FindFirstChild("Attack")
        if btn then cachedAttackBtn = btn; return btn end
    end
    local abilities = hud:FindFirstChild("Abilities")
    local abilityButtons = abilities and abilities:FindFirstChild("AbilityButtons")
    if abilityButtons then
        local btn = abilityButtons:FindFirstChild("Attack")
        if btn then cachedAttackBtn = btn; return btn end
    end
    return nil
end

local function hookMobileAttackButton()
    local btn = getMobileAttackButton()
    if not btn or btn == lastHookedAttackBtn then return btn end
    lastHookedAttackBtn = btn
    btn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            mobileAttackHolding = true
            if Config.FastAttack and LocalPlayer:GetAttribute("InGame") ~= false and not isUsingSkill() then
                doAttack()
            end
        end
    end)
    btn.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            mobileAttackHolding = false
            activeAttackTouch = nil
        end
    end)
    return btn
end

UserInputService.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch then
        local btn = getMobileAttackButton()
        if btn and btn.Visible then
            local bPos = btn.AbsolutePosition
            local bSize = btn.AbsoluteSize
            local p = input.Position
            if p.X >= bPos.X and p.X <= (bPos.X + bSize.X) and p.Y >= bPos.Y and p.Y <= (bPos.Y + bSize.Y) then
                activeAttackTouch = input
                mobileAttackHolding = true
                if Config.FastAttack and LocalPlayer:GetAttribute("InGame") ~= false and not isUsingSkill() then
                    doAttack()
                end
            end
        end
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch and input == activeAttackTouch then
        activeAttackTouch = nil
        mobileAttackHolding = false
    end
end)

local function isAttackButtonPressed()
    local btn = hookMobileAttackButton()
    if btn and btn.Visible then
        if mobileAttackHolding then return true end
        if not UserInputService.TouchEnabled and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            return true
        end
        return false
    end
    return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
end

task.spawn(function()
    while HUB.running do
        task.wait(0.02)
        if singleTargetChar ~= nil then
            local tHum = singleTargetChar:FindFirstChildOfClass("Humanoid")
            local tHrp = singleTargetChar:FindFirstChild("HumanoidRootPart")
            if not singleTargetChar.Parent or not tHum or not tHrp or tHum.Health <= 0 or isBlockedByLobby(tHrp) then
                singleTargetChar = nil
            else
                executeAttackUnder(singleTargetChar)
            end
        elseif Config.TargetKill and Config.TargetPlayer and Config.TargetPlayer ~= "" then
            local targetPlr = Players:FindFirstChild(Config.TargetPlayer)
            if targetPlr and targetPlr.Character then
                local tHum = targetPlr.Character:FindFirstChildOfClass("Humanoid")
                local tHrp = targetPlr.Character:FindFirstChild("HumanoidRootPart")
                if tHum and tHrp and tHum.Health > 0 and not isBlockedByLobby(tHrp) then
                    executeAttackUnder(targetPlr.Character)
                end
            end
        elseif Config.AutoKill then
            local char = LocalPlayer.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if char and hrp then
                if currentAutoKillChar then
                    local tHum = currentAutoKillChar:FindFirstChildOfClass("Humanoid")
                    local tHrp = currentAutoKillChar:FindFirstChild("HumanoidRootPart")
                    if not currentAutoKillChar.Parent or not tHum or not tHrp or tHum.Health <= 0 or isBlockedByLobby(tHrp) then
                        currentAutoKillChar = nil
                    end
                end
                if not currentAutoKillChar then
                    currentAutoKillChar = getAutoKillTarget()
                end
                if currentAutoKillChar then
                    executeAttackUnder(currentAutoKillChar)
                else
                    if isBlockedByLobby(hrp) then
                        clickPlayButton()
                    end
                end
            end
        else
            if Config.AutoAttack and LocalPlayer:GetAttribute("InGame") ~= false and not isUsingSkill() then
                local autoTarget = getAutoAttackTarget()
                if autoTarget then
                    local tHrp = autoTarget:FindFirstChild("HumanoidRootPart")
                    local char = LocalPlayer.Character
                    local hrp = char and char:FindFirstChild("HumanoidRootPart")
                    if hrp and tHrp then
                        hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(tHrp.Position.X, hrp.Position.Y, tHrp.Position.Z))
                    end
                    doAttack()
                end
            end
            if Config.FastAttack and LocalPlayer:GetAttribute("InGame") ~= false and not isUsingSkill() then
                local char = LocalPlayer.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 and isAttackButtonPressed() then
                    doAttack()
                end
            end
        end
    end
end)

-- ============================================================
-- NekoHub · module: src/core/esp.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- ESP & INFINITE JUMP
----------------------------------------------------------------
local function clearPlayerESP()
    for _, player in ipairs(Players:GetPlayers()) do
        local char = player.Character
        if char then
            local head = char:FindFirstChild("Head")
            if head then
                local esp = head:FindFirstChild("AnonyESP")
                if esp then esp:Destroy() end
            end
            local chams = char:FindFirstChild("AnonyChams")
            if chams then chams:Destroy() end
        end
    end
end

local function updateESP()
    if not Config.ESPEnabled then return end
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local char = player.Character
            if char and char:FindFirstChild("Head") and char:FindFirstChild("Humanoid") then
                local hum = char.Humanoid
                local head = char.Head
                local esp = head:FindFirstChild("AnonyESP")
                local chams = char:FindFirstChild("AnonyChams")

                if hum.Health > 0 then
                    if not esp then
                        esp = Instance.new("BillboardGui")
                        esp.Name = "AnonyESP"
                        esp.Adornee = head
                        esp.Size = UDim2.new(0, 240, 0, 40)
                        esp.StudsOffset = Vector3.new(0, 2.5, 0)
                        esp.AlwaysOnTop = true
                        esp.MaxDistance = math.huge
                        local text = Instance.new("TextLabel")
                        text.Name = "NameText"
                        text.Parent = esp
                        text.Size = UDim2.new(1, 0, 1, 0)
                        text.BackgroundTransparency = 1
                        text.TextScaled = false
                        text.TextSize = 14
                        ApplyFont(text, Enum.FontWeight.Bold)
                        text.TextColor3 = Color3.fromRGB(255, 255, 255)
                        text.TextStrokeTransparency = 0
                        text.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
                        text.RichText = true
                        text.TextXAlignment = Enum.TextXAlignment.Center
                        esp.Parent = head
                    end

                    local teamColor = Color3.fromRGB(255, 255, 255)
                    if player.Team and player.Team.TeamColor then
                        teamColor = player.Team.TeamColor.Color
                    end
                    local nameHex = string.format("#%02x%02x%02x", math.floor(teamColor.R * 255), math.floor(teamColor.G * 255), math.floor(teamColor.B * 255))
                    local nameStr = string.format('<font color="%s">%s</font>', nameHex, player.DisplayName)
                    local hp = math.floor(hum.Health)
                    local hpPercent = hum.MaxHealth > 0 and (hum.Health / hum.MaxHealth) * 100 or 0
                    local hpColor = hpPercent > 60 and "#00ff00" or hpPercent > 30 and "#ffaa00" or "#ff3300"
                    local fullText = nameStr .. "\n" .. string.format('<font color="%s">%d HP</font>', hpColor, hp)

                    if esp.NameText.Text ~= fullText then esp.NameText.Text = fullText end

                    if not chams then
                        chams = Instance.new("Highlight")
                        chams.Name = "AnonyChams"
                        chams.FillColor = teamColor
                        chams.OutlineColor = teamColor
                        chams.FillTransparency = 0.7
                        chams.OutlineTransparency = 0
                        chams.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                        chams.Parent = char
                    elseif chams.FillColor ~= teamColor then
                        chams.FillColor = teamColor
                        chams.OutlineColor = teamColor
                    end
                else
                    if esp then esp:Destroy() end
                    if chams then chams:Destroy() end
                end
            end
        end
    end
end

local espThrottle = 0
RunService.RenderStepped:Connect(function(dt)
    if not HUB.running then return end
    if not Config.ESPEnabled then return end
    espThrottle = espThrottle + dt
    if espThrottle < 0.1 then return end
    espThrottle = 0
    updateESP()
end)

local touchJumpController = nil
local hookedJumpButtons = {}

local function performInfJump()
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 and Config.InfJump then
            hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end

local function hookJumpButton(btn)
    if not btn or hookedJumpButtons[btn] then return end
    hookedJumpButtons[btn] = true
    local changingVisible = false
    btn:GetPropertyChangedSignal("Visible"):Connect(function()
        if changingVisible then return end
        if Config.InfJump and not btn.Visible then
            changingVisible = true
            btn.Visible = true
            changingVisible = false
        end
    end)
    btn.InputBegan:Connect(function(input)
        if Config.InfJump and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
            performInfJump()
        end
    end)
end

local function getTouchControlFrame()
    local pGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
    local touchGui = pGui and pGui:FindFirstChild("TouchGui")
    return touchGui and touchGui:FindFirstChild("TouchControlFrame")
end

local function syncMobileJumpButton()
    if not Config.InfJump then return end
    if not touchJumpController then
        pcall(function()
            local pScripts = LocalPlayer:FindFirstChildOfClass("PlayerScripts") or LocalPlayer:FindFirstChild("PlayerScripts")
            if pScripts and pScripts:FindFirstChild("PlayerModule") then
                local controls = require(pScripts.PlayerModule):GetControls()
                if controls then touchJumpController = controls.touchJumpController end
            end
        end)
    end
    local frame = getTouchControlFrame()
    if frame then
        local btn = frame:FindFirstChild("JumpButton")
        if btn then
            hookJumpButton(btn)
            btn.Visible = true
        end
    end
    if touchJumpController then
        pcall(function()
            touchJumpController:EnableButton(true)
            if touchJumpController.jumpButton then touchJumpController.jumpButton.Visible = true end
        end)
    end
end

task.spawn(function()
    pcall(function()
        local pScripts = LocalPlayer:FindFirstChildOfClass("PlayerScripts") or LocalPlayer:WaitForChild("PlayerScripts", 5)
        local pMod = pScripts and (pScripts:FindFirstChild("PlayerModule") or pScripts:WaitForChild("PlayerModule", 5))
        local cMod = pMod and (pMod:FindFirstChild("ControlModule") or pMod:WaitForChild("ControlModule", 5))
        local tjMod = cMod and (cMod:FindFirstChild("TouchJump") or cMod:WaitForChild("TouchJump", 5))
        if not tjMod then return end
        local TouchJumpClass = require(tjMod)

        local oldUpdate = TouchJumpClass.UpdateEnabled
        TouchJumpClass.UpdateEnabled = function(self, ...)
            if Config.InfJump then
                self:EnableButton(true)
                if self.jumpButton then
                    self.jumpButton.Visible = true
                    hookJumpButton(self.jumpButton)
                end
                return
            end
            return oldUpdate(self, ...)
        end

        local oldEnableBtn = TouchJumpClass.EnableButton
        TouchJumpClass.EnableButton = function(self, enabled, ...)
            if Config.InfJump and not enabled then
                if not self.jumpButton then self:Create() end
                if self.jumpButton then
                    self.jumpButton.Visible = true
                    hookJumpButton(self.jumpButton)
                end
                return
            end
            local res = oldEnableBtn(self, enabled, ...)
            if self.jumpButton then hookJumpButton(self.jumpButton) end
            return res
        end

        local oldCreate = TouchJumpClass.Create
        TouchJumpClass.Create = function(self, ...)
            local res = oldCreate(self, ...)
            if self.jumpButton then
                hookJumpButton(self.jumpButton)
                if Config.InfJump then self.jumpButton.Visible = true end
            end
            return res
        end

        local controls = require(pMod):GetControls()
        if controls then
            touchJumpController = controls.touchJumpController or controls.controllers[TouchJumpClass]
        end
    end)

    pcall(function()
        local pGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
        if not pGui then return end
        local function watchTouchGui(tg)
            local frame = tg:FindFirstChild("TouchControlFrame") or tg:WaitForChild("TouchControlFrame", 5)
            if frame then
                local btn = frame:FindFirstChild("JumpButton")
                if btn then
                    hookJumpButton(btn)
                    if Config.InfJump then btn.Visible = true end
                end
                frame.ChildAdded:Connect(function(child)
                    if child.Name == "JumpButton" then
                        hookJumpButton(child)
                        if Config.InfJump then child.Visible = true end
                    end
                end)
            end
        end
        local existingTG = pGui:FindFirstChild("TouchGui")
        if existingTG then watchTouchGui(existingTG) end
        pGui.ChildAdded:Connect(function(child)
            if child.Name == "TouchGui" then watchTouchGui(child) end
        end)
    end)
end)

LocalPlayer.CharacterAdded:Connect(function(char)
    cachedPrimaryAbilityId = nil
    lastMovesetName = nil
    cachedAttackBtn = nil
    cachedAnimator = nil
    cachedCharacter = nil
    activeSkillTrack = nil
    currentSkillEndTime = 0
    lastSkillUseTick = 0
    voidTPActive = false
    voidTPSafeCF = nil
    TP.spawnWaitTill = os.clock() + 0.5
    TP.safeReturnCF = nil
    table.clear(punchAbilityCache)
    if DashControllerMod then
        if Config.DashNoCooldown then
            resetDashState(DashControllerMod)
        elseif restoreAllDash then
            restoreAllDash()
        end
    end
    if Config.InfJump then
        task.defer(function()
            syncMobileJumpButton()
            local hum = char:WaitForChild("Humanoid", 3)
            if hum then hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true) end
        end)
    end
end)

UserInputService.JumpRequest:Connect(function() performInfJump() end)

task.spawn(function()
    task.wait(1)
    if Config.InfJump then syncMobileJumpButton() end
end)

-- ============================================================
-- NekoHub · module: src/ui/toast.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- HỆ THỐNG THÔNG BÁO TOAST CUSTOM
----------------------------------------------------------------
local NotifyContainer = nil
local function SendToast(title, content, duration)
    task.spawn(function()
        if not NotifyContainer or not NotifyContainer.Parent then return end
        local dur = duration or 3
        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 50)
        card.BackgroundColor3 = Color3.fromRGB(36, 26, 41)
        card.BackgroundTransparency = 0.08
        card.BorderSizePixel = 0
        card.ClipsDescendants = true
        card.Parent = NotifyContainer
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)

        local stroke = Instance.new("UIStroke", card)
        stroke.Color = Color3.fromRGB(255, 140, 198)
        stroke.Thickness = 1.2
        stroke.Transparency = 0.35

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(0, 3, 1, -12)
        bar.Position = UDim2.new(0, 6, 0, 6)
        bar.BackgroundColor3 = Color3.fromRGB(255, 138, 196)
        bar.BorderSizePixel = 0
        bar.Parent = card
        Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

        local tLbl = Instance.new("TextLabel")
        tLbl.Size = UDim2.new(1, -24, 0, 16)
        tLbl.Position = UDim2.new(0, 16, 0, 6)
        tLbl.BackgroundTransparency = 1
        ApplyFont(tLbl, Enum.FontWeight.Bold)
        tLbl.TextSize = 12
        tLbl.TextColor3 = Color3.fromRGB(255, 150, 205)
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.Text = tostring(title or "NEKO HUB")
        tLbl.Parent = card

        local cLbl = Instance.new("TextLabel")
        cLbl.Size = UDim2.new(1, -24, 0, 22)
        cLbl.Position = UDim2.new(0, 16, 0, 22)
        cLbl.BackgroundTransparency = 1
        ApplyFont(cLbl, Enum.FontWeight.Medium)
        cLbl.TextSize = 12
        cLbl.TextWrapped = true
        cLbl.TextColor3 = Color3.fromRGB(248, 236, 246)
        cLbl.TextXAlignment = Enum.TextXAlignment.Left
        cLbl.Text = tostring(content or "")
        cLbl.Parent = card

        task.wait(dur)
        if card and card.Parent then
            TweenService:Create(card, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
            TweenService:Create(stroke, TweenInfo.new(0.25), { Transparency = 1 }):Play()
            TweenService:Create(tLbl, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
            TweenService:Create(cLbl, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
            task.wait(0.26)
            if card then card:Destroy() end
        end
    end)
end

-- ============================================================
-- NekoHub · module: src/lib/tele_common.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- NEKO HUB · TELE PUSH (ĐỨNG THẲNG 100% + TELE Ở SẢNH CHỜ)
----------------------------------------------------------------
local TP_ORDER = { "Spin", "Tele" }
local tpSyncing = false

local function tpSafe(fn, ...)
    local ok, res = pcall(fn, ...)
    if ok then return res end
    return nil
end

local function tpNotify(msg, dur)
    SendToast("NEKO HUB · TELE PUSH", tostring(msg), dur or 3)
end

-- ============================================================
-- NekoHub · module: src/lib/portal_guard.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- NEKO HUB · PORTAL GUARD
-- Cổng được quét theo ngân sách (BFS chia nhỏ, không quét cả workspace
-- trong một frame) và luôn được né ở MỌI chế độ. "Tele sảnh chờ" chỉ mở
-- khóa vị trí đứng, không tắt né cổng — đây là lỗi bị đẩy sang chế độ khác.
----------------------------------------------------------------
local PORTAL = {
    zones      = {},     -- vùng đã công bố: { pos = Vector3, r = number, hy = number }
    build      = nil,    -- vùng đang dựng trong lần quét hiện tại
    queue      = nil,    -- hàng đợi BFS
    head       = 1,
    nextScan   = 0,
    lastBlock  = 0,
    blocked    = {},     -- part -> CanTouch gốc
    touchParts = {},     -- part có TouchTransmitter được xác định là cổng
    lobby      = nil,
    radius     = 26,
    height     = 35,
    budget     = 900,
    maxZones   = 160,
    scanned    = 0,      -- số instance đã duyệt trong lần quét hiện tại
    nodeCap    = 60000,  -- chặn trần để bản đồ khổng lồ không nuốt RAM
    ready      = false,  -- lần quét đầu đã xong (dù có cổng hay không)
    learned    = {},     -- điểm tele từng bị đưa vào cổng (khóa vĩnh viễn phiên này)
}

do
local PORTAL_NAME_HINTS = {
    "portal", "portalgate", "gateway", "gate", "teleport", "teleporter",
    "warp", "cổng", "cong", "modegate", "modeselect", "chọn chế độ",
}

local PORTAL_TEXT_HINTS = {
    "trận so tài", "so tài", "chế độ", "chọn chế độ", "xếp hạng", "ranked",
    "duel", "match", "arena", "mode", "chơi", "play", "vào trận", "enter",
    "join", "dễ", "khó", "thường", "trung bình", "1v1", "2v2",
}

tpRestorePortalTouch = function()
    for part, origTouch in pairs(PORTAL.blocked) do
        if part and part.Parent then
            tpSafe(function() part.CanTouch = origTouch end)
        end
    end
    PORTAL.blocked = {}
end

local function pgNameIsPortalish(name)
    local n = tostring(name or ""):lower()
    if n == "" then return false end
    for _, kw in ipairs(PORTAL_NAME_HINTS) do
        if n:find(kw, 1, true) then return true end
    end
    return false
end

local function pgAncestorPortalish(inst)
    local node = inst
    for _ = 1, 4 do
        node = node.Parent
        if not node or node == workspace then return false end
        if pgNameIsPortalish(node.Name) then return true end
    end
    return false
end

local function pgAddZone(pos, r, hy)
    if typeof(pos) ~= "Vector3" then return end
    local list = PORTAL.build or PORTAL.zones
    if #list >= PORTAL.maxZones then return end
    for _, z in ipairs(list) do
        if (z.pos - pos).Magnitude < 12 then
            if r > z.r then z.r = r end
            if hy > z.hy then z.hy = hy end
            return
        end
    end
    list[#list + 1] = { pos = pos, r = r, hy = hy }
end

-- Vùng "học được": ghi vào cả danh sách đang công bố lẫn danh sách đang dựng,
-- để một lần quét lại giữa đường không xóa mất cổng vừa phát hiện.
local function pgLearnZone(pos, r, hy)
    if typeof(pos) ~= "Vector3" then return end
    pgAddZone(pos, r, hy)
    for _, z in ipairs(PORTAL.zones) do
        if (z.pos - pos).Magnitude < 12 then
            if r > z.r then z.r = r end
            if hy > z.hy then z.hy = hy end
            return
        end
    end
    if #PORTAL.zones < PORTAL.maxZones then
        PORTAL.zones[#PORTAL.zones + 1] = { pos = pos, r = r, hy = hy }
    end
end

local function pgAddFromPart(part)
    if not part or not part:IsA("BasePart") or not part.Parent then return end
    local pos = part.Position
    local r = math.max(part.Size.X, part.Size.Z) * 0.5
    local hy = math.max(part.Size.Y * 0.5 + 6, PORTAL.height)

    local model = part:FindFirstAncestorOfClass("Model")
    if model and model ~= workspace and not Players:GetPlayerFromCharacter(model) then
        local ok, cf, size = pcall(function() return model:GetBoundingBox() end)
        if ok and cf and size then
            local mr = math.max(size.X, size.Z) * 0.5
            -- Trần 45 studs: model khổng lồ (cả khu sảnh) không được biến thành
            -- một vùng cấm khóa sạch chỗ đứng hợp lệ.
            if mr > r and mr <= 45 then
                pos = cf.Position
                r = mr
                hy = math.max(size.Y * 0.5 + 6, PORTAL.height)
            end
        end
    end
    pgAddZone(pos, math.max(r, 6), hy)
end

local function pgZoneFromText(gui)
    if not gui or not gui.Parent then return end
    local raw = nil
    pcall(function() raw = gui.ContentText end)
    if raw == nil or raw == "" then
        pcall(function() raw = gui.Text end)
    end
    local txt = tostring(raw or ""):lower()
    if txt == "" then return end

    local hit = false
    for _, kw in ipairs(PORTAL_TEXT_HINTS) do
        if txt:find(kw, 1, true) then hit = true; break end
    end
    if not hit then return end

    local adornee = nil
    pcall(function() adornee = gui.Adornee end)
    if adornee and adornee:IsA("BasePart") then
        pgAddFromPart(adornee)
        return
    end
    if adornee and adornee:IsA("Model") then
        local ok, cf = pcall(function() return adornee:GetPivot() end)
        if ok and cf then pgAddZone(cf.Position, PORTAL.radius, PORTAL.height) end
        return
    end
    local part = gui:FindFirstAncestorWhichIsA("BasePart")
    if part then pgAddFromPart(part) end
end

local function pgInspect(inst)
    if not inst or not inst.Parent then return end
    if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
        pgZoneFromText(inst)
        return
    end
    if not inst:IsA("BasePart") then return end

    local char = LocalPlayer.Character
    if char and inst:IsDescendantOf(char) then return end

    if not PORTAL.lobby or not PORTAL.lobby.Parent then
        PORTAL.lobby = workspace:FindFirstChild("Lobby")
    end
    local inLobby = PORTAL.lobby ~= nil and inst:IsDescendantOf(PORTAL.lobby)
    local nameish = pgNameIsPortalish(inst.Name) or pgAncestorPortalish(inst)
    if not (inLobby or nameish) then return end

    local hasTouch = inst:FindFirstChildOfClass("TouchTransmitter") ~= nil
    local hasPrompt = inst:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil
    if not (hasTouch or hasPrompt or nameish) then return end

    pgAddFromPart(inst)
    if hasTouch then PORTAL.touchParts[inst] = true end
end

local function pgBeginScan()
    PORTAL.build = {}
    PORTAL.queue = { workspace }
    -- BillboardGui gắn Adornee thường nằm trong PlayerGui chứ không nằm trong part,
    -- nên phải duyệt thêm cây GUI của người chơi.
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if pg then PORTAL.queue[2] = pg end
    PORTAL.head = 1
    PORTAL.scanned = 0
    PORTAL.nextScan = os.clock() + 12
end

local function pgScanStep(budget)
    local q = PORTAL.queue
    if not q then return end
    local spent = 0
    while PORTAL.head <= #q and spent < budget and PORTAL.scanned < PORTAL.nodeCap do
        local node = q[PORTAL.head]
        PORTAL.head = PORTAL.head + 1
        spent = spent + 1
        PORTAL.scanned = PORTAL.scanned + 1
        local ok, kids = pcall(function() return node:GetChildren() end)
        if ok and kids then
            for i = 1, #kids do q[#q + 1] = kids[i] end
        end
        pcall(pgInspect, node)
    end
    if PORTAL.head > #q or PORTAL.scanned >= PORTAL.nodeCap then
        if #PORTAL.build > 0 then PORTAL.zones = PORTAL.build end
        PORTAL.build, PORTAL.queue, PORTAL.head = nil, nil, 1
        PORTAL.ready = true
    end
end

local function pgBlockPart(part)
    if not part or not part.Parent then return end
    local char = LocalPlayer.Character
    if char and part:IsDescendantOf(char) then return end
    if PORTAL.blocked[part] ~= nil then return end
    local orig = true
    pcall(function() orig = part.CanTouch end)
    PORTAL.blocked[part] = orig
    pcall(function() part.CanTouch = false end)
end

local function pgBlockNearby()
    if not (TP.enabled and TP.blockPortal) then
        if next(PORTAL.blocked) ~= nil then tpRestorePortalTouch() end
        return
    end
    local now = os.clock()
    if now - PORTAL.lastBlock < 0.5 then return end
    PORTAL.lastBlock = now

    for part in pairs(PORTAL.touchParts) do
        if part.Parent then pgBlockPart(part) else PORTAL.touchParts[part] = nil end
    end

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local myPos = hrp.Position
    local baseR = math.max(tonumber(TP.portalRadius) or 26, 8)

    for _, z in ipairs(PORTAL.zones) do
        if (z.pos - myPos).Magnitude <= 260 then
            local r = math.max(baseR, z.r) + 8
            local ok, parts = pcall(function() return workspace:GetPartBoundsInRadius(z.pos, r) end)
            if ok and parts then
                for _, p in ipairs(parts) do
                    if p ~= hrp and p:FindFirstChildOfClass("TouchTransmitter") then
                        pgBlockPart(p)
                    end
                end
            end
        end
    end
end

function tpInsidePortal(pos)
    if not pos then return true end
    if not TP.blockPortal then return false end
    local baseR = math.max(tonumber(TP.portalRadius) or 26, 8)
    for _, z in ipairs(PORTAL.zones) do
        if math.abs(pos.Y - z.pos.Y) <= (z.hy or PORTAL.height) then
            local r = math.max(baseR, z.r)
            local dx, dz = pos.X - z.pos.X, pos.Z - z.pos.Z
            if dx * dx + dz * dz < r * r then return true end
        end
    end
    return false
end

function tpAvoidPortal(pos, pad)
    if not pos then return nil, false end
    if not TP.blockPortal then return pos, false end
    local baseR = math.max(tonumber(TP.portalRadius) or 26, 8)
    local margin = tonumber(pad) or 2.5
    local out = pos
    for _ = 1, 3 do
        local hit = false
        for _, z in ipairs(PORTAL.zones) do
            if math.abs(out.Y - z.pos.Y) <= (z.hy or PORTAL.height) then
                local r = math.max(baseR, z.r)
                local dx, dz = out.X - z.pos.X, out.Z - z.pos.Z
                local flat = math.sqrt(dx * dx + dz * dz)
                if flat < r then
                    if flat < 0.01 then dx, dz, flat = 1, 0, 1 end
                    local k = (r + margin) / flat
                    out = Vector3.new(z.pos.X + dx * k, out.Y + 0.25, z.pos.Z + dz * k)
                    hit = true
                end
            end
        end
        if not hit then break end
    end
    return out, out ~= pos
end

function tpIsPosNearPortal(pos)
    if not pos then return true end
    return tpInsidePortal(pos)
end

-- Hướng đẩy đi xuyên qua vùng cổng: hất mục tiêu vào đó là họ bị đưa sang
-- chế độ khác, nên bỏ phát đẩy thay vì bắn mù.
tpFlingHitsPortal = function(fromPos, targetPos)
    if not fromPos or not targetPos then return false end
    if not TP.blockPortal then return false end
    local dir = targetPos - fromPos
    local flat = Vector3.new(dir.X, 0, dir.Z)
    if flat.Magnitude < 0.01 then return false end
    flat = flat.Unit
    local baseR = math.max(tonumber(TP.portalRadius) or 26, 8) * 0.6
    for _, z in ipairs(PORTAL.zones) do
        local toZ = z.pos - targetPos
        local along = toZ.X * flat.X + toZ.Z * flat.Z
        if along > 0 and along < 60 and math.abs(z.pos.Y - targetPos.Y) <= (z.hy or PORTAL.height) then
            local perpSq = toZ.X * toZ.X + toZ.Z * toZ.Z - along * along
            if perpSq < baseR * baseR then return true end
        end
    end
    return false
end

function tpIsNearPortal(targetPart)
    if not targetPart then return true end
    local part = targetPart
    if part:IsA("Model") then
        part = part:FindFirstChild("HumanoidRootPart")
            or part:FindFirstChild("Torso")
            or part:FindFirstChild("UpperTorso")
    end
    if not part then return true end
    return tpInsidePortal(tpSafe(function() return part.Position end))
end

tpScanPortals = function(force)
    if force then
        pgBeginScan()
        pgScanStep(PORTAL.budget * 3)
    end
    pgBlockNearby()
    return PORTAL.zones
end

-- Lần quét đầu chưa xong thì chưa dịch chuyển; quá 5 giây thì chạy tiếp
-- để một lỗi quét không khóa chết tính năng.
tpPortalReady = function()
    if PORTAL.ready then return true end
    return (os.clock() - (TP.startedAt or 0)) >= 5
end

task.spawn(function()
    while HUB.running do
        task.wait(0.12)
        local ok = pcall(function()
            if not PORTAL.queue and os.clock() >= PORTAL.nextScan then pgBeginScan() end
            if PORTAL.queue then pgScanStep(PORTAL.budget) end
            pgBlockNearby()
        end)
        if not ok then PORTAL.queue = nil end
    end
end)

-- ============================================================
-- NekoHub · module: src/lib/portal_learn.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
------------------------------------------------------------------
-- HỌC TỪ THẤT BẠI
-- Cổng của một số map không có tên/text/TouchTransmitter mà script đọc được
-- (ví dụ cổng "Các trận so tài"). Khi game hiện màn hình xếp trận ngay sau
-- một phát tele, điểm tele đó được ghi thành vùng cấm vĩnh viễn cho phiên
-- chơi — lần sau không bao giờ đáp xuống đó nữa.
------------------------------------------------------------------
local JOIN_TEXT_HINTS = {
    "joining", "match found", "found a match", "searching for",
    "đang vào trận", "vào trận", "đang tìm trận", "tìm trận thành công",
    "đang chuẩn bị", "chuẩn bị vào trận", "đang kết nối trận",
}

PORTAL.lastDest = nil
PORTAL.lastDestAt = 0
local LEARN = { learned = PORTAL.learned, scanning = false, seen = nil, textSince = 0, coolAt = 0 }

local function pgFindText(root, budget)
    if not root then return nil end
    local stack = { root }
    local head, seen = 1, 0
    while head <= #stack and seen < budget do
        local node = stack[head]
        head = head + 1
        seen = seen + 1
        local cls = node.ClassName
        if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
            local txt = nil
            pcall(function() txt = node.Text end)
            if txt and txt ~= "" then
                local low = txt:lower()
                for _, kw in ipairs(JOIN_TEXT_HINTS) do
                    if low:find(kw, 1, true) then return txt end
                end
            end
        end
        local ok, kids = pcall(function() return node:GetChildren() end)
        if ok and kids then
            for i = 1, #kids do stack[#stack + 1] = kids[i] end
        end
    end
    return nil
end

local function pgLearnLastDest(why)
    local dest = PORTAL.lastDest
    if not dest then return false end
    if os.clock() < (LEARN.coolAt or 0) then return false end
    local key = string.format("%d_%d_%d", math.floor(dest.X), math.floor(dest.Y), math.floor(dest.Z))
    if LEARN.learned[key] then return false end
    LEARN.learned[key] = true
    LEARN.coolAt = os.clock() + 8
    local baseR = math.max(tonumber(TP.portalRadius) or 26, 8)
    pgLearnZone(dest, baseR + 12, PORTAL.height * 2)
    tpNotify("Đã khóa vùng cổng vừa lọt (" .. tostring(why or "xếp trận") .. ")", 4)
    return true
end

tpNoteDest = function(pos)
    if typeof(pos) ~= "Vector3" then return end
    PORTAL.lastDest = pos
    PORTAL.lastDestAt = os.clock()
end

local function pgHandleHit(txt)
    if LEARN.seen ~= txt then
        LEARN.seen = txt
        LEARN.textSince = os.clock()
    end
    -- Chỉ học khi dòng "đang xếp trận" vừa XUẤT HIỆN sau phát tele. Banner
    -- xếp trận có sẵn từ trước sẽ không kích hoạt việc học.
    if LEARN.textSince >= (PORTAL.lastDestAt or 0) - 0.4 then
        pgLearnLastDest(txt)
        PORTAL.lastDest = nil
    end
end

-- Màn hình "đang vào trận" luôn là GUI mới xuất hiện, nên bắt ngay qua
-- DescendantAdded thay vì quét toàn bộ PlayerGui/CoreGui mỗi khung hình.
local function pgWatchGui(root)
    if not root then return end
    pcall(function()
        root.DescendantAdded:Connect(function(inst)
            local cls = inst.ClassName
            if cls ~= "TextLabel" and cls ~= "TextButton" and cls ~= "TextBox" then return end
            task.defer(function()
                if os.clock() - (PORTAL.lastDestAt or 0) > 20 then return end
                local txt = nil
                pcall(function() txt = inst.Text end)
                if not txt or txt == "" then return end
                local low = txt:lower()
                for _, kw in ipairs(JOIN_TEXT_HINTS) do
                    if low:find(kw, 1, true) then pgHandleHit(txt) return end
                end
            end)
        end)
    end)
end

local pgRoot = LocalPlayer:FindFirstChildOfClass("PlayerGui")
if pgRoot then
    pgWatchGui(pgRoot)
else
    LocalPlayer.ChildAdded:Connect(function(c)
        if c:IsA("PlayerGui") then pgWatchGui(c) end
    end)
end
local okCoreGui, coreGuiSvc = pcall(function() return game:GetService("CoreGui") end)
if okCoreGui then pgWatchGui(coreGuiSvc) end

-- Dự phòng cho trường hợp label được tạo sẵn rồi mới đổi chữ.
task.spawn(function()
    while HUB.running do
        task.wait(1.5)
        if PORTAL.lastDest and (os.clock() - (PORTAL.lastDestAt or 0)) <= 20 then
            pcall(function()
                local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
                local hit = pgFindText(pg, 300)
                if hit then pgHandleHit(hit) end
            end)
        end
    end
end)

workspace.DescendantAdded:Connect(function(inst)
    local cls = inst.ClassName
    if cls ~= "TextLabel" and cls ~= "TextButton" and cls ~= "TouchTransmitter" then
        if not inst:IsA("BasePart") then return end
        if not pgNameIsPortalish(inst.Name) then
            local lobby = PORTAL.lobby
            if not (lobby and inst:IsDescendantOf(lobby)) then return end
        end
    end
    task.defer(function()
        pcall(function()
            if inst:IsA("TextLabel") or inst:IsA("TextButton") then
                pgZoneFromText(inst)
            elseif inst:IsA("TouchTransmitter") and inst.Parent and inst.Parent:IsA("BasePart") then
                pgInspect(inst.Parent)
            elseif inst:IsA("BasePart") then
                pgInspect(inst)
            end
        end)
    end)
end)

end -- hết khối PORTAL GUARD (giải phóng register cho main chunk)

local function tpGetPing()
    local pingSec = 0.08
    pcall(function()
        if StatsService and StatsService.Network and StatsService.Network.ServerStatsItem then
            local dataPing = StatsService.Network.ServerStatsItem["Data Ping"]
            if dataPing then
                local ms = dataPing:GetValue()
                if type(ms) == "number" and ms > 0 then
                    pingSec = math.clamp(ms / 1000, 0.04, 0.22)
                end
            end
        end
    end)
    return pingSec
end

local function tpChar(p) return tpSafe(function() return p.Character end) end

local function tpHrp(p)
    local c = tpChar(p)
    if not c then return nil end
    return tpSafe(function() return c:FindFirstChild("HumanoidRootPart") end)
        or tpSafe(function() return c:FindFirstChild("Torso") end)
        or tpSafe(function() return c:FindFirstChild("UpperTorso") end)
end

local function tpHum(p)
    local c = tpChar(p)
    if not c then return nil end
    return tpSafe(function() return c:FindFirstChildOfClass("Humanoid") end)
end

local function tpAlive(p)
    if not p then return false end
    local hrp = tpHrp(p)
    if not hrp then return false end
    local h = tpHum(p)
    if not h then return true end
    local hp = tpSafe(function() return h.Health end)
    if type(hp) ~= "number" then return true end
    return hp > 0
end

local function tpSpeed(part)
    if not part then return 0 end
    local v = tpSafe(function() return part.AssemblyLinearVelocity end)
    local m = v and tpSafe(function() return v.Magnitude end)
    if type(m) == "number" then return m end
    return 0
end

local function tpPlayerByUid(uid)
    if not uid then return nil end
    for _, p in ipairs(Players:GetPlayers()) do
        if p.UserId == uid then return p end
    end
    return nil
end

local function tpNearest()
    local my = tpHrp(LocalPlayer)
    if not my then return nil end
    local mp = tpSafe(function() return my.Position end)
    if not mp then return nil end
    local best, bd = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and tpAlive(p) then
            local r = tpHrp(p)
            if r and not isBlockedByLobby(r) and not tpIsNearPortal(r) then
                local rp = tpSafe(function() return r.Position end)
                if rp then
                    local d = tpSafe(function() return (rp - mp).Magnitude end)
                    if type(d) == "number" and d < bd then best, bd = p, d end
                end
            end
        end
    end
    return best
end

local function tpResolveTarget()
    local locked = tpPlayerByUid(TP.targetUserId)
    if locked then return locked end

    if TP.targetUserId ~= nil then
        TP.targetUserId, TP.targetName = nil, ""
        Config.FlingTarget = ""
        TP.awaitPick = true
        tpNotify("Mục tiêu đã rời server · chọn người khác", 3)
        return nil
    end

    if TP.targetName and TP.targetName ~= "" then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Name == TP.targetName then
                TP.targetUserId = p.UserId
                return p
            end
        end
        return nil
    end

    if TP.awaitPick then return nil end

    local n = tpNearest()
    if n then
        TP.targetUserId, TP.targetName = n.UserId, n.Name
        return n
    end
    return nil
end

local function tpClearMovers(root)
    if not root then return end
    for _, tag in ipairs({ TP.bvTag, TP.bavTag, TP.bgTag }) do
        local obj = tpSafe(function() return root:FindFirstChild(tag) end)
        if obj then tpSafe(function() obj:Destroy() end) end
    end
    tpSafe(function()
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end)
end

local function tpLockUpright(root)
    local hum = tpHum(LocalPlayer)
    if hum then
        if hum.PlatformStand then tpSafe(function() hum.PlatformStand = false end) end
        tpSafe(function()
            hum.AutoRotate = false
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
            hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
        end)
    end
    if root then
        local bg = tpSafe(function() return root:FindFirstChild(TP.bgTag) end)
        if not bg then
            bg = Instance.new("BodyGyro")
            bg.Name = TP.bgTag
            bg.MaxTorque = Vector3.new(1e9, 0, 1e9)
            bg.P = 1e6
            bg.D = 1e4
            bg.CFrame = CFrame.new()
            bg.Parent = root
        end
    end
end

local function tpApplyStabilizer(root, bav, velVec, spinVec)
    local bv = tpSafe(function() return root:FindFirstChild(TP.bvTag) end)
    if not bv then
        bv = Instance.new("BodyVelocity")
        bv.Name = TP.bvTag
        bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        bv.P = 1e5
        bv.Parent = root
    end
    tpSafe(function() bv.Velocity = velVec end)
    tpSafe(function() root.AssemblyLinearVelocity = velVec end)

    if bav then
        local bavObj = tpSafe(function() return root:FindFirstChild(TP.bavTag) end)
        if not bavObj then
            bavObj = Instance.new("BodyAngularVelocity")
            bavObj.Name = TP.bavTag
            bavObj.MaxTorque = Vector3.new(0, 1e9, 0)
            bavObj.P = 1e6
            bavObj.Parent = root
        end
        tpSafe(function() bavObj.AngularVelocity = spinVec end)
    end
    tpSafe(function() root.AssemblyAngularVelocity = spinVec end)
end

-- ============================================================
-- NekoHub · module: src/lib/anonymity.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- NEKO HUB · ẨN DANH
----------------------------------------------------------------
local NM = {
    hideTag    = (Config.NmHideTag ~= false),
    invisible  = (Config.NmInvisible == true),
    behind     = (Config.NmBehind ~= false),
    retreat    = Config.NmRetreat or 0,
    cooldown   = Config.NmCooldown or 0.8,
    offset     = 0.2,
    hideUntil  = 0,
    lastRe     = 0,
    saved      = {},
    hiddenGui  = nil,
    tagSaved   = nil,
    tagOn      = false,
    bodyOn     = false,
    nearTarget = false,
}

local function nmHum()
    local c = tpChar(LocalPlayer)
    if not c then return nil end
    return tpSafe(function() return c:FindFirstChildOfClass("Humanoid") end)
end

local function nmEnum(name)
    local ok, v = pcall(function() return Enum.HumanoidDisplayDistanceType[name] end)
    if ok then return v end
    return nil
end

local function nmTagApply()
    local h = nmHum()
    if not h then return false end
    if not NM.tagSaved then
        NM.tagSaved = {
            dist  = tpSafe(function() return h.DisplayDistanceType end),
            name  = tpSafe(function() return h.NameDisplayDistance end),
            hp    = tpSafe(function() return h.HealthDisplayDistance end),
            dname = tpSafe(function() return h.DisplayName end),
        }
    end
    tpSafe(function() h.DisplayDistanceType = nmEnum("None") end)
    tpSafe(function() h.NameDisplayDistance = 0 end)
    tpSafe(function() h.HealthDisplayDistance = 0 end)
    tpSafe(function() h.DisplayName = "" end)

    local c = tpChar(LocalPlayer)
    local list = c and tpSafe(function() return c:GetDescendants() end)
    if list then
        for _, d in ipairs(list) do
            if tpSafe(function() return d:IsA("BillboardGui") end) then
                NM.hiddenGui = NM.hiddenGui or {}
                tpSafe(function()
                    if d.Enabled then
                        d.Enabled = false
                        table.insert(NM.hiddenGui, d)
                    end
                end)
            end
        end
    end
    NM.tagOn = true
    return true
end

local function nmTagRestore()
    local h = nmHum()
    local s = NM.tagSaved
    if h then
        tpSafe(function() h.DisplayDistanceType = (s and s.dist) or nmEnum("Viewer") end)
        tpSafe(function() h.NameDisplayDistance = (s and s.name) or 100 end)
        tpSafe(function() h.HealthDisplayDistance = (s and s.hp) or 100 end)
        tpSafe(function() h.DisplayName = (s and s.dname) or LocalPlayer.DisplayName end)
    end
    if NM.hiddenGui then
        for _, d in ipairs(NM.hiddenGui) do tpSafe(function() d.Enabled = true end) end
    end
    NM.hiddenGui = nil
    NM.tagSaved = nil
    NM.tagOn = false
end

local function nmBodyApply()
    local c = tpChar(LocalPlayer)
    if not c then return false end
    local list = tpSafe(function() return c:GetDescendants() end) or {}
    for _, d in ipairs(list) do
        if tpSafe(function() return d:IsA("BasePart") end) then
            if not NM.saved[d] then
                NM.saved[d] = {
                    t = tpSafe(function() return d.Transparency end),
                    s = tpSafe(function() return d.CastShadow end),
                }
            end
            tpSafe(function() d.Transparency = 1 end)
            tpSafe(function() d.CastShadow = false end)
        elseif tpSafe(function() return d:IsA("Decal") or d:IsA("Texture") end) then
            if not NM.saved[d] then
                NM.saved[d] = { t = tpSafe(function() return d.Transparency end) }
            end
            tpSafe(function() d.Transparency = 1 end)
        end
    end
    NM.bodyOn = true
    return true
end

local function nmBodyRestore()
    for inst, s in pairs(NM.saved or {}) do
        tpSafe(function() inst.Transparency = s.t or 0 end)
        if s.s ~= nil then tpSafe(function() inst.CastShadow = s.s end) end
    end
    NM.saved = {}
    NM.bodyOn = false
end

local function nmPos(part)
    if not part then return nil end
    local cf = tpSafe(function() return part.CFrame end)
    local p = cf and tpSafe(function() return cf.Position end)
    if p then return p end
    return tpSafe(function() return part.Position end)
end

local function nmDestCFrame(my, tr)
    if not tr then return nil, Vector3.zero end
    local pos = nmPos(tr)
    if not pos then return nil, Vector3.zero end

    local vel = tpSafe(function() return tr.AssemblyLinearVelocity end) or Vector3.zero
    if vel.Magnitude > 160 then vel = Vector3.zero end

    local leadTime = tpGetPing() + 0.04
    local predictedPos = pos + Vector3.new(vel.X * leadTime, 0, vel.Z * leadTime)
    local jitter = math.sin(os.clock() * 50) * 0.45
    local flatVel = Vector3.new(vel.X, 0, vel.Z)

    local _, curY, _ = my.CFrame:ToEulerAnglesYXZ()
    local uprightRot = CFrame.Angles(0, curY, 0)

    if NM.behind then
        local dir
        if flatVel.Magnitude > 2 then
            dir = flatVel.Unit
        else
            local look = tpSafe(function() return tr.CFrame.LookVector end)
            dir = look and Vector3.new(look.X, 0, look.Z).Unit or Vector3.new(0, 0, -1)
        end
        local dest = predictedPos - dir * (NM.offset - jitter) + Vector3.new(0, 0.15, 0)
        return CFrame.new(dest) * uprightRot, flatVel
    end

    return CFrame.new(predictedPos + Vector3.new(jitter, 0.15, 0)) * uprightRot, flatVel
end

local function nmRetreatFrom(tr)
    if NM.retreat <= 0 or not tr then return end
    local my = tpHrp(LocalPlayer)
    local pos = nmPos(tr)
    if not (my and pos) then return end
    local ang = math.random() * math.pi * 2
    local dest = pos + Vector3.new(math.cos(ang) * NM.retreat, math.random(20, 45), math.sin(ang) * NM.retreat)
    local safePos = tpAvoidPortal(dest)
    if safePos then dest = safePos end
    tpSafe(function()
        my.CFrame = CFrame.new(dest)
        my.AssemblyLinearVelocity = Vector3.zero
    end)
    tpNoteDest(dest)
    NM.hideUntil = os.clock() + math.max(NM.cooldown, 0.2)
end

local function nmRestoreAll()
    nmTagRestore()
    nmBodyRestore()
    NM.hideUntil = 0
end

local function nmApplyAll()
    if NM.hideTag then nmTagApply() end
    if NM.invisible then nmBodyApply() end
end

if LocalPlayer.CharacterAdded then
    LocalPlayer.CharacterAdded:Connect(function()
        task.wait(0.35)
        NM.tagSaved, NM.hiddenGui = nil, nil
        NM.saved = {}
        if NM.tagOn or NM.bodyOn then nmApplyAll() end
    end)
end

local function tpDoTele(t)
    local my, tr = tpHrp(LocalPlayer), tpHrp(t)
    if not (my and tr) then return false, "thiếu HumanoidRootPart" end
    tpLockUpright(my)

    local dest, targetFlatVel = nmDestCFrame(my, tr)
    if not dest then return false, "thiếu CFrame đích" end
    if tpInsidePortal(dest.Position) then return false, "sát cổng" end
    tpSafe(function() my.CFrame = dest end)
    tpNoteDest(dest.Position)

    local spinSpeed = TP.spin and math.clamp(TP.power * 3.5, 30000, 75000) or 0
    tpApplyStabilizer(my, TP.spin, targetFlatVel, Vector3.new(0, spinSpeed, 0))
    return true, "tele"
end

local function tpDoOwner(t)
    local my, tr = tpHrp(LocalPlayer), tpHrp(t)
    if not tr then return false, "thiếu HRP mục tiêu" end
    if my then
        tpLockUpright(my)
        local dest = nmDestCFrame(my, tr)
        if dest and not tpInsidePortal(dest.Position) then
            tpSafe(function() my.CFrame = dest end)
            tpNoteDest(dest.Position)
        end
    end
    local ok = pcall(function() tr:SetNetworkOwner(LocalPlayer) end)
    local got = false
    pcall(function() got = (tr:GetNetworkOwner() == LocalPlayer) end)
    local v = Vector3.new(math.random(-TP.power, TP.power), TP.power * 1.4, math.random(-TP.power, TP.power))
    if got then
        local bv = tpSafe(function() return tr:FindFirstChild(TP.bvTag .. "_T") end)
        if not bv then
            bv = Instance.new("BodyVelocity")
            bv.Name = TP.bvTag .. "_T"
            bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
            bv.P = 12500
            bv.Parent = tr
        end
        tpSafe(function() bv.Velocity = v end)
    end
    tpSafe(function() tr.AssemblyLinearVelocity = v end)
    return true, (ok and got) and "giữ quyền vật lý" or "không giữ được quyền"
end

local function tpDoSpin(t)
    local my, tr = tpHrp(LocalPlayer), tpHrp(t)
    if not (my and tr) then return false, "thiếu HumanoidRootPart" end
    tpLockUpright(my)

    local dest, targetFlatVel = nmDestCFrame(my, tr)
    if not dest then return false, "thiếu CFrame đích" end
    if tpInsidePortal(dest.Position) then return false, "sát cổng" end
    tpSafe(function() my.CFrame = dest end)
    tpNoteDest(dest.Position)

    local spinSpeed = math.clamp(TP.power * 4.5, 45000, 90000)
    tpApplyStabilizer(my, true, targetFlatVel, Vector3.new(0, spinSpeed, 0))
    return true, "spin"
end

local TP_FN = { Tele = tpDoTele, ["Tele+Quyền"] = tpDoOwner, Spin = tpDoSpin }

local function tpCurrentMethod()
    if TP.method ~= "Auto" then return TP.method end
    if TP.best and TP.best ~= "Tele+Quyền" then return TP.best end
    local now = os.clock()
    if now - TP.lastSwitch >= 0.6 then
        TP.lastSwitch = now
        TP.idx = (TP.idx % #TP_ORDER) + 1
    end
    return TP_ORDER[TP.idx]
end

local function tpTry(method, t)
    local fn = TP_FN[method]
    if not fn then return false, "cách không hợp lệ" end
    local ok, ran, note = pcall(fn, t)
    if not ok then return false, tostring(ran) end
    return ran and true or false, note
end

local function tpCleanupSelf()
    local my = tpHrp(LocalPlayer)
    if my then tpClearMovers(my) end
    local hum = tpHum(LocalPlayer)
    if hum then
        tpSafe(function()
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
            hum.AutoRotate = true
            hum.PlatformStand = false
        end)
    end
end

local function tpClearTargetBV()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            local r = tpHrp(p)
            if r then
                local bv = tpSafe(function() return r:FindFirstChild(TP.bvTag .. "_T") end)
                if bv then tpSafe(function() bv:Destroy() end) end
                pcall(function() r:SetNetworkOwnershipAuto() end)
            end
        end
    end
end

local function setFloatStrokeActive(stroke, active)
    if not stroke then return end
    local oldGradient = stroke:FindFirstChildOfClass("UIGradient")
    if oldGradient then oldGradient:Destroy() end
    local gradient = Instance.new("UIGradient")
    if active then
        stroke.Color = Color3.fromRGB(255, 255, 255)
        stroke.Thickness = 2.2
        gradient.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(198, 140, 255)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 140, 198)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(198, 140, 255)),
        })
        gradient.Parent = stroke
        task.spawn(function()
            TweenService:Create(gradient, TweenInfo.new(3, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 }):Play()
        end)
    else
        stroke.Color = Color3.fromRGB(255, 255, 255)
        stroke.Thickness = 1.6
        gradient.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(72, 20, 80)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(170, 70, 140)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(72, 20, 80)),
        })
        gradient.Parent = stroke
        task.spawn(function()
            TweenService:Create(gradient, TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 180 }):Play()
        end)
    end
end

local function syncFlingFloatVisual(active)
    if flingFloatBtn then flingFloatBtn.Text = active and "Push ON" or "Push" end
    if flingFloatStroke then setFloatStrokeActive(flingFloatStroke, active) end
end

function AnonyTeleSetToggle(v)
    syncFlingFloatVisual(v)
    if not TP.toggleObj or tpSyncing then return end
    tpSyncing = true
    pcall(function()
        if TP.toggleObj.Value ~= v then TP.toggleObj:Set(v) end
    end)
    tpSyncing = false
end

local function tpStop(reason)
    local was = TP.enabled
    TP.enabled = false
    TP.hits = 0
    TP.statusText = "Đang tắt"
    nmRestoreAll()
    tpRestorePortalTouch()
    tpClearTargetBV()
    tpCleanupSelf()
    AnonyTeleSetToggle(false)
    if was then
        tpNotify("Đã tắt Tele Push" .. (reason and (" · " .. reason) or ""), 3)
    end
end

local function tpStart()
    if TP.enabled then return end
    if not tpAlive(LocalPlayer) then
        tpNotify("Chưa có nhân vật — đợi hồi sinh rồi bật lại", 3)
        AnonyTeleSetToggle(false)
        return
    end
    local my = tpHrp(LocalPlayer)
    if my and not isBlockedByLobby(my) then
        TP.safeReturnCF = my.CFrame
    end
    TP.enabled = true
    TP.hits = 0
    TP.errCount = 0
    TP.awaitPick = false
    TP.flingPauseTill = 0
    TP.startedAt = os.clock()
    tpScanPortals(true)
    nmApplyAll()
    local t = tpResolveTarget()
    TP.statusText = t and ("Đang khóa: " .. t.Name) or "Đang tìm mục tiêu..."
    syncFlingFloatVisual(true)
    tpNotify("Tele Push: BẬT" .. (t and (" · " .. t.Name) or " · đang tìm mục tiêu"), 3)
end

local function tpReturnToSafeSpot()
    local my = tpHrp(LocalPlayer)
    if not my then return end
    tpClearMovers(my)
    local targetCF = TP.safeReturnCF or voidTargetCF
    local safePos = tpAvoidPortal(targetCF.Position, 8)
    if safePos and safePos ~= targetCF.Position then
        targetCF = CFrame.new(safePos) * (targetCF - targetCF.Position)
    end
    tpSafe(function()
        my.CFrame = targetCF
        my.AssemblyLinearVelocity = Vector3.zero
        my.AssemblyAngularVelocity = Vector3.zero
    end)
end

-- Cổng chạm được tính ở physics step kế tiếp; nếu đã lọt vào vùng cổng thì
-- đẩy ra ngoài ngay thay vì đứng trong đó và bị đưa sang chế độ khác.
local function tpEjectFromPortal(my)
    if not my or not TP.blockPortal then return false end
    local pos = tpSafe(function() return my.Position end)
    if not pos or not tpInsidePortal(pos) then return false end
    local safePos = tpAvoidPortal(pos, 6)
    if not safePos then return false end
    tpSafe(function()
        my.CFrame = CFrame.new(safePos) * (my.CFrame - my.CFrame.Position)
        my.AssemblyLinearVelocity = Vector3.zero
        my.AssemblyAngularVelocity = Vector3.zero
    end)
    return true
end

tpPrePhysicsStep = function()
    if not TP.enabled then return end
    local ok, err = pcall(function()
        if os.clock() < TP.spawnWaitTill then return end
        if not tpAlive(LocalPlayer) then return end
        if NM.hideUntil > 0 and os.clock() < NM.hideUntil then return end

        local my = tpHrp(LocalPlayer)
        if not my then return end

        if tpEjectFromPortal(my) then
            TP.statusText = "Đang thoát vùng cổng"
            return
        end

        if not tpPortalReady() then
            TP.statusText = "Đang quét vùng cổng..."
            return
        end

        if isBlockedByLobby(my) then
            TP.statusText = "Đang ở sảnh — bật 'Tele ở sảnh chờ' để đẩy mọi nơi"
            tpCleanupSelf()
            return
        end

        local voidLimitY = Config.AllowLobbyTele and ((workspace.FallenPartsDestroyHeight or -500) + 80) or 325

        if os.clock() >= TP.flingPauseTill and my.Position.Y > voidLimitY and tpSpeed(my) < 90 and not tpIsPosNearPortal(my.Position) then
            TP.safeReturnCF = my.CFrame
        end

        if os.clock() < TP.flingPauseTill then
            tpReturnToSafeSpot()
            return
        end

        if os.clock() - NM.lastRe > 2.5 then
            NM.lastRe = os.clock()
            if NM.tagOn then nmTagApply() end
            if NM.bodyOn then nmBodyApply() end
            tpScanPortals(false)
        end

        local t = tpResolveTarget()
        if not t or not tpAlive(t) then
            TP.statusText = "Mục tiêu đang hồi sinh — đang chờ..."
            tpCleanupSelf()
            return
        end

        local tr = tpHrp(t)
        if not tr or isBlockedByLobby(tr) or tpIsNearPortal(tr) then
            TP.statusText = "Chờ " .. t.Name .. " rời sảnh..."
            tpCleanupSelf()
            return
        end

        local before = tpSpeed(tr)
        if before > 185 or tr.Position.Y <= voidLimitY then
            TP.statusText = "Đã hất văng " .. t.Name .. "!"
            TP.flingPauseTill = os.clock() + 0.3
            tpReturnToSafeSpot()
            return
        end

        TP.statusText = (Config.AllowLobbyTele and "[Mọi nơi] " or "") .. "Đang bám đẩy: " .. t.Name
        local myPosNow, tgtPosNow = nmPos(my), nmPos(tr)
        if myPosNow and tgtPosNow and tpFlingHitsPortal(myPosNow, tgtPosNow) then
            TP.statusText = "Bỏ qua " .. t.Name .. ": hướng đẩy xuyên cổng"
            tpCleanupSelf()
            return
        end
        local method = tpCurrentMethod()
        tpTry(method, t)
        local after = tpSpeed(tr)

        if after > 185 and after > before + 80 then
            TP.hits = TP.hits + 1
            TP.score[method] = (TP.score[method] or 0) + 1
            if method ~= "Tele+Quyền" and (not TP.best or (TP.score[method] or 0) > (TP.score[TP.best] or 0)) then
                if TP.best ~= method then TP.best = method end
            end
            TP.statusText = "Đã hất văng " .. t.Name .. " (" .. TP.hits .. " lần)"
            TP.flingPauseTill = os.clock() + 0.3
            tpReturnToSafeSpot()
            if NM.retreat > 0 and NM.nearTarget then nmRetreatFrom(tr) end
        end

        local mp = nmPos(my)
        local tp0 = nmPos(tr)
        if mp and tp0 then
            local d = tpSafe(function() return (tp0 - mp).Magnitude end)
            NM.nearTarget = (type(d) == "number" and d < 12)
        end
    end)
    if not ok then
        TP.errCount = TP.errCount + 1
        if TP.errCount > 40 then tpStop("lỗi liên tục") end
    end
end

tpPostPhysicsStep = function()
    if not TP.enabled then return end
    if os.clock() < TP.spawnWaitTill or os.clock() < TP.flingPauseTill then return end
    local my = tpHrp(LocalPlayer)
    if not my or isBlockedByLobby(my) then return end

    if tpEjectFromPortal(my) then return end
    if not tpPortalReady() then return end

    local voidLimitY = Config.AllowLobbyTele and ((workspace.FallenPartsDestroyHeight or -500) + 80) or 325
    local vel = tpSafe(function() return my.AssemblyLinearVelocity end)
    if (vel and vel.Magnitude > 185) or my.Position.Y <= voidLimitY then
        TP.flingPauseTill = os.clock() + 0.25
        tpReturnToSafeSpot()
        return
    end

    local t = tpResolveTarget()
    if t and tpAlive(t) then
        local tr = tpHrp(t)
        if tr and not isBlockedByLobby(tr) and not tpIsNearPortal(tr) then
            local spd = tpSpeed(tr)
            if spd <= 185 and tr.Position.Y > voidLimitY then
                local dest = nmDestCFrame(my, tr)
                if dest and not tpInsidePortal(dest.Position) then
                    tpSafe(function() my.CFrame = dest end)
                    tpNoteDest(dest.Position)
                end
            end
        end
    end
end

AnonyTele = {
    state = TP,
    start = function() tpStart() end,
    stop = function(reason) tpStop(reason) end,

    toggle = function()
        if TP.enabled then
            tpStop("phím tắt")
        else
            tpStart()
            if TP.enabled then AnonyTeleSetToggle(true) end
        end
    end,

    oneShot = function()
        if not tpAlive(LocalPlayer) then
            tpNotify("Chưa có nhân vật", 3)
            return
        end
        local my = tpHrp(LocalPlayer)
        if isBlockedByLobby(my) then
            tpNotify("Bạn đang ở sảnh — bật 'Tele ở sảnh chờ' hoặc bấm CHƠI!", 3)
            return
        end
        if not tpPortalReady() then
            tpScanPortals(true)
            tpNotify("Đang quét vùng cổng — thử lại sau 1 giây", 2)
            return
        end
        local t = tpResolveTarget()
        if not t then
            tpNotify("Không có mục tiêu khả dụng để đẩy", 3)
            return
        end
        if not tpAlive(t) then
            tpNotify("Mục tiêu đang hồi sinh", 3)
            return
        end
        local tr = tpHrp(t)
        if isBlockedByLobby(tr) then
            tpNotify("Mục tiêu đang ở trong sảnh — bật 'Tele ở sảnh chờ'!", 3)
            return
        end
        if tpIsNearPortal(tr) then
            tpNotify("Mục tiêu đứng sát cổng — đợi họ rời ra", 3)
            return
        end
        local myPos = my and nmPos(my)
        local tgtPos = nmPos(tr)
        if myPos and tgtPos and tpFlingHitsPortal(myPos, tgtPos) then
            tpNotify("Hướng đẩy xuyên cổng — đổi vị trí rồi thử lại", 3)
            return
        end
        if my then TP.safeReturnCF = my.CFrame end
        local m = (TP.method == "Auto") and "Spin" or TP.method
        for _ = 1, 6 do
            tpTry(m, t)
            task.wait(0.02)
        end
        tpReturnToSafeSpot()
        tpCleanupSelf()
        tpNotify("Đã đẩy 1 phát → " .. t.Name, 2)
    end,

    pickNearest = function()
        local n = tpNearest()
        if not n then
            tpNotify("Không tìm thấy mục tiêu khả dụng", 3)
            return nil
        end
        TP.targetUserId, TP.targetName = n.UserId, n.Name
        TP.awaitPick = false
        Config.FlingTarget = n.Name
        tpNotify("Đã khóa mục tiêu: " .. n.Name, 2)
        return n
    end,

    clear = function()
        TP.targetUserId, TP.targetName = nil, ""
        Config.FlingTarget = ""
        tpNotify("Đã bỏ khóa mục tiêu", 2)
    end,

    diagnose = function()
        local portals = tpScanPortals(true)
        task.delay(0.4, function()
            local learned = 0
            for _ in pairs(PORTAL.learned) do learned = learned + 1 end
            tpNotify(
                "Vùng cổng: " .. tostring(#PORTAL.zones)
                .. " · Né cổng: " .. (TP.blockPortal and "BẬT" or "TẮT")
                .. " · Sảnh: " .. (Config.AllowLobbyTele and "cho phép" or "chặn")
                .. (learned > 0 and (" · Đã học: " .. learned) or ""),
                3
            )
        end)
        return portals
    end,

    setPower = function(v) TP.power = v; Config.FlingPower = v end,
    setSpin = function(v) TP.spin = v; Config.FlingSpin = v end,
    setMethod = function(v) TP.method = v; Config.FlingMethod = v; TP.best = nil end,
    setBlockPortal = function(v)
        TP.blockPortal = v
        Config.FlingBlockPortal = v
        if not v then tpRestorePortalTouch() else tpScanPortals(true) end
    end,
    setPortalRadius = function(v) TP.portalRadius = v; Config.FlingPortalRadius = v end,

    targetName = function()
        local p = tpPlayerByUid(TP.targetUserId)
        return p and p.Name or TP.targetName
    end,
}

AnonyAnon = {
    state = NM,
    setHideTag = function(v) NM.hideTag = v; Config.NmHideTag = v; if v then nmTagApply() else nmTagRestore() end end,
    setInvisible = function(v) NM.invisible = v; Config.NmInvisible = v; if v then nmBodyApply() else nmBodyRestore() end end,
    setBehind = function(v) NM.behind = v; Config.NmBehind = v end,
    setRetreat = function(v) NM.retreat = v; Config.NmRetreat = v end,
    setCooldown = function(v) NM.cooldown = v; Config.NmCooldown = v end,
}

-- ============================================================
-- NekoHub · module: src/ui/shell.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- SCREENGUI CHÍNH + LOGO CYBER EMBLEM + CÁC NÚT NỔI
----------------------------------------------------------------
for _, guiName in ipairs({ "AnonyLogoGui", "AnonyCustomHubGui" }) do
    pcall(function()
        local old = game:GetService("CoreGui"):FindFirstChild(guiName)
        if old then old:Destroy() end
    end)
    pcall(function()
        local pGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local old = pGui and pGui:FindFirstChild(guiName)
        if old then old:Destroy() end
    end)
end

local RootGui = Instance.new("ScreenGui")
RootGui.Name = "AnonyCustomHubGui"
RootGui.ResetOnSpawn = false
RootGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
RootGui.DisplayOrder = 10000
pcall(function() RootGui.Parent = game:GetService("CoreGui") end)
if not RootGui.Parent then RootGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

-- Khung thông báo Toast góc phải dưới
NotifyContainer = Instance.new("Frame")
NotifyContainer.Name = "ToastContainer"
NotifyContainer.Size = UDim2.new(0, 260, 0, 280)
NotifyContainer.Position = UDim2.new(1, -274, 1, -294)
NotifyContainer.BackgroundTransparency = 1
NotifyContainer.ZIndex = 60
NotifyContainer.Parent = RootGui

local notifyList = Instance.new("UIListLayout", NotifyContainer)
notifyList.VerticalAlignment = Enum.VerticalAlignment.Bottom
notifyList.Padding = UDim.new(0, 8)

-- LOGO NỔI NEKO EMBLEM
local lPos = Config.LogoPos or { xs = 0, xo = 14, ys = 0.5, yo = -25 }
local LogoFrame = Instance.new("Frame")
LogoFrame.Name = "NekoCyberLogo"
LogoFrame.Size = UDim2.new(0, 50, 0, 50)
LogoFrame.Position = UDim2.new(lPos.xs, lPos.xo, lPos.ys, lPos.yo)
LogoFrame.BackgroundColor3 = Color3.fromRGB(30, 21, 34)
LogoFrame.BackgroundTransparency = 0.08
LogoFrame.BorderSizePixel = 0
LogoFrame.ZIndex = 40
LogoFrame.Parent = RootGui
Instance.new("UICorner", LogoFrame).CornerRadius = UDim.new(0, 15)

-- Tai mèo: hai ô vuông xoay 45° nhô lên khỏi mép logo.
do
    local function nekoEar(xScale)
        local ear = Instance.new("Frame")
        ear.Size = UDim2.new(0, 13, 0, 13)
        ear.AnchorPoint = Vector2.new(0.5, 0.5)
        ear.Position = UDim2.new(xScale, 0, 0, 0)
        ear.Rotation = 45
        ear.BackgroundColor3 = Color3.fromRGB(30, 21, 34)
        ear.BorderSizePixel = 0
        ear.ZIndex = 39
        ear.Parent = LogoFrame
        local es = Instance.new("UIStroke", ear)
        es.Color = Color3.fromRGB(255, 138, 196)
        es.Thickness = 1.1
        es.Transparency = 0.2
    end
    nekoEar(0.24)
    nekoEar(0.76)
end

local logoStroke = Instance.new("UIStroke", LogoFrame)
logoStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
setFloatStrokeActive(logoStroke, true)

local logoScale = Instance.new("UIScale", LogoFrame)

local LogoInnerRing = Instance.new("Frame")
LogoInnerRing.Size = UDim2.new(0.84, 0, 0.84, 0)
LogoInnerRing.Position = UDim2.new(0.08, 0, 0.08, 0)
LogoInnerRing.BackgroundColor3 = Color3.fromRGB(48, 35, 55)
LogoInnerRing.BorderSizePixel = 0
LogoInnerRing.ZIndex = 41
LogoInnerRing.Parent = LogoFrame
Instance.new("UICorner", LogoInnerRing).CornerRadius = UDim.new(0, 12)

local innerGrad = Instance.new("UIGradient", LogoInnerRing)
innerGrad.Rotation = 45
innerGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(74, 32, 86)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(46, 24, 58)),
})

local LogoGlyph = Instance.new("TextLabel")
LogoGlyph.Size = UDim2.new(1, 0, 0.68, 0)
LogoGlyph.Position = UDim2.new(0, 0, 0.04, 0)
LogoGlyph.BackgroundTransparency = 1
ApplyFont(LogoGlyph, Enum.FontWeight.ExtraBold)
LogoGlyph.Text = "🐱"
LogoGlyph.TextSize = 22
LogoGlyph.TextColor3 = Color3.fromRGB(255, 255, 255)
LogoGlyph.ZIndex = 42
LogoGlyph.Parent = LogoInnerRing

local glyphGrad = Instance.new("UIGradient", LogoGlyph)
glyphGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 160, 215)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(206, 168, 255)),
})

local LogoSubTag = Instance.new("TextLabel")
LogoSubTag.Size = UDim2.new(1, 0, 0.28, 0)
LogoSubTag.Position = UDim2.new(0, 0, 0.68, 0)
LogoSubTag.BackgroundTransparency = 1
ApplyFont(LogoSubTag, Enum.FontWeight.Bold)
LogoSubTag.Text = "NEKO"
LogoSubTag.TextSize = 8
LogoSubTag.TextColor3 = Color3.fromRGB(255, 190, 225)
LogoSubTag.ZIndex = 42
LogoSubTag.Parent = LogoInnerRing

local LogoCustomImg = Instance.new("ImageLabel")
LogoCustomImg.Size = UDim2.new(0.88, 0, 0.88, 0)
LogoCustomImg.Position = UDim2.new(0.06, 0, 0.06, 0)
LogoCustomImg.BackgroundTransparency = 1
LogoCustomImg.ScaleType = Enum.ScaleType.Fit
LogoCustomImg.ZIndex = 43
LogoCustomImg.Visible = false
LogoCustomImg.Parent = LogoFrame
Instance.new("UICorner", LogoCustomImg).CornerRadius = UDim.new(0, 12)

local function ApplyCustomLogo(rawId)
    local clean = tostring(rawId or ""):gsub("%s+", "")
    if clean ~= "" then
        local num = clean:match("%d+")
        LogoCustomImg.Image = num and ("rbxthumb://type=Asset&id=" .. num .. "&w=420&h=420") or clean
        LogoCustomImg.Visible = true
        LogoInnerRing.Visible = false
    else
        LogoCustomImg.Visible = false
        LogoInnerRing.Visible = true
    end
end
ApplyCustomLogo(Config.CustomLogoId)

local LogoBtn = Instance.new("TextButton")
LogoBtn.Size = UDim2.new(1, 0, 1, 0)
LogoBtn.BackgroundTransparency = 1
LogoBtn.Text = ""
LogoBtn.ZIndex = 45
LogoBtn.Parent = LogoFrame

LogoBtn.MouseButton1Down:Connect(function()
    TweenService:Create(logoScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.9 }):Play()
end)
LogoBtn.MouseButton1Up:Connect(function()
    TweenService:Create(logoScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end)
LogoBtn.MouseLeave:Connect(function()
    TweenService:Create(logoScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end)

local function makeDraggableFloat(b, posKey, targetFrame)
    local frameToMove = targetFrame or b
    local dragging, moved, startPos, startBtnPos, activeInput = false, false, nil, nil, nil
    b.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, moved, startPos, startBtnPos, activeInput = true, false, input.Position, frameToMove.Position, input
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    activeInput = nil
                    if moved and posKey then
                        local p = frameToMove.Position
                        Config[posKey] = { xs = p.X.Scale, xo = p.X.Offset, ys = p.Y.Scale, yo = p.Y.Offset }
                        SaveConfig()
                    end
                end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input == activeInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
            local delta = input.Position - startPos
            if delta.Magnitude > 6 then moved = true end
            frameToMove.Position = UDim2.new(startBtnPos.X.Scale, startBtnPos.X.Offset + delta.X, startBtnPos.Y.Scale, startBtnPos.Y.Offset + delta.Y)
        end
    end)
    return function() return moved end, function() moved = false end
end

local getLogoMoved, resetLogoMoved = makeDraggableFloat(LogoBtn, "LogoPos", LogoFrame)

local function createNeonFloatBtn(nameText, posCfg, visibleCfg, posKey)
    local fSize = tonumber(Config.FloatSize) or 46
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, fSize, 0, fSize)
    btn.Position = UDim2.new(posCfg.xs, posCfg.xo, posCfg.ys, posCfg.yo)
    btn.BackgroundColor3 = Color3.fromRGB(34, 24, 39)
    btn.BackgroundTransparency = 0.18
    btn.BorderSizePixel = 0
    btn.Text = nameText
    btn.TextColor3 = Color3.fromRGB(250, 240, 248)
    btn.TextScaled = false
    btn.TextSize = 12
    ApplyFont(btn, Enum.FontWeight.Bold)
    btn.ZIndex = 35
    btn.Visible = visibleCfg == true
    btn.Parent = RootGui
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 13)
    local stroke = Instance.new("UIStroke", btn)
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    setFloatStrokeActive(stroke, false)
    local getMoved, resetMoved = makeDraggableFloat(btn, posKey)
    return btn, stroke, getMoved, resetMoved
end

local function getAimlockTarget()
    Camera = workspace.CurrentCamera
    if not Camera then return nil end
    local camPos = Camera.CFrame.Position
    local camLook = Camera.CFrame.LookVector
    local bestTarget = nil
    local bestScore = -math.huge

    local function checkTarget(tChar)
        if tChar and tChar ~= LocalPlayer.Character and tChar.Parent and not isBlockedByLobby(tChar) then
            local tHum = tChar:FindFirstChildOfClass("Humanoid")
            local tHrp = tChar:FindFirstChild("HumanoidRootPart") or tChar:FindFirstChild("Torso") or tChar:FindFirstChild("UpperTorso")
            if tHum and tHrp and tHum.Health > 0 then
                local offset = tHrp.Position - camPos
                local dist = offset.Magnitude
                if dist > 0 and dist < 2000 then
                    local dot = camLook:Dot(offset.Unit)
                    if dot > 0 then
                        local score = dot * 1000 - dist
                        if score > bestScore then
                            bestScore = score
                            bestTarget = tChar
                        end
                    end
                end
            end
        end
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then checkTarget(player.Character) end
    end
    return bestTarget
end

local function toggleAimlock(state)
    if state ~= nil then
        Config.AimlockEnabled = state
    else
        Config.AimlockEnabled = not Config.AimlockEnabled
    end
    if Config.AimlockEnabled then
        aimlockTargetChar = getAimlockTarget()
        if not aimlockTargetChar then Config.AimlockEnabled = false end
    else
        aimlockTargetChar = nil
    end
    if aimlockFloatBtn then aimlockFloatBtn.Text = Config.AimlockEnabled and "Locked" or "Aim" end
    if aimlockFloatStroke then setFloatStrokeActive(aimlockFloatStroke, Config.AimlockEnabled) end
end

local fPos = Config.AimlockFloatPos or { xs = 0.88, xo = 0, ys = 0.44, yo = 0 }
local getFloatMoved, resetFloatMoved
aimlockFloatBtn, aimlockFloatStroke, getFloatMoved, resetFloatMoved = createNeonFloatBtn("Aim", fPos, Config.AimlockFloatVisible, "AimlockFloatPos")
aimlockFloatBtn.MouseButton1Click:Connect(function()
    if getFloatMoved() then resetFloatMoved() return end
    toggleAimlock()
end)

local vPos = Config.VoidTPFloatPos or { xs = 0.88, xo = 0, ys = 0.54, yo = 0 }
local getVoidFloatMoved, resetVoidFloatMoved
voidTPFloatBtn, voidTPFloatStroke, getVoidFloatMoved, resetVoidFloatMoved = createNeonFloatBtn("Void", vPos, Config.VoidTPFloatVisible, "VoidTPFloatPos")
voidTPFloatBtn.MouseButton1Click:Connect(function()
    if getVoidFloatMoved() then resetVoidFloatMoved() return end
    triggerVoidTP()
end)

local pPos = Config.FlingFloatPos or { xs = 0.88, xo = 0, ys = 0.34, yo = 0 }
local getFlingFloatMoved, resetFlingFloatMoved
flingFloatBtn, flingFloatStroke, getFlingFloatMoved, resetFlingFloatMoved = createNeonFloatBtn("Push", pPos, Config.FlingFloatVisible, "FlingFloatPos")
flingFloatBtn.MouseButton1Click:Connect(function()
    if getFlingFloatMoved() then resetFlingFloatMoved() return end
    AnonyTele.toggle()
end)

RunService.RenderStepped:Connect(function()
    if not HUB.running then return end
    if Config.AimlockEnabled and aimlockTargetChar then
        local tHum = aimlockTargetChar:FindFirstChildOfClass("Humanoid")
        local tHrp = aimlockTargetChar:FindFirstChild("HumanoidRootPart")
        if not aimlockTargetChar.Parent or not tHum or not tHrp or tHum.Health <= 0 or isBlockedByLobby(aimlockTargetChar) then
            toggleAimlock(false)
        else
            local aimPart = aimlockTargetChar:FindFirstChild("Head") or tHrp
            Camera = Camera or workspace.CurrentCamera
            if Camera then
                Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, aimPart.Position)
            end
        end
    end
end)

-- ============================================================
-- NekoHub · module: src/ui/main_window.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- GIAO DIỆN CHÍNH (ĐẦY ĐỦ 5 TAB + FONT TIẾNG VIỆT CHUẨN)
----------------------------------------------------------------
local MainFrame = Instance.new("Frame")
MainFrame.Name = "AnonyMainWindow"
MainFrame.Size = UDim2.new(0, 520, 0, 360)
MainFrame.Position = UDim2.new(0.5, -260, 0.5, -180)
MainFrame.BackgroundColor3 = Color3.fromRGB(26, 18, 30)
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.ZIndex = 10
MainFrame.Parent = RootGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 14)

local mainStroke = Instance.new("UIStroke", MainFrame)
mainStroke.Color = Color3.fromRGB(96, 66, 104)
mainStroke.Thickness = 1.4

local mainScale = Instance.new("UIScale", MainFrame)

local function getResponsiveScale()
    local cam = workspace.CurrentCamera
    if not cam then return 1 end
    local vp = cam.ViewportSize
    if vp.Y > 0 and vp.Y < 410 then
        return math.clamp((vp.Y - 24) / 360, 0.72, 1)
    end
    return 1
end
mainScale.Scale = getResponsiveScale()

local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.new(1, 0, 0, 44)
TopBar.BackgroundColor3 = Color3.fromRGB(34, 24, 39)
TopBar.BorderSizePixel = 0
TopBar.ZIndex = 11
TopBar.Parent = MainFrame

local topDivider = Instance.new("Frame")
topDivider.Size = UDim2.new(1, 0, 0, 1)
topDivider.Position = UDim2.new(0, 0, 1, -1)
topDivider.BackgroundColor3 = Color3.fromRGB(74, 52, 80)
topDivider.BorderSizePixel = 0
topDivider.ZIndex = 12
topDivider.Parent = TopBar

do
    local dragging, dragStart, startPos, activeInput = false, nil, nil, nil
    TopBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos, activeInput = true, input.Position, MainFrame.Position, input
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    activeInput = nil
                end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input == activeInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

local BrandBadge = Instance.new("Frame")
BrandBadge.Size = UDim2.new(0, 26, 0, 26)
BrandBadge.Position = UDim2.new(0, 12, 0.5, -13)
BrandBadge.BackgroundColor3 = Color3.fromRGB(51, 37, 58)
BrandBadge.BorderSizePixel = 0
BrandBadge.ZIndex = 12
BrandBadge.Parent = TopBar
Instance.new("UICorner", BrandBadge).CornerRadius = UDim.new(0, 8)
local bStroke = Instance.new("UIStroke", BrandBadge)
bStroke.Color = Color3.fromRGB(255, 138, 196)
bStroke.Thickness = 1.2

local BrandGlyph = Instance.new("TextLabel")
BrandGlyph.Size = UDim2.new(1, 0, 1, 0)
BrandGlyph.BackgroundTransparency = 1
ApplyFont(BrandGlyph, Enum.FontWeight.ExtraBold)
BrandGlyph.Text = "🐱"
BrandGlyph.TextSize = 14
BrandGlyph.TextColor3 = Color3.fromRGB(255, 150, 205)
BrandGlyph.ZIndex = 13
BrandGlyph.Parent = BrandBadge

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(0, 160, 0, 18)
TitleLbl.Position = UDim2.new(0, 46, 0, 6)
TitleLbl.BackgroundTransparency = 1
ApplyFont(TitleLbl, Enum.FontWeight.ExtraBold)
TitleLbl.Text = "NEKO HUB"
TitleLbl.TextSize = 15
TitleLbl.TextColor3 = Color3.fromRGB(252, 242, 250)
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.ZIndex = 12
TitleLbl.Parent = TopBar

-- Chữ tiêu đề chuyển màu hồng sakura → tím oải hương.
do
    local titleGrad = Instance.new("UIGradient", TitleLbl)
    titleGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 158, 208)),
        ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 205, 232)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(198, 160, 255)),
    })
end

local SubTitleLbl = Instance.new("TextLabel")
SubTitleLbl.Size = UDim2.new(0, 330, 0, 14)
SubTitleLbl.Position = UDim2.new(0, 46, 0, 24)
SubTitleLbl.BackgroundTransparency = 1
ApplyFont(SubTitleLbl, Enum.FontWeight.Medium)
SubTitleLbl.Text = "Anime Ability Arena · Neko Edition 🐾"
SubTitleLbl.TextSize = 11
SubTitleLbl.TextColor3 = Color3.fromRGB(170, 146, 180)
SubTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
SubTitleLbl.ZIndex = 12
SubTitleLbl.Parent = TopBar

local HideBtn = Instance.new("TextButton")
HideBtn.Size = UDim2.new(0, 30, 0, 26)
HideBtn.Position = UDim2.new(1, -40, 0.5, -13)
HideBtn.BackgroundColor3 = Color3.fromRGB(53, 39, 60)
HideBtn.BorderSizePixel = 0
ApplyFont(HideBtn, Enum.FontWeight.Bold)
HideBtn.Text = "-"
HideBtn.TextSize = 16
HideBtn.TextColor3 = Color3.fromRGB(236, 220, 236)
HideBtn.ZIndex = 12
HideBtn.Parent = TopBar
Instance.new("UICorner", HideBtn).CornerRadius = UDim.new(0, 8)

local uiVisible = true
local minimizeKey = Enum.KeyCode.LeftControl
local lastToggleTime = 0

local function toggleUI(forceState)
    local now = tick()
    if forceState == nil and now - lastToggleTime < 0.2 then return end
    lastToggleTime = now
    if forceState ~= nil then
        uiVisible = forceState
    else
        uiVisible = not uiVisible
    end

    local targetScale = getResponsiveScale()
    if uiVisible then
        MainFrame.Visible = true
        mainScale.Scale = targetScale * 0.93
        TweenService:Create(mainScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetScale }):Play()
    else
        local tw = TweenService:Create(mainScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = targetScale * 0.93 })
        tw:Play()
        tw.Completed:Connect(function()
            if not uiVisible then MainFrame.Visible = false end
        end)
    end
end

HideBtn.MouseButton1Click:Connect(function() toggleUI(false) end)
LogoBtn.MouseButton1Click:Connect(function()
    if getLogoMoved() then resetLogoMoved() return end
    toggleUI()
end)

-- Cột Sidebar bên trái chứa đầy đủ 5 Tab
local Sidebar = Instance.new("Frame")
Sidebar.Name = "Sidebar"
Sidebar.Size = UDim2.new(0, 144, 1, -44)
Sidebar.Position = UDim2.new(0, 0, 0, 44)
Sidebar.BackgroundColor3 = Color3.fromRGB(29, 20, 33)
Sidebar.BorderSizePixel = 0
Sidebar.ZIndex = 11
Sidebar.Parent = MainFrame

-- Đường kẻ phân cách nằm trên MainFrame (không nằm trong Sidebar để tránh xung đột UIListLayout)
local sideDivider = Instance.new("Frame")
sideDivider.Size = UDim2.new(0, 1, 1, -44)
sideDivider.Position = UDim2.new(0, 144, 0, 44)
sideDivider.BackgroundColor3 = Color3.fromRGB(74, 52, 80)
sideDivider.BorderSizePixel = 0
sideDivider.ZIndex = 12
sideDivider.Parent = MainFrame

local SidePad = Instance.new("UIPadding", Sidebar)
SidePad.PaddingTop = UDim.new(0, 10)
SidePad.PaddingLeft = UDim.new(0, 8)
SidePad.PaddingRight = UDim.new(0, 8)

local SideList = Instance.new("UIListLayout", Sidebar)
SideList.Padding = UDim.new(0, 7)
SideList.SortOrder = Enum.SortOrder.LayoutOrder

local ContentHolder = Instance.new("Frame")
ContentHolder.Name = "ContentHolder"
ContentHolder.Size = UDim2.new(1, -145, 1, -44)
ContentHolder.Position = UDim2.new(0, 145, 0, 44)
ContentHolder.BackgroundTransparency = 1
ContentHolder.ZIndex = 11
ContentHolder.Parent = MainFrame

-- ============================================================
-- NekoHub · module: src/ui/components.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- ENGINE DỰNG COMPONENT GIAO DIỆN CUSTOM
----------------------------------------------------------------
local AllTabs = {}
local ActiveTabObj = nil
local tabOrderCounter = 0

local function CreateTab(title, tagText)
    local TabObj = {}
    tabOrderCounter = tabOrderCounter + 1

    local tabBtn = Instance.new("TextButton")
    tabBtn.Name = "Tab_" .. title
    tabBtn.Size = UDim2.new(1, 0, 0, 38)
    tabBtn.BackgroundColor3 = Color3.fromRGB(44, 32, 50)
    tabBtn.BackgroundTransparency = 0.45
    tabBtn.BorderSizePixel = 0
    tabBtn.Text = ""
    tabBtn.AutoButtonColor = false
    tabBtn.LayoutOrder = tabOrderCounter
    tabBtn.ZIndex = 12
    tabBtn.Parent = Sidebar
    Instance.new("UICorner", tabBtn).CornerRadius = UDim.new(0, 9)

    local tabStroke = Instance.new("UIStroke", tabBtn)
    tabStroke.Color = Color3.fromRGB(74, 53, 80)
    tabStroke.Thickness = 1

    local indicator = Instance.new("Frame")
    indicator.Size = UDim2.new(0, 3, 0, 20)
    indicator.Position = UDim2.new(0, 4, 0.5, -10)
    indicator.BackgroundColor3 = Color3.fromRGB(255, 138, 196)
    indicator.BorderSizePixel = 0
    indicator.Visible = false
    indicator.ZIndex = 13
    indicator.Parent = tabBtn
    Instance.new("UICorner", indicator).CornerRadius = UDim.new(1, 0)

    local iconBadge = Instance.new("TextLabel")
    iconBadge.Size = UDim2.new(0, 30, 0, 18)
    iconBadge.Position = UDim2.new(0, 10, 0.5, -9)
    iconBadge.BackgroundColor3 = Color3.fromRGB(57, 41, 65)
    iconBadge.BorderSizePixel = 0
    ApplyFont(iconBadge, Enum.FontWeight.Bold)
    iconBadge.Text = tagText or "TAB"
    iconBadge.TextSize = 10
    iconBadge.TextColor3 = Color3.fromRGB(196, 168, 206)
    iconBadge.ZIndex = 13
    iconBadge.Parent = tabBtn
    Instance.new("UICorner", iconBadge).CornerRadius = UDim.new(0, 5)

    local nameLbl = Instance.new("TextLabel")
    nameLbl.Size = UDim2.new(1, -46, 1, 0)
    nameLbl.Position = UDim2.new(0, 45, 0, 0)
    nameLbl.BackgroundTransparency = 1
    ApplyFont(nameLbl, Enum.FontWeight.SemiBold)
    nameLbl.Text = title
    nameLbl.TextSize = 13
    nameLbl.TextColor3 = Color3.fromRGB(214, 188, 222)
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.ZIndex = 13
    nameLbl.Parent = tabBtn

    local page = Instance.new("ScrollingFrame")
    page.Name = title .. "Page"
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 4
    page.ScrollBarImageColor3 = Color3.fromRGB(255, 132, 192)
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.ScrollingDirection = Enum.ScrollingDirection.Y
    page.Visible = false
    page.ZIndex = 12
    page.Parent = ContentHolder

    local pagePad = Instance.new("UIPadding", page)
    pagePad.PaddingTop = UDim.new(0, 10)
    pagePad.PaddingBottom = UDim.new(0, 24)
    pagePad.PaddingLeft = UDim.new(0, 12)
    pagePad.PaddingRight = UDim.new(0, 14)

    local pageList = Instance.new("UIListLayout", page)
    pageList.Padding = UDim.new(0, 8)
    pageList.SortOrder = Enum.SortOrder.LayoutOrder

    local function syncCanvas()
        page.CanvasSize = UDim2.new(0, 0, 0, pageList.AbsoluteContentSize.Y + 36)
    end
    pageList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncCanvas)

    local orderCounter = 0
    local function nextOrder()
        orderCounter = orderCounter + 1
        return orderCounter
    end

    function TabObj:Select()
        if ActiveTabObj then
            ActiveTabObj.Page.Visible = false
            ActiveTabObj.Indicator.Visible = false
            TweenService:Create(ActiveTabObj.Btn, TweenInfo.new(0.15), {
                BackgroundTransparency = 0.45,
                BackgroundColor3 = Color3.fromRGB(44, 32, 50)
            }):Play()
            ActiveTabObj.TabStroke.Color = Color3.fromRGB(74, 53, 80)
            ActiveTabObj.NameLbl.TextColor3 = Color3.fromRGB(214, 188, 222)
            ActiveTabObj.IconBadge.TextColor3 = Color3.fromRGB(196, 168, 206)
            ActiveTabObj.IconBadge.BackgroundColor3 = Color3.fromRGB(57, 41, 65)
        end
        ActiveTabObj = TabObj
        page.Visible = true
        indicator.Visible = true
        syncCanvas()
        TweenService:Create(tabBtn, TweenInfo.new(0.15), {
            BackgroundTransparency = 0,
            BackgroundColor3 = Color3.fromRGB(58, 42, 66)
        }):Play()
        tabStroke.Color = Color3.fromRGB(236, 124, 184)
        nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
        iconBadge.TextColor3 = Color3.fromRGB(42, 26, 40)
        iconBadge.BackgroundColor3 = Color3.fromRGB(255, 138, 196)
    end

    TabObj.Btn = tabBtn
    TabObj.TabStroke = tabStroke
    TabObj.Page = page
    TabObj.Indicator = indicator
    TabObj.NameLbl = nameLbl
    TabObj.IconBadge = iconBadge
    TabObj.SyncCanvas = syncCanvas

    tabBtn.MouseButton1Click:Connect(function() TabObj:Select() end)
    table.insert(AllTabs, TabObj)

    function TabObj:AddSection(secTitle)
        local wrap = Instance.new("Frame")
        wrap.Size = UDim2.new(1, 0, 0, 22)
        wrap.BackgroundTransparency = 1
        wrap.LayoutOrder = nextOrder()
        wrap.ZIndex = 13
        wrap.Parent = page

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, 0, 1, 0)
        lbl.BackgroundTransparency = 1
        ApplyFont(lbl, Enum.FontWeight.Bold)
        lbl.Text = "🐾 " .. tostring(secTitle)
        lbl.TextSize = 12
        lbl.TextColor3 = Color3.fromRGB(255, 140, 198)
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.ZIndex = 14
        lbl.Parent = wrap
        syncCanvas()
    end

    function TabObj:AddStatusCard(initTitle, initDesc)
        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 56)
        card.BackgroundColor3 = Color3.fromRGB(41, 30, 47)
        card.BorderSizePixel = 0
        card.LayoutOrder = nextOrder()
        card.ZIndex = 13
        card.Parent = page
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)

        local st = Instance.new("UIStroke", card)
        st.Color = Color3.fromRGB(236, 124, 184)
        st.Thickness = 1.1
        st.Transparency = 0.45

        local dot = Instance.new("Frame")
        dot.Size = UDim2.new(0, 10, 0, 10)
        dot.Position = UDim2.new(0, 12, 0, 13)
        dot.BackgroundColor3 = Color3.fromRGB(150, 124, 152)
        dot.BorderSizePixel = 0
        dot.ZIndex = 14
        dot.Parent = card
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

        local tLbl = Instance.new("TextLabel")
        tLbl.Size = UDim2.new(1, -38, 0, 18)
        tLbl.Position = UDim2.new(0, 28, 0, 9)
        tLbl.BackgroundTransparency = 1
        ApplyFont(tLbl, Enum.FontWeight.Bold)
        tLbl.Text = initTitle or ""
        tLbl.TextSize = 13
        tLbl.TextColor3 = Color3.fromRGB(252, 242, 250)
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.ZIndex = 14
        tLbl.Parent = card

        local dLbl = Instance.new("TextLabel")
        dLbl.Size = UDim2.new(1, -24, 0, 18)
        dLbl.Position = UDim2.new(0, 12, 0, 30)
        dLbl.BackgroundTransparency = 1
        ApplyFont(dLbl, Enum.FontWeight.Medium)
        dLbl.Text = initDesc or ""
        dLbl.TextSize = 11
        dLbl.TextColor3 = Color3.fromRGB(188, 164, 198)
        dLbl.TextXAlignment = Enum.TextXAlignment.Left
        dLbl.ZIndex = 14
        dLbl.Parent = card

        syncCanvas()
        return {
            SetTitle = function(_, txt) tLbl.Text = tostring(txt) end,
            SetDesc = function(_, txt) dLbl.Text = tostring(txt) end,
            SetActive = function(_, isOn)
                dot.BackgroundColor3 = isOn and Color3.fromRGB(255, 138, 196) or Color3.fromRGB(150, 124, 152)
            end
        }
    end

    function TabObj:AddToggle(_, opts)
        local state = opts.Default == true
        local hasDesc = opts.Description and opts.Description ~= ""

        local card = Instance.new("TextButton")
        card.Size = UDim2.new(1, 0, 0, hasDesc and 54 or 42)
        card.BackgroundColor3 = Color3.fromRGB(38, 27, 43)
        card.BorderSizePixel = 0
        card.Text = ""
        card.AutoButtonColor = false
        card.LayoutOrder = nextOrder()
        card.ZIndex = 13
        card.Parent = page
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)

        local st = Instance.new("UIStroke", card)
        st.Color = state and Color3.fromRGB(232, 120, 180) or Color3.fromRGB(76, 54, 82)
        st.Thickness = 1

        local tLbl = Instance.new("TextLabel")
        tLbl.Size = UDim2.new(1, -66, 0, 18)
        tLbl.Position = UDim2.new(0, 12, 0, hasDesc and 8 or 12)
        tLbl.BackgroundTransparency = 1
        ApplyFont(tLbl, Enum.FontWeight.SemiBold)
        tLbl.Text = opts.Title or "Toggle"
        tLbl.TextSize = 13
        tLbl.TextColor3 = Color3.fromRGB(250, 238, 248)
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.ZIndex = 14
        tLbl.Parent = card

        if hasDesc then
            local dLbl = Instance.new("TextLabel")
            dLbl.Size = UDim2.new(1, -66, 0, 16)
            dLbl.Position = UDim2.new(0, 12, 0, 29)
            dLbl.BackgroundTransparency = 1
            ApplyFont(dLbl, Enum.FontWeight.Medium)
            dLbl.Text = opts.Description
            dLbl.TextSize = 11
            dLbl.TextColor3 = Color3.fromRGB(176, 152, 186)
            dLbl.TextXAlignment = Enum.TextXAlignment.Left
            dLbl.ZIndex = 14
            dLbl.Parent = card
        end

        local pill = Instance.new("Frame")
        pill.Size = UDim2.new(0, 40, 0, 20)
        pill.Position = UDim2.new(1, -52, 0.5, -10)
        pill.BackgroundColor3 = state and Color3.fromRGB(255, 132, 192) or Color3.fromRGB(78, 56, 84)
        pill.BorderSizePixel = 0
        pill.ZIndex = 14
        pill.Parent = card
        Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)

        local knob = Instance.new("Frame")
        knob.Size = UDim2.new(0, 14, 0, 14)
        knob.Position = state and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)
        knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        knob.BorderSizePixel = 0
        knob.ZIndex = 15
        knob.Parent = pill
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

        local obj = { Value = state }

        local function render(val, skipCb)
            state = val == true
            obj.Value = state
            TweenService:Create(pill, TweenInfo.new(0.16), {
                BackgroundColor3 = state and Color3.fromRGB(255, 132, 192) or Color3.fromRGB(78, 56, 84)
            }):Play()
            TweenService:Create(knob, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Position = state and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)
            }):Play()
            st.Color = state and Color3.fromRGB(232, 120, 180) or Color3.fromRGB(76, 54, 82)
            if not skipCb and opts.Callback then opts.Callback(state) end
        end

        function obj:Set(val)
            render(val, false)
        end

        card.MouseButton1Click:Connect(function()
            render(not state, false)
        end)

        syncCanvas()
        return obj
    end

    function TabObj:AddSlider(_, opts)
        local minV = opts.Min or 0
        local maxV = opts.Max or 100
        local round = opts.Rounding or 0
        local curV = math.clamp(opts.Default or minV, minV, maxV)

        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 54)
        card.BackgroundColor3 = Color3.fromRGB(38, 27, 43)
        card.BorderSizePixel = 0
        card.LayoutOrder = nextOrder()
        card.ZIndex = 13
        card.Parent = page
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)

        local st = Instance.new("UIStroke", card)
        st.Color = Color3.fromRGB(76, 54, 82)
        st.Thickness = 1

        local tLbl = Instance.new("TextLabel")
        tLbl.Size = UDim2.new(1, -80, 0, 18)
        tLbl.Position = UDim2.new(0, 12, 0, 7)
        tLbl.BackgroundTransparency = 1
        ApplyFont(tLbl, Enum.FontWeight.SemiBold)
        tLbl.Text = opts.Title or "Slider"
        tLbl.TextSize = 13
        tLbl.TextColor3 = Color3.fromRGB(250, 238, 248)
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.ZIndex = 14
        tLbl.Parent = card

        local vLbl = Instance.new("TextLabel")
        vLbl.Size = UDim2.new(0, 66, 0, 18)
        vLbl.Position = UDim2.new(1, -78, 0, 7)
        vLbl.BackgroundTransparency = 1
        ApplyFont(vLbl, Enum.FontWeight.Bold)
        vLbl.Text = tostring(curV)
        vLbl.TextSize = 13
        vLbl.TextColor3 = Color3.fromRGB(255, 138, 196)
        vLbl.TextXAlignment = Enum.TextXAlignment.Right
        vLbl.ZIndex = 14
        vLbl.Parent = card

        local track = Instance.new("TextButton")
        track.Size = UDim2.new(1, -24, 0, 8)
        track.Position = UDim2.new(0, 12, 0, 33)
        track.BackgroundColor3 = Color3.fromRGB(66, 48, 73)
        track.BorderSizePixel = 0
        track.Text = ""
        track.AutoButtonColor = false
        track.ZIndex = 14
        track.Parent = card
        Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

        local pct0 = (maxV > minV) and ((curV - minV) / (maxV - minV)) or 0
        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(pct0, 0, 1, 0)
        fill.BackgroundColor3 = Color3.fromRGB(255, 140, 198)
        fill.BorderSizePixel = 0
        fill.ZIndex = 15
        fill.Parent = track
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

        local thumb = Instance.new("Frame")
        thumb.Size = UDim2.new(0, 14, 0, 14)
        thumb.Position = UDim2.new(pct0, -7, 0.5, -7)
        thumb.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        thumb.BorderSizePixel = 0
        thumb.ZIndex = 16
        thumb.Parent = track
        Instance.new("UICorner", thumb).CornerRadius = UDim.new(1, 0)

        local function updateFromX(absX)
            local rel = math.clamp((absX - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            local raw = minV + (maxV - minV) * rel
            local mult = 10 ^ round
            local val = math.floor(raw * mult + 0.5) / mult
            curV = val
            vLbl.Text = tostring(val)
            fill.Size = UDim2.new(rel, 0, 1, 0)
            thumb.Position = UDim2.new(rel, -7, 0.5, -7)
            if opts.Callback then opts.Callback(val) end
        end

        local dragging, activeInput = false, nil
        track.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                activeInput = input
                page.ScrollingEnabled = false
                updateFromX(input.Position.X)
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then
                        dragging = false
                        activeInput = nil
                        page.ScrollingEnabled = true
                    end
                end)
            end
        end)
        UserInputService.InputChanged:Connect(function(input)
            if dragging and (input == activeInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
                updateFromX(input.Position.X)
            end
        end)
        syncCanvas()
    end

    function TabObj:AddDropdown(_, opts)
        local values = opts.Values or {}
        local selected = opts.Default
        local expanded = false

        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 42)
        card.BackgroundColor3 = Color3.fromRGB(38, 27, 43)
        card.BorderSizePixel = 0
        card.ClipsDescendants = true
        card.LayoutOrder = nextOrder()
        card.ZIndex = 13
        card.Parent = page
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)

        local st = Instance.new("UIStroke", card)
        st.Color = Color3.fromRGB(76, 54, 82)
        st.Thickness = 1

        local headerBtn = Instance.new("TextButton")
        headerBtn.Size = UDim2.new(1, 0, 0, 42)
        headerBtn.BackgroundTransparency = 1
        headerBtn.Text = ""
        headerBtn.ZIndex = 14
        headerBtn.Parent = card

        local tLbl = Instance.new("TextLabel")
        tLbl.Size = UDim2.new(0.55, -12, 1, 0)
        tLbl.Position = UDim2.new(0, 12, 0, 0)
        tLbl.BackgroundTransparency = 1
        ApplyFont(tLbl, Enum.FontWeight.SemiBold)
        tLbl.Text = opts.Title or "Dropdown"
        tLbl.TextSize = 13
        tLbl.TextColor3 = Color3.fromRGB(250, 238, 248)
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.ZIndex = 15
        tLbl.Parent = headerBtn

        local valLbl = Instance.new("TextLabel")
        valLbl.Size = UDim2.new(0.45, -14, 1, 0)
        valLbl.Position = UDim2.new(0.55, 0, 0, 0)
        valLbl.BackgroundTransparency = 1
        ApplyFont(valLbl, Enum.FontWeight.Bold)
        valLbl.Text = (selected and selected ~= "" and tostring(selected) or "Chưa chọn") .. "  [v]"
        valLbl.TextSize = 12
        valLbl.TextColor3 = Color3.fromRGB(255, 138, 196)
        valLbl.TextXAlignment = Enum.TextXAlignment.Right
        valLbl.ZIndex = 15
        valLbl.Parent = headerBtn

        local listHolder = Instance.new("Frame")
        listHolder.Size = UDim2.new(1, -16, 0, 0)
        listHolder.Position = UDim2.new(0, 8, 0, 44)
        listHolder.BackgroundTransparency = 1
        listHolder.ZIndex = 14
        listHolder.Parent = card

        local lLayout = Instance.new("UIListLayout", listHolder)
        lLayout.Padding = UDim.new(0, 4)

        local function rebuildOptions()
            for _, ch in ipairs(listHolder:GetChildren()) do
                if ch:IsA("TextButton") or ch:IsA("TextLabel") then ch:Destroy() end
            end
            if #values == 0 then
                local emptyLbl = Instance.new("TextLabel")
                emptyLbl.Size = UDim2.new(1, 0, 0, 28)
                emptyLbl.BackgroundColor3 = Color3.fromRGB(50, 36, 57)
                emptyLbl.BorderSizePixel = 0
                ApplyFont(emptyLbl, Enum.FontWeight.Medium)
                emptyLbl.Text = "Chưa có người chơi khác trong server"
                emptyLbl.TextSize = 12
                emptyLbl.TextColor3 = Color3.fromRGB(184, 160, 194)
                emptyLbl.ZIndex = 15
                emptyLbl.Parent = listHolder
                Instance.new("UICorner", emptyLbl).CornerRadius = UDim.new(0, 7)
                card.Size = expanded and UDim2.new(1, 0, 0, 80) or UDim2.new(1, 0, 0, 42)
                syncCanvas()
                return
            end
            for _, item in ipairs(values) do
                local itemStr = tostring(item)
                local optBtn = Instance.new("TextButton")
                optBtn.Size = UDim2.new(1, 0, 0, 28)
                optBtn.BackgroundColor3 = (selected == item) and Color3.fromRGB(224, 114, 174) or Color3.fromRGB(52, 38, 59)
                optBtn.BorderSizePixel = 0
                ApplyFont(optBtn, Enum.FontWeight.SemiBold)
                optBtn.Text = "  " .. itemStr
                optBtn.TextSize = 12
                optBtn.TextColor3 = Color3.fromRGB(252, 242, 250)
                optBtn.TextXAlignment = Enum.TextXAlignment.Left
                optBtn.ZIndex = 15
                optBtn.Parent = listHolder
                Instance.new("UICorner", optBtn).CornerRadius = UDim.new(0, 7)

                optBtn.MouseButton1Click:Connect(function()
                    selected = item
                    expanded = false
                    valLbl.Text = itemStr .. "  [v]"
                    card.Size = UDim2.new(1, 0, 0, 42)
                    rebuildOptions()
                    if opts.Callback then opts.Callback(item) end
                end)
            end
            if expanded then
                local totalH = 48 + (#values * 32)
                card.Size = UDim2.new(1, 0, 0, math.max(totalH, 78))
            else
                card.Size = UDim2.new(1, 0, 0, 42)
            end
            syncCanvas()
        end

        headerBtn.MouseButton1Click:Connect(function()
            expanded = not expanded
            valLbl.Text = (selected and selected ~= "" and tostring(selected) or "Chưa chọn") .. (expanded and "  [^]" or "  [v]")
            rebuildOptions()
        end)

        rebuildOptions()

        return {
            SetValues = function(_, newVals)
                values = newVals or {}
                rebuildOptions()
            end,
            SetValue = function(_, v)
                selected = v
                valLbl.Text = (selected and selected ~= "" and tostring(selected) or "Chưa chọn") .. (expanded and "  [^]" or "  [v]")
                rebuildOptions()
            end
        }
    end

    function TabObj:AddButton(_, opts)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 0, 40)
        btn.BackgroundColor3 = Color3.fromRGB(50, 36, 57)
        btn.BorderSizePixel = 0
        ApplyFont(btn, Enum.FontWeight.Bold)
        btn.Text = opts.Title or "Button"
        btn.TextSize = 13
        btn.TextColor3 = Color3.fromRGB(248, 240, 248)
        btn.LayoutOrder = nextOrder()
        btn.ZIndex = 13
        btn.Parent = page
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

        local st = Instance.new("UIStroke", btn)
        st.Color = Color3.fromRGB(232, 120, 180)
        st.Thickness = 1
        st.Transparency = 0.45

        btn.MouseButton1Click:Connect(function()
            TweenService:Create(btn, TweenInfo.new(0.08), { BackgroundColor3 = Color3.fromRGB(224, 114, 174) }):Play()
            task.delay(0.14, function()
                if btn then TweenService:Create(btn, TweenInfo.new(0.15), { BackgroundColor3 = Color3.fromRGB(50, 36, 57) }):Play() end
            end)
            if opts.Callback then opts.Callback() end
        end)
        syncCanvas()
    end

    function TabObj:AddKeybind(_, opts)
        local curKey = tostring(opts.Default or "None")
        local listening = false

        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 42)
        card.BackgroundColor3 = Color3.fromRGB(38, 27, 43)
        card.BorderSizePixel = 0
        card.LayoutOrder = nextOrder()
        card.ZIndex = 13
        card.Parent = page
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)

        local st = Instance.new("UIStroke", card)
        st.Color = Color3.fromRGB(76, 54, 82)
        st.Thickness = 1

        local tLbl = Instance.new("TextLabel")
        tLbl.Size = UDim2.new(1, -115, 1, 0)
        tLbl.Position = UDim2.new(0, 12, 0, 0)
        tLbl.BackgroundTransparency = 1
        ApplyFont(tLbl, Enum.FontWeight.SemiBold)
        tLbl.Text = opts.Title or "Keybind"
        tLbl.TextSize = 13
        tLbl.TextColor3 = Color3.fromRGB(250, 238, 248)
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.ZIndex = 14
        tLbl.Parent = card

        local kBtn = Instance.new("TextButton")
        kBtn.Size = UDim2.new(0, 94, 0, 26)
        kBtn.Position = UDim2.new(1, -104, 0.5, -13)
        kBtn.BackgroundColor3 = Color3.fromRGB(56, 41, 63)
        kBtn.BorderSizePixel = 0
        ApplyFont(kBtn, Enum.FontWeight.Bold)
        kBtn.Text = curKey
        kBtn.TextSize = 12
        kBtn.TextColor3 = Color3.fromRGB(255, 138, 196)
        kBtn.ZIndex = 14
        kBtn.Parent = card
        Instance.new("UICorner", kBtn).CornerRadius = UDim.new(0, 7)

        kBtn.MouseButton1Click:Connect(function()
            listening = true
            kBtn.Text = "[ Nhấn phím ]"
            kBtn.TextColor3 = Color3.fromRGB(255, 200, 80)
        end)

        UserInputService.InputBegan:Connect(function(input)
            if listening and input.UserInputType == Enum.UserInputType.Keyboard then
                listening = false
                curKey = input.KeyCode.Name
                kBtn.Text = curKey
                kBtn.TextColor3 = Color3.fromRGB(255, 138, 196)
                if opts.ChangedCallback then opts.ChangedCallback(input.KeyCode) end
            end
        end)
        syncCanvas()
    end

    function TabObj:AddInput(_, opts)
        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 64)
        card.BackgroundColor3 = Color3.fromRGB(38, 27, 43)
        card.BorderSizePixel = 0
        card.LayoutOrder = nextOrder()
        card.ZIndex = 13
        card.Parent = page
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)

        local st = Instance.new("UIStroke", card)
        st.Color = Color3.fromRGB(76, 54, 82)
        st.Thickness = 1

        local tLbl = Instance.new("TextLabel")
        tLbl.Size = UDim2.new(1, -24, 0, 18)
        tLbl.Position = UDim2.new(0, 12, 0, 6)
        tLbl.BackgroundTransparency = 1
        ApplyFont(tLbl, Enum.FontWeight.SemiBold)
        tLbl.Text = opts.Title or "Input"
        tLbl.TextSize = 13
        tLbl.TextColor3 = Color3.fromRGB(250, 238, 248)
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.ZIndex = 14
        tLbl.Parent = card

        local box = Instance.new("TextBox")
        box.Size = UDim2.new(1, -24, 0, 28)
        box.Position = UDim2.new(0, 12, 0, 28)
        box.BackgroundColor3 = Color3.fromRGB(51, 37, 58)
        box.BorderSizePixel = 0
        ApplyFont(box, Enum.FontWeight.Medium)
        box.PlaceholderText = opts.Placeholder or ""
        box.PlaceholderColor3 = Color3.fromRGB(146, 120, 148)
        box.Text = tostring(opts.Default or "")
        box.TextSize = 12
        box.TextColor3 = Color3.fromRGB(252, 242, 250)
        box.TextXAlignment = Enum.TextXAlignment.Left
        box.ClearTextOnFocus = false
        box.ZIndex = 14
        box.Parent = card
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 7)

        local bPad = Instance.new("UIPadding", box)
        bPad.PaddingLeft = UDim.new(0, 8)
        bPad.PaddingRight = UDim.new(0, 8)

        box.FocusLost:Connect(function()
            if opts.Callback then opts.Callback(box.Text) end
        end)
        syncCanvas()
    end

    return TabObj
end

-- ============================================================
-- NekoHub · module: src/tabs/tabs.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- TẠO ĐẦY ĐỦ 5 TAB VÀ TOÀN BỘ CHỨC NĂNG
----------------------------------------------------------------
local Tabs = {
    Main     = CreateTab("Chiến đấu", "⚔"),
    Fling    = CreateTab("Tele Push", "🐾"),
    Player   = CreateTab("Nhân vật", "♥"),
    ESP      = CreateTab("Hiển thị", "◉"),
    Settings = CreateTab("Cài đặt", "⚙"),
}

-- 1. TAB CHIẾN ĐẤU
Tabs.Main:AddSection("TỰ ĐỘNG ĐÁNH")

Tabs.Main:AddToggle("AutoKillToggle", {
    Title = "Auto Kill (Tự săn mục tiêu)",
    Default = Config.AutoKill,
    Callback = function(Value)
        Config.AutoKill = Value
        if Value then
            currentAutoKillChar = getAutoKillTarget()
            if currentAutoKillChar then
                executeAttackUnder(currentAutoKillChar)
            elseif not Config.AllowLobbyTele then
                clickPlayButton()
            end
        else
            currentAutoKillChar = nil
        end
        SaveConfig()
    end
})

Tabs.Main:AddToggle("AutoAttackToggle", {
    Title = "Auto Attack (Tự đánh gần)",
    Default = Config.AutoAttack,
    Callback = function(Value)
        Config.AutoAttack = Value
        SaveConfig()
    end
})

Tabs.Main:AddDropdown("MethodAttackDropdown", {
    Title = "Vị trí áp sát",
    Values = { "Above", "Under", "Behind" },
    Default = Config.AttackPosition or "Under",
    Callback = function(Value)
        Config.AttackPosition = Value or "Under"
        SaveConfig()
    end
})

Tabs.Main:AddSlider("AttackDistanceSlider", {
    Title = "Khoảng cách áp sát",
    Default = Config.AttackDistance or 7,
    Min = 1,
    Max = 9,
    Rounding = 1,
    Callback = function(Value)
        Config.AttackDistance = Value
        SaveConfig()
    end
})

Tabs.Main:AddToggle("FastAttackToggle", {
    Title = "Fast Attack (Đánh nhanh)",
    Default = Config.FastAttack,
    Callback = function(Value)
        Config.FastAttack = Value
        SaveConfig()
    end
})

Tabs.Main:AddSection("NÚT HỖ TRỢ NHANH")

Tabs.Main:AddToggle("AimlockFloatToggle", {
    Title = "Hiện nút nổi Aimlock",
    Default = Config.AimlockFloatVisible,
    Callback = function(Value)
        Config.AimlockFloatVisible = Value
        if aimlockFloatBtn then aimlockFloatBtn.Visible = Value end
        SaveConfig()
    end
})

Tabs.Main:AddToggle("VoidTPFloatToggle", {
    Title = "Hiện nút nổi TP Void",
    Default = Config.VoidTPFloatVisible,
    Callback = function(Value)
        Config.VoidTPFloatVisible = Value
        if voidTPFloatBtn then voidTPFloatBtn.Visible = Value end
        SaveConfig()
    end
})

Tabs.Main:AddSection("KHÓA MỤC TIÊU ĐÁNH")

Tabs.Main:AddToggle("ClickKillPlayerToggle", {
    Title = "Chạm vào người chơi để hạ",
    Default = Config.ClickKillPlayer,
    Callback = function(Value)
        Config.ClickKillPlayer = Value
        if not Value then singleTargetChar = nil end
        SaveConfig()
    end
})

local targetDropdown = Tabs.Main:AddDropdown("TargetPlayerDropdown", {
    Title = "Chọn mục tiêu",
    Values = getPlayerNames(),
    Default = Config.TargetPlayer ~= "" and Config.TargetPlayer or nil,
    Callback = function(Value)
        Config.TargetPlayer = Value or ""
        SaveConfig()
    end
})

Tabs.Main:AddToggle("TargetKillToggle", {
    Title = "Tiêu diệt mục tiêu đã chọn",
    Default = Config.TargetKill,
    Callback = function(Value)
        Config.TargetKill = Value
        if Value and Config.TargetPlayer and Config.TargetPlayer ~= "" then
            local targetPlr = Players:FindFirstChild(Config.TargetPlayer)
            if targetPlr and targetPlr.Character then
                executeAttackUnder(targetPlr.Character)
            end
        end
        SaveConfig()
    end
})

-- 2. TAB TELE PUSH
Tabs.Fling:AddSection("TRẠNG THÁI HOẠT ĐỘNG")

local flingStatusCard = Tabs.Fling:AddStatusCard(
    "Trạng thái: Đang tắt",
    "Mục tiêu: Tự động gần nhất  |  Đã hất văng: 0 lần"
)

task.spawn(function()
    while HUB.running do
        task.wait(0.25)
        if flingStatusCard then
            pcall(function()
                local tName = AnonyTele.targetName()
                local tDisplay = (tName and tName ~= "") and tName or "Tự động gần nhất"
                flingStatusCard:SetTitle("Trạng thái: " .. tostring(TP.statusText))
                flingStatusCard:SetDesc("Mục tiêu: " .. tDisplay .. "  |  Đã hất văng: " .. tostring(TP.hits) .. " lần")
                flingStatusCard:SetActive(TP.enabled)
            end)
        end
    end
end)

Tabs.Fling:AddSection("ĐIỀU KHIỂN CHÍNH")

local flingToggle = Tabs.Fling:AddToggle("FlingEnabledToggle", {
    Title = "Bật Tele Push",
    Description = "Dịch chuyển bám dính & đẩy văng đối thủ",
    Default = Config.FlingEnabled,
    Callback = function(Value)
        if tpSyncing then return end
        Config.FlingEnabled = Value
        SaveConfig()
        if Value then
            if not TP.enabled then AnonyTele.start() end
        else
            if TP.enabled then AnonyTele.stop() end
        end
    end
})
AnonyTele.state.toggleObj = flingToggle

Tabs.Fling:AddToggle("AllowLobbyTeleToggle", {
    Title = "Cho phép Tele ở sảnh chờ (Mọi nơi)",
    Description = "Bật để tele & đẩy đối thủ ở bất kỳ đâu (cả sảnh lẫn sân)",
    Default = Config.AllowLobbyTele,
    Callback = function(Value)
        Config.AllowLobbyTele = Value
        SaveConfig()
        if Value then
            tpNotify("Đã BẬT Tele sảnh chờ — vẫn tự né cổng, không bị đẩy sang chế độ khác", 3)
        else
            tpScanPortals(true)
            tpNotify("Đã TẮT Tele sảnh chờ — Chỉ tele ngoài sân đấu", 3)
        end
    end
})

Tabs.Fling:AddToggle("FlingFloatToggle", {
    Title = "Hiện nút nổi Push trên màn hình",
    Default = Config.FlingFloatVisible,
    Callback = function(Value)
        Config.FlingFloatVisible = Value
        if flingFloatBtn then flingFloatBtn.Visible = Value end
        SaveConfig()
    end
})

local flingTargetDropdown = Tabs.Fling:AddDropdown("FlingTargetDropdown", {
    Title = "Chọn mục tiêu khóa",
    Values = getPlayerNames(),
    Default = (Config.FlingTarget ~= "" and Config.FlingTarget or nil),
    Callback = function(Value)
        Config.FlingTarget = Value or ""
        AnonyTele.state.targetName = Config.FlingTarget
        AnonyTele.state.targetUserId = nil
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Name == Config.FlingTarget then
                AnonyTele.state.targetUserId = p.UserId
            end
        end
        SaveConfig()
    end
})

Tabs.Fling:AddButton("FlingNearestBtn", {
    Title = "Khóa người chơi gần nhất",
    Callback = function()
        local picked = AnonyTele.pickNearest()
        if picked and flingTargetDropdown then
            flingTargetDropdown:SetValue(picked.Name)
        end
        SaveConfig()
    end
})

Tabs.Fling:AddButton("FlingClearBtn", {
    Title = "Bỏ khóa mục tiêu",
    Callback = function()
        AnonyTele.clear()
        if flingTargetDropdown then flingTargetDropdown:SetValue("") end
        SaveConfig()
    end
})

Tabs.Fling:AddSection("TÙY CHỈNH LỰC & CHẾ ĐỘ ĐẨY")

Tabs.Fling:AddSlider("FlingPowerSlider", {
    Title = "Lực xoay đẩy",
    Default = Config.FlingPower or 35000,
    Min = 5000,
    Max = 80000,
    Rounding = 0,
    Callback = function(Value)
        Config.FlingPower = Value
        AnonyTele.setPower(Value)
        SaveConfig()
    end
})

Tabs.Fling:AddDropdown("FlingMethodDropdown", {
    Title = "Chế độ đẩy",
    Values = { "Auto", "Spin", "Tele", "Tele+Quyền" },
    Default = Config.FlingMethod or "Auto",
    Callback = function(Value)
        Config.FlingMethod = Value or "Auto"
        AnonyTele.setMethod(Config.FlingMethod)
        SaveConfig()
    end
})

Tabs.Fling:AddToggle("FlingSpinToggle", {
    Title = "Xoay tròn tốc độ cao khi dính",
    Default = (Config.FlingSpin ~= false),
    Callback = function(Value)
        Config.FlingSpin = Value
        AnonyTele.setSpin(Value)
        SaveConfig()
    end
})

Tabs.Fling:AddToggle("FlingBlockPortalToggle", {
    Title = "Chặn chạm cổng khi tắt Tele sảnh",
    Default = (Config.FlingBlockPortal ~= false),
    Callback = function(Value)
        Config.FlingBlockPortal = Value
        AnonyTele.setBlockPortal(Value)
        SaveConfig()
    end
})

Tabs.Fling:AddSlider("FlingPortalRadiusSlider", {
    Title = "Bán kính né cổng (studs)",
    Default = Config.FlingPortalRadius or 26,
    Min = 10,
    Max = 50,
    Rounding = 0,
    Callback = function(Value)
        Config.FlingPortalRadius = Value
        AnonyTele.setPortalRadius(Value)
        SaveConfig()
    end
})

Tabs.Fling:AddSection("ẨN DANH & TÀNG HÌNH")

Tabs.Fling:AddToggle("AnonHideTagToggle", {
    Title = "Ẩn tên & thanh máu trên đầu",
    Default = (Config.NmHideTag ~= false),
    Callback = function(Value)
        Config.NmHideTag = Value
        AnonyAnon.setHideTag(Value)
        SaveConfig()
    end
})

Tabs.Fling:AddToggle("AnonInvisibleToggle", {
    Title = "Tàng hình nhân vật (vẫn va chạm đẩy)",
    Default = (Config.NmInvisible == true),
    Callback = function(Value)
        Config.NmInvisible = Value
        AnonyAnon.setInvisible(Value)
        SaveConfig()
    end
})

Tabs.Fling:AddToggle("AnonBehindToggle", {
    Title = "Bám từ phía sau lưng mục tiêu",
    Default = (Config.NmBehind ~= false),
    Callback = function(Value)
        Config.NmBehind = Value
        AnonyAnon.setBehind(Value)
        SaveConfig()
    end
})

Tabs.Fling:AddSlider("AnonRetreatSlider", {
    Title = "Rút ra xa sau mỗi phát (0 = tắt)",
    Default = Config.NmRetreat or 0,
    Min = 0,
    Max = 250,
    Rounding = 0,
    Callback = function(Value)
        Config.NmRetreat = Value
        AnonyAnon.setRetreat(Value)
        SaveConfig()
    end
})

Tabs.Fling:AddSlider("AnonCooldownSlider", {
    Title = "Thời gian nghỉ sau khi rút (giây)",
    Default = Config.NmCooldown or 0.8,
    Min = 0,
    Max = 3,
    Rounding = 1,
    Callback = function(Value)
        Config.NmCooldown = Value
        AnonyAnon.setCooldown(Value)
        SaveConfig()
    end
})

Tabs.Fling:AddButton("FlingOneShotBtn", {
    Title = "Đẩy thử 1 phát",
    Callback = function() AnonyTele.oneShot() end
})

Tabs.Fling:AddButton("FlingDiagBtn", {
    Title = "Quét & kiểm tra vùng cổng sảnh",
    Callback = function() AnonyTele.diagnose() end
})

-- 3. TAB NHÂN VẬT
Tabs.Player:AddSection("DI CHUYỂN")

Tabs.Player:AddToggle("DashNoCooldownToggle", {
    Title = "Lướt không hồi chiêu (Dash)",
    Default = Config.DashNoCooldown,
    Callback = function(Value)
        Config.DashNoCooldown = Value
        SaveConfig()
        if Value then
            if DashControllerMod then resetDashState(DashControllerMod) end
        else
            if restoreAllDash then
                restoreAllDash()
            elseif DashControllerMod then
                restoreDashState(DashControllerMod)
            end
        end
    end
})

Tabs.Player:AddToggle("WalkSpeedToggle", {
    Title = "Bật tăng tốc chạy",
    Default = Config.WalkSpeedEnabled,
    Callback = function(Value)
        Config.WalkSpeedEnabled = Value
        SaveConfig()
    end
})

Tabs.Player:AddSlider("WalkSpeedSlider", {
    Title = "Tốc độ chạy",
    Default = Config.WalkSpeed,
    Min = 16,
    Max = 300,
    Rounding = 0,
    Callback = function(Value)
        Config.WalkSpeed = Value
        SaveConfig()
    end
})

Tabs.Player:AddToggle("InfJumpToggle", {
    Title = "Nhảy vô hạn (Infinite Jump)",
    Default = Config.InfJump,
    Callback = function(Value)
        Config.InfJump = Value
        SaveConfig()
        if Value then
            syncMobileJumpButton()
        elseif touchJumpController then
            pcall(function() touchJumpController:UpdateEnabled() end)
        end
    end
})

Tabs.Player:AddSection("PHÒNG THỦ")

Tabs.Player:AddToggle("AntiRagdollToggle", {
    Title = "Chống ngã (Anti Ragdoll)",
    Default = Config.AntiRagdoll,
    Callback = function(Value)
        Config.AntiRagdoll = Value
        SaveConfig()
    end
})

Tabs.Player:AddToggle("AntiVoidToggle", {
    Title = "Chống rơi vực (Anti Void)",
    Default = Config.AntiVoid,
    Callback = function(Value)
        Config.AntiVoid = Value
        SaveConfig()
    end
})

-- 4. TAB HIỂN THỊ
Tabs.ESP:AddSection("ĐỊNH VỊ NGƯỜI CHƠI")

Tabs.ESP:AddToggle("ESPPlayersToggle", {
    Title = "Bật ESP & Khung viền người chơi",
    Default = Config.ESPEnabled,
    Callback = function(Value)
        Config.ESPEnabled = Value
        SaveConfig()
        if not Value then clearPlayerESP() end
    end
})

-- 5. TAB CÀI ĐẶT
Tabs.Settings:AddSection("PHÍM TẮT")

Tabs.Settings:AddKeybind("ToggleUIKeybind", {
    Title = "Phím ẩn/hiện Menu",
    Default = "LeftControl",
    ChangedCallback = function(NewKey)
        local keyCode = typeof(NewKey) == "EnumItem" and NewKey or Enum.KeyCode[tostring(NewKey)] or Enum.KeyCode.LeftControl
        minimizeKey = keyCode
    end
})

Tabs.Settings:AddKeybind("AimlockKeybind", {
    Title = "Phím Aimlock",
    Default = Config.AimlockKeybind or "T",
    ChangedCallback = function(NewKey)
        local keyCode = typeof(NewKey) == "EnumItem" and NewKey or Enum.KeyCode[tostring(NewKey):gsub("Enum%.KeyCode%.", "")]
        if keyCode then
            Config.AimlockKeybind = keyCode.Name
            SaveConfig()
        end
    end
})

Tabs.Settings:AddKeybind("VoidTPKeybind", {
    Title = "Phím Void TP",
    Default = Config.VoidTPKeybind or "G",
    ChangedCallback = function(NewKey)
        local keyCode = typeof(NewKey) == "EnumItem" and NewKey or Enum.KeyCode[tostring(NewKey):gsub("Enum%.KeyCode%.", "")]
        if keyCode then
            Config.VoidTPKeybind = keyCode.Name
            SaveConfig()
        end
    end
})

Tabs.Settings:AddKeybind("FlingKeybind", {
    Title = "Phím bật/tắt Tele Push",
    Default = Config.FlingKeybind or "F",
    ChangedCallback = function(NewKey)
        local keyCode = typeof(NewKey) == "EnumItem" and NewKey or Enum.KeyCode[tostring(NewKey):gsub("Enum%.KeyCode%.", "")]
        if keyCode then
            Config.FlingKeybind = keyCode.Name
            SaveConfig()
        end
    end
})

Tabs.Settings:AddToggle("DisableKeybindsToggle", {
    Title = "Khóa toàn bộ phím tắt",
    Default = Config.DisableKeybinds or false,
    Callback = function(Value)
        Config.DisableKeybinds = Value
        SaveConfig()
    end
})

Tabs.Settings:AddSection("GIAO DIỆN & LOGO")

Tabs.Settings:AddSlider("FloatSizeSlider", {
    Title = "Cỡ nút nổi (Push / Aim / Void)",
    Min = 30,
    Max = 90,
    Default = Config.FloatSize or 46,
    Rounding = 0,
    Callback = function(Value)
        Config.FloatSize = Value
        SaveConfig()
        for _, btn in ipairs({ aimlockFloatBtn, voidTPFloatBtn, flingFloatBtn }) do
            if btn then btn.Size = UDim2.new(0, Value, 0, Value) end
        end
    end
})

Tabs.Settings:AddInput("CustomLogoInput", {
    Title = "ID Ảnh Logo riêng (để trống = Logo Cyber mới)",
    Placeholder = "Nhập số ID ảnh Roblox...",
    Default = Config.CustomLogoId or "",
    Callback = function(val)
        Config.CustomLogoId = val
        ApplyCustomLogo(val)
        SaveConfig()
    end
})

Tabs.Settings:AddSection("DỌN DẸP")

Tabs.Settings:AddButton("CleanupBtn", {
    Title = "Dọn sạch & tắt hub",
    Description = "Trả CanCollide, xoá BodyVelocity, gỡ hook, ẩn ESP, đóng menu",
    Callback = function()
        if NekoCleanupFn then NekoCleanupFn() end
    end
})

Tabs.Settings:AddButton("CleanupMenuBtn", {
    Title = "Dọn sạch nhân vật",
    Description = "Trả CanCollide, xoá BodyVelocity, gỡ hook — giữ hub chạy",
    Callback = function()
        if NekoCleanupFn then NekoCleanupFn({ soft = true }) end
    end
})

-- ============================================================
-- NekoHub · module: src/core/bindings.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- CẬP NHẬT DANH SÁCH NGƯỜI CHƠI & PHÍM TẮT TOÀN CỤC
----------------------------------------------------------------
local function refreshAllPlayerDropdowns()
    local names = getPlayerNames()
    if targetDropdown then targetDropdown:SetValues(names) end
    if flingTargetDropdown then flingTargetDropdown:SetValues(names) end
end

Players.PlayerAdded:Connect(function()
    task.wait(1)
    refreshAllPlayerDropdowns()
end)

Players.PlayerRemoving:Connect(function()
    task.wait(1)
    refreshAllPlayerDropdowns()
end)

local function getAimlockKey()
    local k = Config.AimlockKeybind or "T"
    if typeof(k) == "EnumItem" then return k end
    local name = tostring(k):gsub("Enum%.KeyCode%.", "")
    return Enum.KeyCode[name] or Enum.KeyCode.T
end

local function getVoidTPKey()
    local k = Config.VoidTPKeybind or "G"
    if typeof(k) == "EnumItem" then return k end
    local name = tostring(k):gsub("Enum%.KeyCode%.", "")
    return Enum.KeyCode[name] or Enum.KeyCode.G
end

local lastVoidTPPress = 0
local lastAimlockPress = 0
UserInputService.InputBegan:Connect(function(input, processed)
    if UserInputService:GetFocusedTextBox() then return end
    if not processed and input.KeyCode == minimizeKey then
        toggleUI()
    end
    if Config.DisableKeybinds then return end
    if input.UserInputType == Enum.UserInputType.Keyboard then
        if input.KeyCode == getVoidTPKey() then
            local now = tick()
            if now - lastVoidTPPress >= 0.2 then
                lastVoidTPPress = now
                triggerVoidTP()
            end
        elseif input.KeyCode == getAimlockKey() then
            local now = tick()
            if now - lastAimlockPress >= 0.2 then
                lastAimlockPress = now
                toggleAimlock()
            end
        else
            local k = Config.FlingKeybind or "F"
            local keyName = (typeof(k) == "EnumItem") and k.Name or tostring(k):gsub("Enum%.KeyCode%.", "")
            if input.KeyCode == Enum.KeyCode[keyName] then
                AnonyTele.toggle()
            end
        end
    end
end)

Tabs.Main:Select()
SendToast("NEKO HUB 🐱", 3)

-- Tên gọi mới cho API toàn cục. Giữ tên cũ (AnonyTele/AnonyAnon) để script
-- hoặc phím tắt đang dùng không bị vỡ.
NekoTele = AnonyTele
NekoAnon = AnonyAnon

-- ============================================================
-- NekoHub · module: src/core/cleanup.lua
-- File này KHÔNG chạy độc lập: build.py nối các module theo thứ tự
-- trong build.py thành một chunk duy nhất (dist/NekoHub.lua).
-- ============================================================
----------------------------------------------------------------
-- DỌN DẸP & TẮT HUB
-- Kích hoạt bằng nút trong tab Cài đặt, bằng việc chạy lại script, hoặc
-- khi rời game. Mục tiêu: không để lại dấu vết trên nhân vật.
--   • CanCollide trả về giá trị ghi được lúc hub bắt đầu sửa
--   • WalkSpeed trả về giá trị gốc
--   • xoá mọi BodyVelocity/BodyAngularVelocity/BodyGyro do hub tạo
--   • gỡ hook đã gắn vào module của game
--   • ẩn ESP/chams, trả tag & tên hiển thị
--   • nhả CanTouch của cổng đã bị hub khoá
----------------------------------------------------------------
do
    local function nekoRestoreWalkSpeed()
        local char = LocalPlayer.Character
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum and HUB.baseWalkSpeed then
            pcall(function() hum.WalkSpeed = HUB.baseWalkSpeed end)
        end
        HUB.baseWalkSpeed = nil
    end

    -- Xoá mover còn sót trên nhân vật mình (kể cả mover gắn vào mục tiêu).
    local function nekoClearMovers()
        local char = LocalPlayer.Character
        if not char then return end
        local names = {
            [TP.bvTag] = true,
            [TP.bavTag] = true,
            [TP.bgTag] = true,
            [TP.bvTag .. "_T"] = true,
        }
        for _, d in ipairs(char:GetDescendants()) do
            if names[d.Name] then pcall(function() d:Destroy() end) end
        end
    end

    local function nekoCleanup(opts)
        opts = opts or {}
        if HUB.cleaned and not opts.force then return end
        if not opts.soft then
            HUB.cleaned = true
            HUB.running = false      -- mọi `while HUB.running do` tự dừng
        end

        -- Tắt cờ chức năng trước, để các vòng lặp đang chạy không bật lại.
        Config.AutoKill = false
        Config.AutoAttack = false
        Config.TargetKill = false
        Config.ESPEnabled = false
        Config.AimlockEnabled = false
        Config.InfJump = false
        Config.WalkSpeedEnabled = false

        pcall(function() AnonyTele.stop("dọn dẹp") end)
        pcall(function() nmTagRestore() end)
        pcall(function() nmBodyRestore() end)
        pcall(nekoRestoreWalkSpeed)
        pcall(nekoClearMovers)
        pcall(restoreColliders)
        pcall(clearPlayerESP)
        pcall(function() if tpRestorePortalTouch then tpRestorePortalTouch() end end)
        pcall(function() if restoreAllGameHooks then restoreAllGameHooks() end end)

        HUB.cleanedAt = os.clock()

        if opts.soft then
            -- Chỉ dọn nhân vật, giữ hub chạy: bật lại toggle là dùng tiếp.
            pcall(function() SendToast("NEKO HUB 🐱", "Đã dọn sạch nhân vật", 3) end)
        else
            pcall(function() if RootGui then RootGui:Destroy() end end)
        end
    end

    NekoCleanupFn = nekoCleanup

    -- Cho lần chạy lại script (head gọi hàm này trước khi khởi tạo bản mới)
    -- và cho người dùng gõ tay trong console.
    do
        local okGenv, genv = pcall(function() return getgenv() end)
        if okGenv and type(genv) == "table" then
            genv.NekoHubCleanup = nekoCleanup
        end
    end

    -- Rời game / bị kick: dọn trước khi client đóng.
    LocalPlayer.AncestryChanged:Connect(function(_, parent)
        if parent == nil then
            nekoCleanup({ force = true })
        end
    end)
end
