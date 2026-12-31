if game.GameId ~= 6739698191 then
    print("Not in Violence District")
    return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer
local WorldToScreen = WorldToScreen

local UI_TAB_NAME = "VD"

-- Clean up any previous instance of this script
if type(_G.MatchaVDUnload) == "function" then
    pcall(_G.MatchaVDUnload, "restarted")
end
if UI and UI.RemoveTab then
    pcall(UI.RemoveTab, "Violence District")
    pcall(UI.RemoveTab, UI_TAB_NAME)
end
if _G.MatchaUIWindows and _G.MatchaUIWindows["AndrisMatchaVD"] then
    pcall(function() _G.MatchaUIWindows["AndrisMatchaVD"]:destroy() end)
end
if _G.MatchaVDConnection then
    pcall(_G.MatchaVDConnection.Disconnect, _G.MatchaVDConnection)
    _G.MatchaVDConnection = nil
end
if _G.MatchaVDBlindRestore then
    pcall(_G.MatchaVDBlindRestore)
end
for _, object in _G.MatchaVDDrawings or {} do
    if type(object) == "table" then
        local raw = object.Square or object.Object
        if raw then pcall(raw.Remove, raw) end
    else
        pcall(object.Remove, object)
    end
end

-- State & settings
local generatorColor = Color3.fromRGB(157, 159, 255)
local palletColor = Color3.fromRGB(255, 140, 0)
local windowColor = Color3.fromRGB(204, 184, 184)
local completedColor = Color3.fromRGB(80, 220, 100)
local repairingColor = Color3.fromRGB(255, 220, 60)
local regressingColor = Color3.fromRGB(255, 60, 60)
local daggerColor = Color3.fromRGB(170, 120, 255)
local daggerEndColor = Color3.fromRGB(255, 80, 80)
local trapColor = Color3.fromRGB(255, 70, 70)
local zombieColor = Color3.fromRGB(120, 255, 120)
local giftColor = Color3.fromRGB(255, 211, 128)
local crosshairColor = Color3.fromRGB(255, 255, 255)

local textSize = 14
local textFont = Drawing.Fonts and (Drawing.Fonts.SystemBold or Drawing.Fonts.System)

local bGeneratorESP = false
local bPalletESP = false
local bWindowESP = false
local bAutoSkillCheck = false
local bDaggerTrajectory = false
local bVeilCrosshair = true
local bTrapESP = false
local bZombieESP = false
local bAutoCrouch = false
local bInfoHud = false
local bGenRepairEta = true
local bKickedColor = true
local bHighlightFill = true
local bHighlightOutline = true
local bGiftESP = false
local bGiftArrows = true
local bSkillRandomDelay = true
local bSkillFixedDelay = 0

local highlightDistance = 1000
local highlightDistanceSq = highlightDistance * highlightDistance
local fillOpacity = 0.35
local outlineThickness = 1.5

local vault = {Enabled = false, Distance = 0, Angle = 180, Speed = 0, Ready = false, Scanning = false}

-- The menu and the HUD should always describe the same state.
function vault.Status()
    if vault.Scanning then return "Scanning..." end
    if not vault.Ready then return "Not scanned" end
    return if vault.Enabled then "ON" else "OFF"
end

local runId = tick()
_G.MatchaVDRunId = runId
local allDrawings = {}
_G.MatchaVDDrawings = allDrawings
local connections = {}

local function Running()
    return _G.MatchaVDRunId == runId
end

local function Valid(pointer)
    return type(pointer) == "number" and pointer > 0x10000 and pointer < 0x7FFFFFFFFFFF
end

local function NextSlot(now, phase)
    return (math.floor((now - phase) * 2) + 1) * 0.5 + phase
end

-- Hoisted property readers (avoids per-frame closure allocations in pcall)
local function ReadJobId() return game.JobId end
local function ReadPartCFrame(part) return part.CFrame end
local function ReadPartPos(part) return part.Position end

-- Compact JSON encode/decode with HttpService fast-path
local function JsonDecode(str)
    if HttpService then
        local ok, res = pcall(HttpService.JSONDecode, HttpService, str)
        if ok then return res end
    end
    local pos = 1
    local function Skip() pos = string.match(str, "^%s*()", pos) end
    local ParseValue
    local escMap = {['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t"}
    local function ParseString()
        pos += 1
        local out = {}
        while pos <= #str do
            local ch = string.sub(str, pos, pos)
            if ch == '"' then pos += 1; return table.concat(out) end
            if ch == "\\" then
                pos += 1
                local esc = string.sub(str, pos, pos)
                out[#out + 1] = escMap[esc] or esc
                pos += 1
            else
                local nextPos = string.find(str, '["\\]', pos) or (#str + 1)
                out[#out + 1] = string.sub(str, pos, nextPos - 1)
                pos = nextPos
            end
        end
    end
    local function ParseArray()
        pos += 1; Skip()
        local arr = {}
        if string.sub(str, pos, pos) == "]" then pos += 1; return arr end
        while pos <= #str do
            arr[#arr + 1] = ParseValue(); Skip()
            local ch = string.sub(str, pos, pos)
            if ch == "," then pos += 1; Skip() elseif ch == "]" then pos += 1; return arr else return arr end
        end
        return arr
    end
    local function ParseObject()
        pos += 1; Skip()
        local obj = {}
        if string.sub(str, pos, pos) == "}" then pos += 1; return obj end
        while pos <= #str do
            if string.sub(str, pos, pos) ~= '"' then return obj end
            local k = ParseString(); Skip()
            if string.sub(str, pos, pos) ~= ":" then return obj end
            pos += 1; Skip()
            obj[k] = ParseValue(); Skip()
            local ch = string.sub(str, pos, pos)
            if ch == "," then pos += 1; Skip() elseif ch == "}" then pos += 1; return obj else return obj end
        end
        return obj
    end
    ParseValue = function()
        Skip()
        local ch = string.sub(str, pos, pos)
        if ch == '"' then return ParseString()
        elseif ch == "{" then return ParseObject()
        elseif ch == "[" then return ParseArray()
        elseif string.sub(str, pos, pos + 3) == "true" then pos += 4; return true
        elseif string.sub(str, pos, pos + 4) == "false" then pos += 5; return false
        elseif string.sub(str, pos, pos + 3) == "null" then pos += 4; return nil
        else
            local num = string.match(str, "^%-?%d+%.?%d*[eE]?[%+%-]?%d*", pos)
            if num and #num > 0 then pos += #num; return tonumber(num) end
        end
    end
    local ok, res = pcall(ParseValue)
    return if ok then res else nil
end

local encMap = {["\\"] = "\\\\", ['"'] = '\\"', ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t"}
local function JsonEncode(val)
    if HttpService then
        local ok, res = pcall(HttpService.JSONEncode, HttpService, val)
        if ok and type(res) == "string" then return res end
    end
    local t = type(val)
    if t == "nil" then return "null"
    elseif t == "boolean" then return val and "true" or "false"
    elseif t == "number" then return (val == val and val ~= math.huge and val ~= -math.huge) and tostring(val) or "0"
    elseif t == "string" then
        return '"' .. string.gsub(val, '[\\"\n\r\t]', encMap) .. '"'
    elseif t == "table" then
        local isArr, n = true, 0
        for k in pairs(val) do
            if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then isArr = false; break end
            if k > n then n = k end
        end
        if isArr then
            for i = 1, n do if val[i] == nil then isArr = false; break end end
        end
        local parts = {}
        if isArr then
            for i = 1, n do parts[i] = JsonEncode(val[i]) end
            return "[" .. table.concat(parts, ",") .. "]"
        else
            for k, v in pairs(val) do
                if type(k) == "string" then
                    parts[#parts + 1] = JsonEncode(k) .. ":" .. JsonEncode(v)
                end
            end
            return "{" .. table.concat(parts, ",") .. "}"
        end
    end
    return "null"
end

-- Offsets (only the offsets actually used at runtime)
local visibleOffset = 0x345
local activeAnimationsOffset = 2368
local trackAnimationOffset = 160
local animationIdOffset = 168
local animVerified = false
local VerifyAnimationOffset, ReadAnimationId, ClearAnimCache

do
    local okVersion, version = pcall(getrbxversion)
    version = tostring(okVersion and version or "?")
    local cacheName = "vd_offsets_auto.json"
    local cache
    local okRead, raw = pcall(readfile, cacheName)
    local decoded = okRead and type(raw) == "string" and JsonDecode(raw)
    if type(decoded) == "table" and decoded.Version == version then
        cache = decoded
        activeAnimationsOffset = tonumber(cache.ActiveAnimations) or activeAnimationsOffset
    end
    local function SaveOffset(key, value)
        cache = cache or {Version = version}
        cache[key] = value
        pcall(writefile, cacheName, JsonEncode(cache))
    end

    local function ReadStdString(address)
        local size = memory_read("uintptr_t", address + 0x10)
        local capacity = memory_read("uintptr_t", address + 0x18)
        if not size or not capacity or size <= 0 or size > 256 or capacity < size then return "" end
        local text = if capacity >= 16 then memory_read("uintptr_t", address) else address
        local raw = if Valid(text) then memory_read("string", text) else nil
        return if type(raw) == "string" then string.sub(raw, 1, size) else ""
    end

    local animIdCache = {}
    local nextVerifyScan = 0

    ClearAnimCache = function()
        table.clear(animIdCache)
    end

    local function ValidAnimationChain(animator, offset)
        local head = memory_read("uintptr_t", animator + offset)
        local count = memory_read("uintptr_t", animator + offset + 8)
        if not Valid(head) or type(count) ~= "number" or count < 1 or count > 64 then return false end
        local node = memory_read("uintptr_t", head)
        if not Valid(node) or node == head then return false end
        local track = memory_read("uintptr_t", node + 0x10)
        if not Valid(track) then return false end
        local animation = memory_read("uintptr_t", track + trackAnimationOffset)
        if not Valid(animation) then return false end
        return string.find(ReadStdString(animation + animationIdOffset), "rbxassetid", 1, true) ~= nil
    end

    VerifyAnimationOffset = function(animator)
        if animVerified or not Valid(animator) then return end
        if activeAnimationsOffset and ValidAnimationChain(animator, activeAnimationsOffset) then
            animVerified = true
            return
        end
        local now = tick()
        if now < nextVerifyScan then return end
        nextVerifyScan = now + 1.5
        for offset = 0, 0x1000, 8 do
            if ValidAnimationChain(animator, offset) then
                activeAnimationsOffset = offset
                animVerified = true
                SaveOffset("ActiveAnimations", offset)
                return
            end
        end
    end

    ReadAnimationId = function(animation)
        local id = animIdCache[animation]
        if id then return id end
        id = string.match(ReadStdString(animation + animationIdOffset), "%d+") or ""
        if id ~= "" then animIdCache[animation] = id end
        return id
    end
end

-- Server / teleport guard
local guard = {
    JobId = game.JobId,
    Addresses = {
        Workspace = workspace.Address,
        Players = Players.Address,
        RunService = RunService.Address,
        LocalPlayer = LocalPlayer and LocalPlayer.Address,
    },
}

function guard.SameServer()
    local ok, jobId = pcall(ReadJobId)
    return ok and jobId == guard.JobId
end

function guard.Problem()
    if game.JobId ~= guard.JobId then return "JobId changed" end
    local addrs = guard.Addresses
    local wsAddr = workspace and workspace.Address
    if not Valid(wsAddr) or wsAddr ~= addrs.Workspace then return "Workspace rebuilt" end
    local plAddr = Players and Players.Address
    if not Valid(plAddr) or plAddr ~= addrs.Players then return "Players rebuilt" end
    local rsAddr = RunService and RunService.Address
    if not Valid(rsAddr) or rsAddr ~= addrs.RunService then return "RunService rebuilt" end
    local lpAddr = LocalPlayer and LocalPlayer.Address
    if not Valid(lpAddr) or lpAddr ~= addrs.LocalPlayer then return "LocalPlayer rebuilt" end
    guard.CamTick = (guard.CamTick or 0) + 1
    if guard.CamTick % 4 == 0 and not workspace.CurrentCamera then return "CurrentCamera missing" end
    return nil
end

local ReleaseCrouch, SaveOnUnload
function guard.Unload(reason)
    if _G.MatchaVDRunId == runId then _G.MatchaVDRunId = nil end
    if _G.MatchaVDUnload == guard.Unload then _G.MatchaVDUnload = nil end
    if SaveOnUnload then pcall(SaveOnUnload) end
    for i = 1, #connections do
        pcall(connections[i].Disconnect, connections[i])
    end
    table.clear(connections)
    _G.MatchaVDConnection = nil
    for i = 1, #allDrawings do
        pcall(allDrawings[i].Remove, allDrawings[i])
    end
    table.clear(allDrawings)
    _G.MatchaVDDrawings = nil
    if ReleaseCrouch then pcall(ReleaseCrouch) end
    pcall(keyrelease, 0xA2)
    pcall(keyrelease, 0x20)
    if _G.MatchaVDBlindRestore then pcall(_G.MatchaVDBlindRestore) end
    if UI and UI.RemoveTab then pcall(UI.RemoveTab, UI_TAB_NAME) end
    print("[MatchaVD] unloaded: " .. tostring(reason))
end
_G.MatchaVDUnload = guard.Unload

local function SpawnLoop(name, fn)
    task.spawn(function()
        while Running() do
            local ok, err = pcall(fn)
            if not ok and Running() then
                print("[MatchaVD] " .. name .. " error: " .. tostring(err))
                task.wait(1)
            elseif ok then
                return
            end
        end
    end)
end

-- Guard watchdog (4 Hz)
task.spawn(function()
    local failures = 0
    while Running() do
        if not guard.SameServer() then
            guard.Unload("teleport detected")
            return
        end
        local ok, problem = pcall(guard.Problem)
        if not ok then problem = tostring(problem) end
        if problem then
            failures += 1
            if failures >= 2 then
                guard.Unload(problem)
                return
            end
        else
            failures = 0
        end
        task.wait(0.25)
    end
end)

-- Shared world & camera frame state
local frame = {Ready = false, Width = 0, Height = 0, HalfWidth = 0, HalfHeight = 0}
local world = {
    NextRefresh = 0,
    NextKillerType = 0,
    KillerType = "",
    KillerAddr = nil,
    GiftCount = 0,
    HasRisingGen = false,
    Camera = nil,
    NextCamera = 0,
    PlayerCache = {},
    PlayerList = {},
    Version = 0,
    VeilAim = {
        Enabled = false,
        Fov = 30,
        Speed = 1,
        XSize = 7,
        XColor = Color3.fromRGB(255, 60, 60),
    },
}

function world.GetCamera(now)
    local cam = world.Camera
    if not cam or now >= world.NextCamera then
        cam = workspace.CurrentCamera
        world.Camera = cam
        world.NextCamera = now + 0.5
    end
    return cam
end

local function TeamName(player)
    local team = player and player.Team
    return team and team.Name
end

local function ReadAttribute(instance, name)
    return instance and instance:GetAttribute(name)
end

-- Pose precomputation (all scalars + corner Vector3s cached to avoid per-frame allocations)
local function Finish(pose)
    local size = pose.Size
    local hx, hy, hz = size.X * 0.5, size.Y * 0.5, size.Z * 0.5
    local r, u, l = pose.Right, pose.Up, pose.Look
    local rx, ry, rz = r.X, r.Y, r.Z
    local ux, uy, uz = u.X, u.Y, u.Z
    local lx, ly, lz = l.X, l.Y, l.Z
    local cx, cy, cz = pose.Position.X, pose.Position.Y, pose.Position.Z
    local rhx, rhy, rhz = rx * hx, ry * hx, rz * hx
    local uhx, uhy, uhz = ux * hy, uy * hy, uz * hy
    local lhx, lhy, lhz = lx * hz, ly * hz, lz * hz
    local corners = table.create(24)
    local cornerVecs = table.create(8)
    for corner = 0, 7 do
        local sr = if corner % 2 == 0 then 1 else -1
        local su = if math.floor(corner * 0.5) % 2 == 0 then 1 else -1
        local sl = if corner >= 4 then 1 else -1
        local wx = cx + rhx * sr + uhx * su + lhx * sl
        local wy = cy + rhy * sr + uhy * su + lhy * sl
        local wz = cz + rhz * sr + uhz * su + lhz * sl
        local base = corner * 3
        corners[base + 1], corners[base + 2], corners[base + 3] = wx, wy, wz
        cornerVecs[corner + 1] = Vector3.new(wx, wy, wz)
    end
    pose.Corners = corners
    pose.CornerVecs = cornerVecs
    pose.CenterVec = pose.Position
    pose.CX, pose.CY, pose.CZ = cx, cy, cz
    pose.RX, pose.RY, pose.RZ = rx, ry, rz
    pose.UX, pose.UY, pose.UZ = ux, uy, uz
    pose.LX, pose.LY, pose.LZ = lx, ly, lz
    pose.HX, pose.HY, pose.HZ = hx, hy, hz
    pose.Radius = math.sqrt(hx * hx + hy * hy + hz * hz)
    return pose
end

local function PartPose(part, fixedSize)
    if not part then return nil end
    local cf = part.CFrame
    local size = fixedSize or part.Size
    if not cf or not size or size.X <= 0 or size.Y <= 0 or size.Z <= 0 then return nil end
    return Finish({Position = cf.Position, Size = size, Right = cf.RightVector, Up = cf.UpVector, Look = cf.LookVector})
end

-- Trackers: Generators, Pallets, Windows (scoped in do..end to save top-level registers)
local trackers, windowList, GeneratorColor, StepTrackersAndWindows, ResetAllMapTrackers
do
    local palletNearDistSq = 150 * 150
    local progressPollInterval = 0.75
    local progressStateTime = 1.5
    local palletSize = Vector3.new(6.0, 7.4, 1.3)
    local generatorSize = Vector3.new(8.19, 5.24, 5.10)
    local generatorFolders = {"Gens", "Generators", "newGenerators", "new Generators", "Generator"}
    local palletFolders = {"Pallets", "pallets"}
    local windowScanInterval = 2
    local windowStableScans = 1
    local minimumWindows = 3
    local palletPollInterval = 0.125

    local function ReadGenerator(generator)
    local pose = PartPose(generator:FindFirstChild("GeneratorBody"), generatorSize)
    return pose and {
        Pose = pose,
        Model = generator,
        Text = "",
        Pct = 0,
        NextPoll = tick() + math.random() * progressPollInterval,
        RisingUntil = 0,
        FallingUntil = 0,
    }
end

local function ReadPallet(pallet)
    local intact = pallet:FindFirstChild("Intact")
    local broken = pallet:FindFirstChild("Broken")
    local part = intact and intact:FindFirstChild("Pallet")
    local brokenPart = broken and broken:FindFirstChild("Pallet_Broken")
    local pose = part and brokenPart and PartPose(part, palletSize)
    if not pose then return nil end
    return {
        Part = part,
        BrokenPart = brokenPart,
        IntactPose = pose,
        Pose = pose,
        Dropped = false,
        Pending = 0,
        NextPoll = 0,
    }
end

    trackers = {
        Generators = {Names = generatorFolders, Child = "Generator", Read = ReadGenerator, Entries = {}, List = {}, Extra = "Tiles"},
        Pallets = {Names = palletFolders, Child = "Newpallet", Read = ReadPallet, Entries = {}, List = {}},
    }
    local windows = {}
    windowList = {}
    local windowPaths = {Parents = {}}
    local windowFolderAddr = nil

local function ResetTracker(tracker)
    tracker.Folder, tracker.Parent, tracker.Name, tracker.Address = nil, nil, nil, nil
    tracker.Entries, tracker.List, tracker.Complete, tracker.NextSearch = {}, {}, false, 0
end

local function FindFolder(map, tracker)
    local resources = map:FindFirstChild("resources")
    local parents = if resources then {map, resources} else {map}
    for p = 1, #parents do
        local parent = parents[p]
        for n = 1, #tracker.Names do
            if not Running() then return end
            local name = tracker.Names[n]
            local found = parent:FindFirstChild(name)
            if found and found:FindFirstChild(tracker.Child) then
                tracker.Folder, tracker.Parent, tracker.Name, tracker.Address, tracker.Map = found, parent, name, found.Address, map
                return
            end
        end
    end
end

local function ReadEntries(tracker)
    local complete = true
    local found, list = {}, {}
    local children = tracker.Folder:GetChildren()
    local tiles = tracker.Extra and tracker.Map and tracker.Map:FindFirstChild(tracker.Extra)
    if tiles then
        local tileKids = tiles:GetChildren()
        for t = 1, #tileKids do
            local sub = tileKids[t]:GetChildren()
            for s = 1, #sub do
                if sub[s].Name == tracker.Child then children[#children + 1] = sub[s] end
            end
        end
    end
    local main = tracker.Extra and tracker.Map and tracker.Map:FindFirstChild("main")
    if main and main.Address ~= tracker.Address then
        local sub = main:GetChildren()
        for s = 1, #sub do
            if sub[s].Name == tracker.Child then children[#children + 1] = sub[s] end
        end
    end
    for index = 1, #children do
        if index % 32 == 0 then task.wait() end
        local child = children[index]
        local address = child.Address
        local entry = tracker.Entries[address] or tracker.Read(child)
        if entry then
            found[address] = entry
            list[#list + 1] = entry
        else
            complete = false
        end
    end
    tracker.Entries, tracker.List, tracker.Complete = found, list, complete
end

local function UpdateTracker(tracker, map, now)
    if not tracker.Folder then
        if map and now >= tracker.NextSearch then
            FindFolder(map, tracker)
            if tracker.Folder then
                tracker.Entries, tracker.List = {}, {}
                ReadEntries(tracker)
                tracker.NextCheck = tick() + 1.5
            else
                tracker.NextSearch = tick() + 1.5
            end
        end
    elseif now >= tracker.NextCheck then
        tracker.NextCheck = now + 1.5
        local current = tracker.Parent and tracker.Parent:FindFirstChild(tracker.Name)
        if not current or current.Address ~= tracker.Address then
            ResetTracker(tracker)
        elseif not tracker.Complete then
            ReadEntries(tracker)
        end
    end
end

local survX, survY, survZ = {}, {}, {}
local function CollectSurvivors()
    local n = 0
    local list = world.PlayerList
    for i = 1, #list do
        local pEntry = list[i]
        if pEntry.Team == "Survivors" and pEntry.Root then
            local ok, p = pcall(ReadPartPos, pEntry.Root)
            if ok and p then
                n += 1
                survX[n], survY[n], survZ[n] = p.X, p.Y, p.Z
            end
        end
    end
    return n
end

local function UpdateGenerators(now)
    local survCount = nil
    local anyRising = false
    for _, entry in pairs(trackers.Generators.Entries) do
        if now >= entry.NextPoll then
            entry.NextPoll = now + (if entry.Completed then 2.5 else progressPollInterval)
            local progress = tonumber(ReadAttribute(entry.Model, "RepairProgress"))
            if progress then
                if entry.Completed and progress < 100 then
                    entry.Completed = false
                end
                if not entry.Completed then
                    local last = entry.Progress
                    local dt = entry.LastPollAt and (now - entry.LastPollAt) or 0
                    entry.LastPollAt = now
                    if progress > 0 and progress < 100 and (not last or progress <= last + 0.01) and now >= (entry.NextRegressCheck or 0) then
                        local regressing = ReadAttribute(entry.Model, "Regressing")
                        if regressing == nil then
                            entry.NextRegressCheck = now + 2.5
                        elseif regressing == true or regressing == "true" then
                            entry.FallingUntil = now + progressStateTime
                        end
                    end
                    if last and progress > last + 0.01 then
                        entry.RisingUntil = now + progressStateTime
                        local samples = entry.Samples or {}
                        local delta = progress - last
                        if dt > 0.1 and delta > 2.2 then
                            for i = 1, #samples do samples[i].Progress += delta end
                        end
                        samples[#samples + 1] = {Time = now, Progress = progress}
                        while #samples > 14 or (#samples > 2 and now - samples[1].Time > 7.5) do
                            table.remove(samples, 1)
                        end
                        entry.Samples = samples
                        if #samples >= 2 then
                            local span = samples[#samples].Time - samples[1].Time
                            local gained = samples[#samples].Progress - samples[1].Progress
                            if span >= 1 and gained > 0.2 then
                                entry.RepairRate = gained / span
                            end
                        end
                    elseif last and progress < last - 0.01 then
                        entry.FallingUntil = now + progressStateTime
                        entry.RepairRate, entry.EtaEnd, entry.Samples = nil, nil, nil
                    end
                    entry.Progress = progress
                    local pct = math.floor(progress)
                    if entry.Pct ~= pct or entry.Text == "" then
                        entry.Pct = pct
                        entry.Text = tostring(pct) .. "%"
                    end
                    if progress >= 100 then
                        entry.Completed, entry.Pct, entry.Text, entry.State, entry.Repairers, entry.Eta, entry.EtaEnd, entry.Samples = true, 100, "100%", "Done", 0, nil, nil, nil
                    elseif now < entry.FallingUntil then
                        entry.State = "Falling"
                        entry.Repairers, entry.Eta, entry.EtaEnd = 0, nil, nil
                    elseif now < entry.RisingUntil then
                        entry.State = "Rising"
                        if not survCount then survCount = CollectSurvivors() end
                        local c = 0
                        local px, py, pz = entry.Pose.CX, entry.Pose.CY, entry.Pose.CZ
                        for i = 1, survCount do
                            local dx, dy, dz = survX[i] - px, survY[i] - py, survZ[i] - pz
                            if dx * dx + dy * dy + dz * dz <= 81 then c += 1 end
                        end
                        entry.Repairers = math.clamp(c, 1, 3)
                        if entry.RepairRate and entry.RepairRate > 0.05 then
                            local targetEnd = now + (100 - progress) / entry.RepairRate
                            entry.EtaEnd = entry.EtaEnd and (entry.EtaEnd * 0.75 + targetEnd * 0.25) or targetEnd
                            entry.Eta = math.max(1, math.ceil(entry.EtaEnd - now))
                        else
                            entry.Eta, entry.EtaEnd = nil, nil
                        end
                    else
                        entry.State = nil
                        entry.Repairers, entry.RepairRate, entry.Eta, entry.EtaEnd, entry.Samples = 0, nil, nil, nil, nil
                    end
                end
            end
        end
        if not entry.Completed and entry.State == "Rising" then anyRising = true end
    end
    world.HasRisingGen = anyRising
end

    GeneratorColor = function(entry)
        local state = entry.State
        if state == "Done" then return completedColor end
        if state == "Falling" and bKickedColor then return regressingColor end
        if state == "Rising" then return repairingColor end
        return generatorColor
    end

local function UpdatePallets(now)
    if not frame.Ready then return end
    local fpx, fpy, fpz = frame.PX, frame.PY, frame.PZ
    for _, entry in pairs(trackers.Pallets.Entries) do
        if now >= entry.NextPoll then
            local ip = entry.IntactPose
            local dx, dy, dz = ip.CX - fpx, ip.CY - fpy, ip.CZ - fpz
            entry.NextPoll = now + (if entry.Hidden then 2.5 elseif dx * dx + dy * dy + dz * dz < palletNearDistSq then palletPollInterval else 1)
            local transparency = entry.Part.Transparency
            if transparency == nil or transparency > 0.99 then
                entry.Hidden = true
            else
                entry.Hidden = false
                local canCollide = entry.Part.CanCollide
                if canCollide ~= nil then
                    local dropped = not canCollide
                    if dropped == entry.Dropped then
                        entry.Pending = 0
                    else
                        entry.Pending += 1
                        if entry.Pending >= 2 then
                            entry.Dropped, entry.Pending = dropped, 0
                            if dropped then
                                entry.BrokenPose = entry.BrokenPose or PartPose(entry.BrokenPart, palletSize)
                                entry.Pose = entry.BrokenPose or entry.IntactPose
                            else
                                entry.Pose = entry.IntactPose
                            end
                        end
                    end
                end
            end
        end
    end
end

local function RebuildWindowList()
    local list = {}
    for _, pose in pairs(windows) do list[#list + 1] = pose end
    windowList = list
    return #list
end

local windowFolderNames = {"Vaults", "vaults", "Windows", "windows"}
local function ScanWindows(map)
    local found = table.clone(windows)
    local mapAddr = map.Address

    local function AddWindowObj(object)
        local address = object.Address
        local pose = found[address]
        if not pose then
            local bottom = object:FindFirstChild("Bottom")
            pose = bottom and PartPose(bottom)
            if pose then
                local names, node = {}, object.Parent
                while node and node.Address ~= mapAddr do
                    table.insert(names, 1, node.Name)
                    node = node.Parent
                end
                windowPaths.Parents[address] = if node then names else nil
                found[address] = pose
            end
        end
    end

    -- Fast-path: check known Vaults / Windows folders directly (< 0.5 ms, zero freeze)
    local fastHits = 0
    local resources = map:FindFirstChild("resources")
    local parents = if resources then {map, resources} else {map}
    for p = 1, #parents do
        local parent = parents[p]
        for n = 1, #windowFolderNames do
            local folder = parent:FindFirstChild(windowFolderNames[n])
            if folder then
                windowFolderAddr = folder.Address
                local kids = folder:GetChildren()
                for i = 1, #kids do
                    if kids[i].Name == "Window" then
                        AddWindowObj(kids[i])
                        fastHits += 1
                    end
                end
            end
        end
    end
    if fastHits >= minimumWindows then
        windows = found
        return RebuildWindowList()
    end

    -- Fallback: non-blocking container-only traversal (skips Part/MeshPart/Union leaves)
    local queue = {map}
    local qIdx, visited = 1, 0
    while qIdx <= #queue and qIdx <= 12000 do
        local node = queue[qIdx]
        qIdx += 1
        visited += 1
        if visited % 80 == 0 then
            task.wait()
            if not Running() then return 0 end
        end
        local kids = node:GetChildren()
        for i = 1, #kids do
            local child = kids[i]
            local cls = child.ClassName
            if cls == "Model" or cls == "Folder" then
                if child.Name == "Window" then
                    AddWindowObj(child)
                else
                    queue[#queue + 1] = child
                end
            end
        end
    end
    windows = found
    return RebuildWindowList()
end

local function SaveWindowPaths()
    local unique, paths = {}, {}
    local count = 0
    for address in pairs(windows) do
        count += 1
        local names = windowPaths.Parents[address]
        if not names then return end
        local key = table.concat(names, "/")
        if not unique[key] then
            unique[key] = true
            paths[#paths + 1] = names
        end
    end
    windowPaths.Saved = {Paths = paths, Count = count}
end

local function RestoreWindows(map)
    local saved = windowPaths.Saved
    if not saved then return false end
    local childrenCache = {}
    local function GetKids(node)
        local addr = node.Address
        local list = childrenCache[addr]
        if not list then
            list = node:GetChildren()
            childrenCache[addr] = list
        end
        return list
    end
    local found, parents = {}, {}
    for p = 1, #saved.Paths do
        local names = saved.Paths[p]
        local nodes = {map}
        for n = 1, #names do
            local name = names[n]
            local nextNodes = {}
            for i = 1, #nodes do
                local kids = GetKids(nodes[i])
                for k = 1, #kids do
                    if kids[k].Name == name then nextNodes[#nextNodes + 1] = kids[k] end
                end
            end
            nodes = nextNodes
        end
        for i = 1, #nodes do
            local kids = GetKids(nodes[i])
            for k = 1, #kids do
                local child = kids[k]
                if child.Name == "Window" then
                    local address = child.Address
                    if not found[address] then
                        local bottom = child:FindFirstChild("Bottom")
                        local pose = bottom and PartPose(bottom)
                        if pose then
                            found[address] = pose
                            parents[address] = names
                        end
                    end
                end
            end
        end
        task.wait()
        if not Running() then return false end
    end
    local count = 0
    for _ in pairs(found) do count += 1 end
    if count ~= saved.Count then return false end
    windows = found
    windowPaths.Parents = parents
    RebuildWindowList()
    return true
end

    local nextWindowScan, nextVaultCheck = 0, 0
    local windowCount, stableScans = -1, 0
    local restorePending = false
    local generatorFolder = nil

    local function RestartWindows(now)
        windows, windowList, windowFolderAddr = {}, {}, nil
        nextWindowScan, windowCount, stableScans = now + 0.5, -1, 0
        windowPaths.Parents = {}
        restorePending = windowPaths.Saved ~= nil
    end

    ResetAllMapTrackers = function(now, resetGensAndPallets)
        RestartWindows(now)
        if resetGensAndPallets then
            for _, tracker in pairs(trackers) do ResetTracker(tracker) end
        end
    end

    StepTrackersAndWindows = function(map, now)
        if bGeneratorESP or bInfoHud or bGenRepairEta then
            UpdateTracker(trackers.Generators, map, now)
            UpdateGenerators(tick())
            if trackers.Generators.Address ~= generatorFolder then
                generatorFolder = trackers.Generators.Address
                RestartWindows(tick())
            end
        end
        if bPalletESP then
            UpdateTracker(trackers.Pallets, map, now)
            UpdatePallets(tick())
        end
        if bWindowESP then
            if windowFolderAddr and tick() >= nextVaultCheck then
                nextVaultCheck = tick() + 1.5
                local vf = map:FindFirstChild("Vaults") or (map:FindFirstChild("resources") and map.resources:FindFirstChild("Vaults"))
                if not vf or vf.Address ~= windowFolderAddr then
                    RestartWindows(tick())
                end
            end
            if restorePending then
                restorePending = false
                if RestoreWindows(map) then
                    stableScans = windowStableScans
                else
                    windows, windowList, windowPaths.Parents = {}, {}, {}
                end
            end
            if stableScans < windowStableScans and tick() >= nextWindowScan then
                local count = ScanWindows(map)
                if count and count >= minimumWindows and (windowFolderAddr ~= nil or count == windowCount) then
                    stableScans = windowStableScans
                    if not windowFolderAddr then SaveWindowPaths() end
                else
                    stableScans = 0
                end
                windowCount = count or windowCount
                nextWindowScan = tick() + windowScanInterval
            end
        end
    end
end

-- Camera projection cache (cached camera pointer, throttled FOV/Viewport, VisualEngine WorldToScreen fast-path)
local function UpdateCamera(now)
    local camera = world.GetCamera(now)
    if not camera then
        frame.Ready, frame.Camera, frame.CF = false, nil, nil
        return
    end
    local cf = camera.CFrame
    if not cf then
        frame.Ready, frame.CF = false, nil
        return
    end
    local pos, look, right, up = cf.Position, cf.LookVector, cf.RightVector, cf.UpVector
    local px, py, pz = pos.X, pos.Y, pos.Z
    if px ~= px or py ~= py or pz ~= pz or math.abs(px) > 1e6 or math.abs(py) > 1e6 or math.abs(pz) > 1e6 or math.abs(look.Magnitude - 1) > 0.01 then
        frame.Ready = false
        return
    end
    frame.Camera, frame.CF, frame.Pos, frame.Look = camera, cf, pos, look
    frame.PX, frame.PY, frame.PZ = px, py, pz
    frame.LX, frame.LY, frame.LZ = look.X, look.Y, look.Z
    frame.RX, frame.RY, frame.RZ = right.X, right.Y, right.Z
    frame.UX, frame.UY, frame.UZ = up.X, up.Y, up.Z
    if not frame.NextLens or now >= frame.NextLens then
        frame.NextLens = now + 0.25
        local viewport = camera.ViewportSize
        frame.Width, frame.Height = viewport.X, viewport.Y
        frame.HalfWidth, frame.HalfHeight = viewport.X * 0.5, viewport.Y * 0.5
    end
    local fov = frame.LastFov
    if not fov or not frame.NextFov or now >= frame.NextFov then
        frame.NextFov = now + 0.1
        fov = camera.FieldOfView
    end
    if fov ~= frame.LastFov or frame.HalfHeight ~= frame.LastHalfH or frame.HalfWidth ~= frame.LastHalfW then
        frame.LastHalfW = frame.HalfWidth
        frame.LastFov, frame.LastHalfH = fov, frame.HalfHeight
        frame.Focal = if fov and fov > 1 and fov < 179 then frame.HalfHeight / math.tan(math.rad(fov) * 0.5) else nil
        -- Sphere vs. padded frustum planes. Recompute only when the lens or viewport changes.
        local f = frame.Focal
        if f and f > 0 then
            local sx, sy = (frame.HalfWidth + 8) / f, (frame.HalfHeight + 8) / f
            frame.SlopeX, frame.SlopeY = sx, sy
            frame.PlaneX, frame.PlaneY = math.sqrt(1 + sx * sx), math.sqrt(1 + sy * sy)
        end
    end
    local focal = frame.Focal
    frame.Ready = focal ~= nil and focal == focal and focal > 0 and focal < 1e5 and frame.HalfWidth >= 1 and frame.HalfHeight >= 1
end

local function ProjectFast(wx, wy, wz, minDepth)
    local x, y, z = wx - frame.PX, wy - frame.PY, wz - frame.PZ
    local depth = x * frame.LX + y * frame.LY + z * frame.LZ
    if depth < (minDepth or 0.1) then return nil end
    local scale = frame.Focal / depth
    return frame.HalfWidth + (x * frame.RX + y * frame.RY + z * frame.RZ) * scale,
           frame.HalfHeight - (x * frame.UX + y * frame.UY + z * frame.UZ) * scale
end

local function ProjectVec(vec, wx, wy, wz)
    local sp, vis = WorldToScreen(vec)
    if vis then return sp.X, sp.Y end
    return ProjectFast(wx, wy, wz)
end

local ProjectSmooth = ProjectFast

-- Lazy-growing Drawing pools with sub-pixel float precision & O(delta) hiding
local MAX_LINES = 600
local MAX_TRIANGLES = 250
local MAX_TEXTS = 64

local lines, texts, triangles = {}, {}, {}
local usedLines, usedTexts, usedTriangles = 0, 0, 0
local prevUsedLines, prevUsedTexts, prevUsedTriangles = 0, 0, 0

local function DrawLine(x1, y1, x2, y2, color)
    usedLines += 1
    local entry = lines[usedLines]
    if not entry then
        if usedLines > MAX_LINES then usedLines = MAX_LINES; return end
        local object = Drawing.new("Line")
        object.Thickness = outlineThickness
        object.Transparency = 1
        object.Visible = false
        allDrawings[#allDrawings + 1] = object
        entry = {Object = object, Visible = false}
        lines[usedLines] = entry
    end
    if not entry.X1 or math.abs(entry.X1 - x1) > 0.005 or math.abs(entry.Y1 - y1) > 0.005 then
        entry.X1, entry.Y1 = x1, y1
        entry.Object.From = Vector2.new(x1, y1)
    end
    if not entry.X2 or math.abs(entry.X2 - x2) > 0.005 or math.abs(entry.Y2 - y2) > 0.005 then
        entry.X2, entry.Y2 = x2, y2
        entry.Object.To = Vector2.new(x2, y2)
    end
    if entry.Color ~= color then
        entry.Color = color
        entry.Object.Color = color
    end
    if not entry.Visible then
        entry.Visible = true
        entry.Object.Visible = true
    end
end

local function DrawText(x, y, text, color)
    usedTexts += 1
    local entry = texts[usedTexts]
    if not entry then
        if usedTexts > MAX_TEXTS then usedTexts = MAX_TEXTS; return end
        local object = Drawing.new("Text")
        if textFont then object.Font = textFont end
        object.Size = textSize
        object.Center = true
        object.Outline = true
        object.Visible = false
        allDrawings[#allDrawings + 1] = object
        entry = {Object = object, Visible = false}
        texts[usedTexts] = entry
    end
    if not entry.X or math.abs(entry.X - x) > 0.01 or math.abs(entry.Y - y) > 0.01 then
        entry.X, entry.Y = x, y
        entry.Object.Position = Vector2.new(x, y)
    end
    if entry.Text ~= text then
        entry.Text = text
        entry.Object.Text = text
    end
    if entry.Color ~= color then
        entry.Color = color
        entry.Object.Color = color
    end
    if not entry.Visible then
        entry.Visible = true
        entry.Object.Visible = true
    end
end

local function DrawTriangle(x1, y1, x2, y2, x3, y3, color)
    usedTriangles += 1
    local entry = triangles[usedTriangles]
    if not entry then
        if usedTriangles > MAX_TRIANGLES then usedTriangles = MAX_TRIANGLES; return end
        local object = Drawing.new("Triangle")
        object.Filled = true
        object.Transparency = fillOpacity
        object.Visible = false
        allDrawings[#allDrawings + 1] = object
        entry = {Object = object, Visible = false}
        triangles[usedTriangles] = entry
    end
    if not entry.X1 or math.abs(entry.X1 - x1) > 0.005 or math.abs(entry.Y1 - y1) > 0.005 then
        entry.X1, entry.Y1 = x1, y1
        entry.Object.PointA = Vector2.new(x1, y1)
    end
    if not entry.X2 or math.abs(entry.X2 - x2) > 0.005 or math.abs(entry.Y2 - y2) > 0.005 then
        entry.X2, entry.Y2 = x2, y2
        entry.Object.PointB = Vector2.new(x2, y2)
    end
    if not entry.X3 or math.abs(entry.X3 - x3) > 0.005 or math.abs(entry.Y3 - y3) > 0.005 then
        entry.X3, entry.Y3 = x3, y3
        entry.Object.PointC = Vector2.new(x3, y3)
    end
    if entry.Color ~= color then
        entry.Color = color
        entry.Object.Color = color
    end
    if not entry.Visible then
        entry.Visible = true
        entry.Object.Visible = true
    end
end

-- Convex-hull 3D OBB Highlight (VisualEngine WorldToScreen fast-path + 3D near-plane edge fallback)
local Highlight
do
    local screenX, screenY = table.create(16), table.create(16)
    local order, hull = table.create(16), table.create(32)
    local cSides, cRises, cDepths = table.create(8), table.create(8), table.create(8)
    local cEdges = {1, 2, 3, 4, 5, 6, 7, 8, 1, 3, 2, 4, 5, 7, 6, 8, 1, 5, 2, 6, 3, 7, 4, 8}
    local NEAR_PLANE = 0.2

    Highlight = function(pose, color, anyDistance)
    if (not bHighlightFill or usedTriangles >= MAX_TRIANGLES) and (not bHighlightOutline or usedLines >= MAX_LINES) then return end
    local px, py, pz = frame.PX, frame.PY, frame.PZ
    local lx, ly, lz = frame.LX, frame.LY, frame.LZ
    local ox, oy, oz = pose.CX - px, pose.CY - py, pose.CZ - pz
    if not anyDistance and ox * ox + oy * oy + oz * oz > highlightDistanceSq then return end
    local depthCenter, radius = ox * lx + oy * ly + oz * lz, pose.Radius
    if depthCenter < -radius then return end
    -- Keep intersecting boxes for the original near-plane clipping and hull pass.
    local sideCenter = ox * frame.RX + oy * frame.RY + oz * frame.RZ
    if math.abs(sideCenter) > depthCenter * frame.SlopeX + radius * frame.PlaneX then return end
    local riseCenter = ox * frame.UX + oy * frame.UY + oz * frame.UZ
    if math.abs(riseCenter) > depthCenter * frame.SlopeY + radius * frame.PlaneY then return end

    local points = 0
    local allOnScreen = true
    local cornerVecs = pose.CornerVecs
    for i = 1, 8 do
        local sp, vis = WorldToScreen(cornerVecs[i])
        if vis then
            screenX[i], screenY[i] = sp.X, sp.Y
        else
            allOnScreen = false
            break
        end
    end

    if allOnScreen then
        points = 8
        for i = 1, 8 do order[i] = i end
    else
        local rx, ry, rz = frame.RX, frame.RY, frame.RZ
        local ux, uy, uz = frame.UX, frame.UY, frame.UZ
        local corners = pose.Corners
        local halfWidth, halfHeight, focal = frame.HalfWidth, frame.HalfHeight, frame.Focal
        local behind = false
        for i = 1, 8 do
            local base = i * 3 - 2
            local x, y, z = corners[base] - px, corners[base + 1] - py, corners[base + 2] - pz
            local depth = x * lx + y * ly + z * lz
            local side = x * rx + y * ry + z * rz
            local rise = x * ux + y * uy + z * uz
            cSides[i], cRises[i], cDepths[i] = side, rise, depth
            if depth >= NEAR_PLANE then
                points += 1
                local scale = focal / depth
                screenX[points] = halfWidth + side * scale
                screenY[points] = halfHeight - rise * scale
            else
                behind = true
            end
        end
        if points == 0 then return end
        if behind then
            if math.abs(ox * pose.RX + oy * pose.RY + oz * pose.RZ) < pose.HX
                and math.abs(ox * pose.UX + oy * pose.UY + oz * pose.UZ) < pose.HY
                and math.abs(ox * pose.LX + oy * pose.LY + oz * pose.LZ) < pose.HZ then
                return
            end
            local scale = focal / NEAR_PLANE
            for edge = 1, 24, 2 do
                local a, b = cEdges[edge], cEdges[edge + 1]
                local depthA, depthB = cDepths[a], cDepths[b]
                if (depthA >= NEAR_PLANE) ~= (depthB >= NEAR_PLANE) then
                    local t = (NEAR_PLANE - depthA) / (depthB - depthA)
                    points += 1
                    screenX[points] = halfWidth + (cSides[a] + (cSides[b] - cSides[a]) * t) * scale
                    screenY[points] = halfHeight - (cRises[a] + (cRises[b] - cRises[a]) * t) * scale
                end
            end
        end
        if points < 3 then return end

        local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
        for i = 1, points do
            local sx, sy = screenX[i], screenY[i]
            if sx < minX then minX = sx end
            if sx > maxX then maxX = sx end
            if sy < minY then minY = sy end
            if sy > maxY then maxY = sy end
            order[i] = i
        end
        if maxX < 0 or maxY < 0 or minX > frame.Width or minY > frame.Height then return end
    end

    -- Insertion sort by (X, Y)
    for i = 2, points do
        local value = order[i]
        local vx, vy = screenX[value], screenY[value]
        local j = i - 1
        while j >= 1 do
            local oj = order[j]
            local oxj = screenX[oj]
            if vx < oxj or (vx == oxj and vy < screenY[oj]) then
                order[j + 1] = oj
                j -= 1
            else
                break
            end
        end
        order[j + 1] = value
    end

    -- Monotone chain convex hull
    local count = 0
    for i = 1, points do
        local pt = order[i]
        local ptx, pty = screenX[pt], screenY[pt]
        while count >= 2 do
            local o, a = hull[count - 1], hull[count]
            local ox1, oy1 = screenX[o], screenY[o]
            if (screenX[a] - ox1) * (pty - oy1) - (screenY[a] - oy1) * (ptx - ox1) <= 0 then
                count -= 1
            else
                break
            end
        end
        count += 1
        hull[count] = pt
    end
    local lower = count + 1
    for i = points - 1, 1, -1 do
        local pt = order[i]
        local ptx, pty = screenX[pt], screenY[pt]
        while count >= lower do
            local o, a = hull[count - 1], hull[count]
            local ox1, oy1 = screenX[o], screenY[o]
            if (screenX[a] - ox1) * (pty - oy1) - (screenY[a] - oy1) * (ptx - ox1) <= 0 then
                count -= 1
            else
                break
            end
        end
        count += 1
        hull[count] = pt
    end
    count -= 1
    if count < 3 then return end

    if bHighlightFill and usedTriangles < MAX_TRIANGLES then
        local first = hull[1]
        local fx, fy = screenX[first], screenY[first]
        for i = 2, count - 1 do
            local b, c = hull[i], hull[i + 1]
            DrawTriangle(fx, fy, screenX[b], screenY[b], screenX[c], screenY[c], color)
        end
    end
    if bHighlightOutline and usedLines < MAX_LINES then
        for i = 1, count do
            local a, b = hull[i], hull[i % count + 1]
            DrawLine(screenX[a], screenY[a], screenX[b], screenY[b], color)
        end
    end
    end
end

-- Auto Crouch (Abysswalker lunge detection)
do
    local CROUCH_ANIM_ID = "100014992013740"
    local CROUCH_DURATION = 1.1
    local CROUCH_RANGE_SQ = 30 * 30

    local crouching = false
    local heldKey = nil
    local cachedKey, cachedToggle, nextKeyRead = 0xA2, false, 0
    local hasRetro, nextRetroRead = false, 0
    local killerAnimator, killerTracks, crouchEnds = nil, nil, 0

    local keyNames = {
        LeftControl = 0xA2, RightControl = 0xA3, LeftShift = 0xA0, RightShift = 0xA1,
        LeftAlt = 0xA4, RightAlt = 0xA5, Space = 0x20, Tab = 0x09, CapsLock = 0x14,
    }
    for c = 0x41, 0x5A do keyNames[string.char(c)] = c end
    for c = 0, 9 do keyNames[tostring(c)] = 0x30 + c end

    local function CrouchSettings(now)
        if now >= nextKeyRead then
            nextKeyRead = now + 5.0
            local name = LocalPlayer and LocalPlayer:GetAttribute("kb_crouch")
            if type(name) ~= "string" or name == "" then name = "LeftControl" end
            if name == "LeftControl" then
                if now >= nextRetroRead then
                    nextRetroRead = now + 15.0
                    hasRetro = (LocalPlayer and LocalPlayer:GetAttribute("RetroShoulder") ~= nil) or false
                end
                if hasRetro then name = "C" end
            end
            cachedKey = keyNames[name] or 0xA2
            cachedToggle = LocalPlayer and LocalPlayer:GetAttribute("crouchtoggle") == true or false
        end
        return cachedKey, cachedToggle
    end

    local function Tap(key)
        keypress(key)
        task.spawn(function()
            task.wait(0.05)
            keyrelease(key)
        end)
    end

    ReleaseCrouch = function()
        if crouching then
            local key = heldKey or 0xA2
            if cachedToggle then Tap(key) else keyrelease(key) end
        end
        crouching, heldKey = false, nil
    end

    local lastCrouchTick = 0
    local wasEnabled = false
    connections[#connections + 1] = RunService.Heartbeat:Connect(function()
        if not bAutoCrouch then
            if wasEnabled then
                wasEnabled = false
                ReleaseCrouch()
                killerAnimator, killerTracks, crouchEnds = nil, nil, 0
            end
            return
        end
        wasEnabled = true
        if not Running() then return end
        if not isrbxactive() then
            if crouching then ReleaseCrouch() end
            return
        end
        local now = tick()
        if now - lastCrouchTick < 1 / 30 then return end
        lastCrouchTick = now

        if world.LocalTeam ~= "Survivors" then
            if crouching then ReleaseCrouch() end
            crouchEnds = 0
            return
        end
        local animAddr = world.KillerAnimator
        if animAddr ~= killerAnimator then
            killerAnimator, killerTracks = animAddr, nil
        end
        if killerAnimator and not animVerified then
            VerifyAnimationOffset(killerAnimator)
        end
        if killerAnimator and activeAnimationsOffset then
            local head = memory_read("uintptr_t", killerAnimator + activeAnimationsOffset)
            local count = memory_read("uintptr_t", killerAnimator + activeAnimationsOffset + 8)
            if Valid(head) and count and count <= 256 then
                local previous, current = killerTracks, {}
                local node = memory_read("uintptr_t", head)
                for _ = 1, count do
                    if not Valid(node) or node == head then break end
                    local track = memory_read("uintptr_t", node + 0x10)
                    if Valid(track) then
                        current[track] = true
                        if not previous or not previous[track] then
                            local animation = memory_read("uintptr_t", track + trackAnimationOffset)
                            if Valid(animation) and ReadAnimationId(animation) == CROUCH_ANIM_ID then
                                crouchEnds = now + CROUCH_DURATION
                            end
                        end
                    end
                    node = memory_read("uintptr_t", node)
                end
                killerTracks = current
            end
        end

        local shouldCrouch = false
        local killerRoot = world.KillerRoot
        if now < crouchEnds and killerRoot and world.LocalRoot then
            local kp, lp = killerRoot.Position, world.LocalRoot.Position
            if kp and lp then
                local dx, dy, dz = lp.X - kp.X, lp.Y - kp.Y, lp.Z - kp.Z
                shouldCrouch = (dx * dx + dy * dy + dz * dz) <= CROUCH_RANGE_SQ
            end
        end
        if shouldCrouch and not crouching then
            local key, toggle = CrouchSettings(now)
            heldKey = key
            if toggle then Tap(key) else keypress(key) end
            crouching = true
        elseif not shouldCrouch and crouching then
            ReleaseCrouch()
        end
    end)
end

-- Veil Dagger Trajectory & Aimbot
local UpdateDaggerAim, RenderDaggerTrajectory, RebuildDaggerGradient, WantDaggerWork
do
    local aimAnimations = {
        ["77303734522729"] = "Hold",
        ["87436543050891"] = "Hold",
        ["79809716042968"] = "Hold",
        ["122765810542358"] = "Hold",
        ["101443662521580"] = "Throw",
        ["127622545856523"] = "Throw",
    }
    local charge = {Max = 163.5, Min = 68, PerSecond = 156, Offset = 6.3, LastSpeed = 68, ReleaseUntil = 0}
    local function UpdateCharge(now, leftHeld)
        if leftHeld then
            charge.HeldSince = charge.HeldSince or now
            local spd = math.clamp((now - charge.HeldSince) * charge.PerSecond + charge.Offset, charge.Min, charge.Max)
            charge.LastSpeed = spd
            charge.ReleaseUntil = now + 0.25
        else
            charge.HeldSince = nil
            if now > charge.ReleaseUntil then
                charge.LastSpeed = charge.Min
            end
        end
    end
    local function ChargeAt(now)
        if charge.HeldSince then
            return math.clamp((now - charge.HeldSince) * charge.PerSecond + charge.Offset, charge.Min, charge.Max)
        end
        if now <= charge.ReleaseUntil then
            return charge.LastSpeed
        end
        return charge.Min
    end
    local daggerGravity = 96.5
    local daggerLag = 0.0375
    local aimTimeout = 1
    local daggerHeight = 1.6
    local daggerStep = 0.06
    local daggerMaxTime = 6
    local daggerMaxDrop = 80
    local groundOffset = 3
    local localRightOffset = 1.5
    local localForwardOffset = 0.1
    local gradientSteps = 32
    local hitRadiusSq = 1.8 * 1.8
    local legHalfHeight = 1
    local headTop = 1
    local hitSamples = 3

    local throwers, targets, motions = {}, {}, {}
    local ownRoot, ownIsSurvivor
    local lastWorldVersion = -1
    local nextTargetPosAt = 0
    local nextArcHitAt = 0
    local cachedSpearMode, cachedSpearEquipped = false, false
    local nextSpearModeAt, nextSpearEquipAt = 0, 0
    local spearEquipMissing = false
    local lastKillerAddr = nil
    local arcX, arcY, arcZ = table.create(120), table.create(120), table.create(120)

    WantDaggerWork = function()
        local kType = world.KillerType
        local maybeVeil = kType == "Veil" or (kType == "" and world.KillerCharacter ~= nil)
        if not maybeVeil then return false end
        if world.LocalTeam == "Killer" then
            return bDaggerTrajectory or world.VeilAim.Enabled or (bVeilCrosshair and kType == "Veil")
        end
        return bDaggerTrajectory
    end

    local function LerpColor(a, b, t)
        return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
    end

    local gradient, hitGradient, missGradient = {}, {}, {}
    RebuildDaggerGradient = function()
        local hA, hB = Color3.fromRGB(255, 120, 50), Color3.fromRGB(255, 30, 30)
        local mA, mB = Color3.fromRGB(255, 250, 170), Color3.fromRGB(255, 215, 30)
        for i = 0, gradientSteps do
            local fraction = i / gradientSteps
            gradient[i] = LerpColor(daggerColor, daggerEndColor, fraction)
            hitGradient[i] = LerpColor(hA, hB, fraction)
            missGradient[i] = LerpColor(mA, mB, fraction)
        end
    end
    RebuildDaggerGradient()

    local function SyncFromWorld()
        lastWorldVersion = world.Version
        local states = {}
        for i = 1, #throwers do states[throwers[i].Animator] = throwers[i].State end
        local list, roots, newMotions = {}, {}, {}
        local localTeam = world.LocalTeam
        ownRoot, ownIsSurvivor = world.LocalRoot, localTeam == "Survivors"
        if world.LocalAnimator and ownRoot and localTeam == "Killer" then
            list[#list + 1] = {Animator = world.LocalAnimator, Root = ownRoot, IsLocal = true, State = states[world.LocalAnimator] or {}}
        end
        local plist = world.PlayerList
        for i = 1, #plist do
            local entry = plist[i]
            if not entry.IsLocal then
                local team = entry.Team
                local otherAnimator, otherRoot = entry.Animator, entry.Root
                if team and team ~= "Spectator" and otherAnimator and otherRoot and entry.RootAddr then
                    if team == "Survivors" then
                        local hum = entry.Humanoid
                        local hp = hum and hum.Health
                        if not hp or hp > 0 then
                            local id = entry.RootAddr
                            local motion = motions[id] or {VX = 0, VY = 0, VZ = 0}
                            newMotions[id] = motion
                            roots[#roots + 1] = {
                                Team = team,
                                Motion = motion,
                                Root = otherRoot,
                                RootAddr = id,
                                Head = entry.Head or otherRoot,
                                LeftLeg = entry.LeftLeg or otherRoot,
                                RightLeg = entry.RightLeg or otherRoot,
                            }
                        end
                    elseif team == "Killer" then
                        list[#list + 1] = {Animator = otherAnimator, Root = otherRoot, State = states[otherAnimator] or {}}
                    end
                end
            end
        end
        throwers, targets, motions = list, roots, newMotions
        nextTargetPosAt = 0
    end

    local function UpdateAimState(state, animator, now)
        local head = memory_read("uintptr_t", animator + activeAnimationsOffset)
        local count = memory_read("uintptr_t", animator + activeAnimationsOffset + 8)
        if not Valid(head) or not count or count > 256 then return end
        local previous, current = state.Tracks, {}
        local holding = false
        local node = memory_read("uintptr_t", head)
        for _ = 1, count do
            if not Valid(node) or node == head then break end
            local track = memory_read("uintptr_t", node + 0x10)
            if Valid(track) then
                current[track] = true
                local animation = memory_read("uintptr_t", track + trackAnimationOffset)
                local kind = Valid(animation) and aimAnimations[ReadAnimationId(animation)]
                local isNew = not previous or not previous[track]
                if kind == "Hold" then
                    holding = true
                    if isNew then state.Aiming = true end
                elseif kind == "Throw" and isNew then
                    state.Aiming = false
                    state.ThrownAt = now
                end
            end
            node = memory_read("uintptr_t", node)
        end
        if state.ThrownAt == now then state.Aiming = false end
        if holding then
            state.LastHold = now
        elseif state.Aiming and (not state.LastHold or now - state.LastHold > aimTimeout) then
            state.Aiming = false
        end
        state.Tracks = current
    end

    local function UpdateMotion(motion, px, py, pz, now)
        local dt = motion.LastTime and (now - motion.LastTime)
        if not dt or dt > 0.5 then
            motion.LX, motion.LY, motion.LZ, motion.LastTime = px, py, pz, now
            motion.VX, motion.VY, motion.VZ = 0, 0, 0
            return
        end
        if dt < 0.045 then return end
        local dx, dy, dz = px - motion.LX, py - motion.LY, pz - motion.LZ
        if dx * dx + dy * dy + dz * dz > 0.0009 then
            local invDt = 0.2 / dt
            motion.VX = motion.VX * 0.8 + dx * invDt
            motion.VY = motion.VY * 0.8 + dy * invDt
            motion.VZ = motion.VZ * 0.8 + dz * invDt
        else
            motion.VX *= 0.85
            motion.VY *= 0.85
            motion.VZ *= 0.85
        end
        motion.LX, motion.LY, motion.LZ, motion.LastTime = px, py, pz, now
    end

    local function DrawStraight(ox, oy, oz, fx, fy, fz, colors)
        local dx, dy, dz = fx - ox, fy - oy, fz - oz
        local previousX, previousY
        for i = 0, 32 do
            local fraction = i * 0.03125
            local x, y = ProjectSmooth(ox + dx * fraction, oy + dy * fraction, oz + dz * fraction)
            if x and previousX then
                DrawLine(previousX, previousY, x, y, colors[math.floor(fraction * gradientSteps)])
            end
            previousX, previousY = x, y
        end
    end

    local function PointInBody(px, py, pz, hx, hz, fx, fz, bottom, top)
        if py < bottom or py > top then return false end
        local dx, dz = hx - fx, hz - fz
        local lenSq = dx * dx + dz * dz
        local s = if lenSq > 0 then math.clamp(((px - fx) * dx + (pz - fz) * dz) / lenSq, 0, 1) else 0
        local offX, offZ = px - (fx + dx * s), pz - (fz + dz * s)
        return offX * offX + offZ * offZ <= hitRadiusSq
    end

    local function BuildArc(ox, oy, oz, vx, vy, vz, endY)
        local rise = vy + daggerGravity * daggerLag * 0.5
        local drop = if endY then oy - endY else daggerMaxDrop
        local discriminant = rise * rise + 2 * daggerGravity * drop
        if discriminant < 0 then return nil end
        local endTime = math.min(daggerMaxTime, (rise + math.sqrt(discriminant)) / daggerGravity)
        local steps = math.max(1, math.ceil(endTime / daggerStep))
        local halfG = daggerGravity * 0.5
        for i = 0, steps do
            local t = endTime * i / steps
            arcX[i] = ox + vx * t
            arcY[i] = oy + vy * t - halfG * t * (t - daggerLag)
            arcZ[i] = oz + vz * t
        end
        return steps, endTime
    end

    local function ArcHits(ox, oy, oz, vx, vy, vz, endY)
        local steps, endTime = BuildArc(ox, oy, oz, vx, vy, vz, endY)
        if not steps then return false end
        local invSamples = 1 / hitSamples
        for i = 1, steps do
            local t = endTime * i / steps
            local ax, ay, az = arcX[i - 1], arcY[i - 1], arcZ[i - 1]
            local dx, dy, dz = arcX[i] - ax, arcY[i] - ay, arcZ[i] - az
            for j = 1, #targets do
                local target = targets[j]
                if target.HasPos then
                    local m = target.Motion
                    local sx, sz = m.VX * t, m.VZ * t
                    local hx, hz = target.HX + sx, target.HZ + sz
                    local fx, fz = target.FX + sx, target.FZ + sz
                    local bottom, top = target.Bottom, target.HY + headTop
                    for s = 0, hitSamples do
                        local f = s * invSamples
                        if PointInBody(ax + dx * f, ay + dy * f, az + dz * f, hx, hz, fx, fz, bottom, top) then
                            return true
                        end
                    end
                end
            end
        end
        return false
    end

    local function ArcHeight(speed, distance, angle)
        local horizontal = speed * math.cos(angle)
        if horizontal <= 1e-3 then return -math.huge, 0 end
        local t = distance / horizontal
        return speed * math.sin(angle) * t - daggerGravity * t * (t - daggerLag) * 0.5, t
    end

    local function SolvePitch(speed, distance, rise)
        local low, high = -1.4, 1.4
        for _ = 1, 18 do
            local third = (high - low) * 0.33333333
            if ArcHeight(speed, distance, low + third) < ArcHeight(speed, distance, high - third) then
                low += third
            else
                high -= third
            end
        end
        local peak = (low + high) * 0.5
        if ArcHeight(speed, distance, peak) < rise then return nil end
        low, high = -1.4, peak
        for _ = 1, 18 do
            local middle = (low + high) * 0.5
            if ArcHeight(speed, distance, middle) < rise then low = middle else high = middle end
        end
        local angle = (low + high) * 0.5
        local _, t = ArcHeight(speed, distance, angle)
        return angle, t
    end

    world.VeilAim.Solve = function(cframe, target, speed, locked)
        if not target.HasPos then return nil end
        local origin, look = cframe.Position, cframe.LookVector
        local cx, cy, cz = target.PX, (target.Bottom + target.HY + headTop) * 0.5, target.PZ
        local ox, oy, oz = origin.X, origin.Y, origin.Z
        local tcx, tcy, tcz = cx - ox, cy - oy, cz - oz
        local mag = math.sqrt(tcx * tcx + tcy * tcy + tcz * tcz)
        if mag < 1 then return nil end
        if not locked then
            local dot = (look.X * tcx + look.Y * tcy + look.Z * tcz) / mag
            if math.deg(math.acos(math.clamp(dot, -1, 1))) > world.VeilAim.Fov then return nil end
        end
        local m = target.Motion
        local mvx, mvz = m.VX, m.VZ
        local t, angle = 0, nil
        local px, py, pz = cx, cy, cz
        for _ = 1, 3 do
            px, pz = cx + mvx * t, cz + mvz * t
            local fx, fz = px - ox, pz - oz
            angle, t = SolvePitch(speed, math.sqrt(fx * fx + fz * fz), py - oy)
            if not angle then return nil end
        end
        world.VeilAim.MarkX, world.VeilAim.MarkY, world.VeilAim.MarkZ = px, py, pz
        world.VeilAim.HasMark = true
        local fx, fz = px - ox, pz - oz
        local flatMag = math.sqrt(fx * fx + fz * fz)
        if flatMag < 0.01 then return nil end
        local cosA = math.cos(angle) / flatMag
        return Vector3.new(fx * cosA, math.sin(angle), fz * cosA)
    end

    local lastSteerAt = 0
    world.VeilAim.Steer = function(camera, position, look, want)
        if look:Dot(want) > 0.999985 or not Running() then return end
        local spd = world.VeilAim.Speed
        if spd >= 0.999 then
            camera.lookAt(position, position + want)
            return
        end
        local now = tick()
        local dt = math.clamp(now - lastSteerAt, 0.001, 0.05)
        lastSteerAt = now
        local alpha = 1 - (1 - spd) ^ (dt * 60)
        local blended = look + (want - look) * alpha
        if blended.Magnitude < 1e-4 then return end
        camera.lookAt(position, position + blended.Unit)
    end

    local function DrawArc(ox, oy, oz, vx, vy, vz, sox, soy, soz, endY, colors)
        local steps = BuildArc(ox, oy, oz, vx, vy, vz, endY)
        if not steps then return end
        local minDepth = if sox then 0.05 else nil
        local invSteps = 1 / steps
        local previousX, previousY
        for i = 0, steps do
            local fraction = i * invSteps
            local px, py, pz = arcX[i], arcY[i], arcZ[i]
            if sox then
                local w = 1 - fraction
                px += sox * w
                py += soy * w
                pz += soz * w
            end
            local x, y = ProjectSmooth(px, py, pz, minDepth)
            if x and previousX then
                DrawLine(previousX, previousY, x, y, colors[math.floor(fraction * gradientSteps)])
            end
            previousX, previousY = x, y
        end
    end

    local function TargetBody()
        if not frame.Ready then return nil end
        local best, bestDistSq
        local width, height = frame.Width, frame.Height
        local halfW, halfH = frame.HalfWidth, frame.HalfHeight
        for i = 1, #targets do
            local target = targets[i]
            if target.HasPos then
                local x, y = ProjectFast(target.PX, target.PY, target.PZ)
                if x and y and x >= 0 and x <= width and y >= 0 and y <= height then
                    local dx, dy = x - halfW, y - halfH
                    local d2 = dx * dx + dy * dy
                    if not bestDistSq or d2 < bestDistSq then
                        best, bestDistSq = target, d2
                    end
                end
            end
        end
        return best
    end

    local function RefreshTargetPositions(now)
        if now < nextTargetPosAt then return end
        nextTargetPosAt = now + 0.033
        for i = 1, #targets do
            local target = targets[i]
            local pos = target.Root.Position
            local head, left, right = target.Head.Position, target.LeftLeg.Position, target.RightLeg.Position
            if pos and head and left and right then
                target.HasPos = true
                target.PX, target.PY, target.PZ = pos.X, pos.Y, pos.Z
                target.HX, target.HY, target.HZ = head.X, head.Y, head.Z
                target.FX, target.FZ = (left.X + right.X) * 0.5, (left.Z + right.Z) * 0.5
                target.Bottom = math.min(left.Y, right.Y) - legHalfHeight
                UpdateMotion(target.Motion, pos.X, pos.Y, pos.Z, now)
            else
                target.HasPos = false
            end
        end
    end

    local function EnemyArc(thrower)
        local rootPos, rootCF = thrower.Root.Position, thrower.Root.CFrame
        if not rootPos or not rootCF then
            thrower.HasLine = false
            return
        end
        local ox, oy, oz = rootPos.X, rootPos.Y + daggerHeight, rootPos.Z
        local look = rootCF.LookVector
        local lmag = look.Magnitude
        if lmag < 0.01 then
            thrower.HasLine = false
            return
        end
        local farthestSq = 0
        for i = 1, #targets do
            local t = targets[i]
            if t.HasPos then
                local dx, dy, dz = t.PX - ox, t.PY - oy, t.PZ - oz
                local d2 = dx * dx + dy * dy + dz * dz
                if d2 > farthestSq then farthestSq = d2 end
            end
        end
        if ownIsSurvivor and frame.Ready then
            local dx, dy, dz = frame.PX - ox, frame.PY - oy, frame.PZ - oz
            local d2 = dx * dx + dy * dy + dz * dz
            if d2 > farthestSq then farthestSq = d2 end
        end
        local dist = if farthestSq > 0 then math.sqrt(farthestSq) + 10 else 100
        local scale = dist / lmag
        thrower.OX, thrower.OY, thrower.OZ = ox, oy, oz
        thrower.FX, thrower.FY, thrower.FZ = ox + look.X * scale, oy + look.Y * scale, oz + look.Z * scale
        thrower.HasLine = true
    end

    local function UpdateSpearAttributes(now)
        if world.KillerAddr ~= lastKillerAddr then
            lastKillerAddr = world.KillerAddr
            cachedSpearMode, cachedSpearEquipped = false, false
            nextSpearModeAt, nextSpearEquipAt = 0, 0
            spearEquipMissing = false
        end
        if world.LocalTeam ~= "Killer" or world.KillerType ~= "Veil" or not world.KillerCharacter then
            cachedSpearMode, cachedSpearEquipped = false, false
            return
        end
        if now >= nextSpearModeAt then
            nextSpearModeAt = now + 0.15
            cachedSpearMode = ReadAttribute(world.KillerCharacter, "spearmode") == true
        end
        if cachedSpearMode then
            cachedSpearEquipped = true
        elseif bVeilCrosshair and now >= nextSpearEquipAt then
            local eq = ReadAttribute(world.KillerCharacter, "VeilSpearEquipped")
            if eq == nil then
                spearEquipMissing = true
                cachedSpearEquipped = false
                nextSpearEquipAt = now + 2.5
            else
                spearEquipMissing = false
                cachedSpearEquipped = eq == true
                nextSpearEquipAt = now + 0.4
            end
        elseif not bVeilCrosshair then
            cachedSpearEquipped = false
        end
    end

    UpdateDaggerAim = function(now, reset)
        if reset then
            throwers, targets, motions = {}, {}, {}
            lastWorldVersion = -1
        end
        if world.Version ~= lastWorldVersion then
            SyncFromWorld()
        end
        if #throwers == 0 then return false end

        local leftHeld = ismouse1pressed() == true
        UpdateCharge(now, leftHeld)
        UpdateSpearAttributes(now)

        local anyAiming = false
        for i = 1, #throwers do
            local thrower = throwers[i]
            if not animVerified then VerifyAnimationOffset(thrower.Animator) end
            UpdateAimState(thrower.State, thrower.Animator, now)
            if thrower.IsLocal then
                thrower.SpearEquipped = cachedSpearEquipped
                thrower.Aiming = (thrower.State.Aiming == true and leftHeld) or cachedSpearMode
            else
                thrower.Aiming = thrower.State.Aiming == true and bDaggerTrajectory
            end
            if thrower.Aiming then anyAiming = true end
        end

        if anyAiming then
            RefreshTargetPositions(now)
        end

        for i = 1, #throwers do
            local thrower = throwers[i]
            local bodyTarget
            if thrower.IsLocal then
                local aim = world.VeilAim
                aim.Target = nil
                aim.TargetLocked = false
                local keyHeld = aim.KeyHeld and aim.KeyHeld()
                if not keyHeld or not thrower.Aiming then aim.LockedAddr = nil end
                if aim.Enabled and thrower.Aiming and world.KillerType == "Veil" then
                    local target
                    if aim.LockedAddr then
                        for j = 1, #targets do
                            if targets[j].RootAddr == aim.LockedAddr then target = targets[j]; break end
                        end
                    end
                    local locked = target ~= nil
                    if not target then
                        bodyTarget = TargetBody()
                        target = bodyTarget
                    end
                    if target then
                        aim.Target = target
                        aim.TargetLocked = locked
                        if keyHeld then aim.LockedAddr = target.RootAddr end
                    end
                end
            end
            if thrower.Aiming then
                if thrower.IsLocal and bDaggerTrajectory and now >= nextArcHitAt then
                    nextArcHitAt = now + 0.05
                    local target = bodyTarget or TargetBody()
                    local ownPos = ownRoot and ownRoot.Position
                    local endY = if target then target.Bottom elseif ownPos then ownPos.Y - groundOffset else nil
                    thrower.EndY = endY
                    if frame.Ready then
                        local spd = ChargeAt(now)
                        thrower.Hit = ArcHits(frame.PX, frame.PY, frame.PZ, frame.LX * spd, frame.LY * spd, frame.LZ * spd, endY)
                    end
                elseif not thrower.IsLocal then
                    EnemyArc(thrower)
                end
            end
        end
        return anyAiming or cachedSpearEquipped
    end

    RenderDaggerTrajectory = function(now)
        UpdateCharge(now, ismouse1pressed() == true)
        for i = 1, #throwers do
            local thrower = throwers[i]
            if thrower.IsLocal then
                local aim = world.VeilAim
                aim.HasMark = false
                local target = thrower.Aiming and aim.Enabled and aim.Target
                if target then
                    local pos = target.Root.Position
                    local head = target.Head.Position
                    if pos and head then
                        target.HasPos = true
                        target.PX, target.PY, target.PZ = pos.X, pos.Y, pos.Z
                        target.HX, target.HY, target.HZ = head.X, head.Y, head.Z
                    end
                    local camera, cf = frame.Camera, frame.CF
                    if camera and cf then
                        local want = aim.Solve(cf, target, ChargeAt(now), aim.TargetLocked)
                        if want and aim.KeyHeld and aim.KeyHeld() then
                            aim.Steer(camera, frame.Pos, frame.Look, want)
                        end
                    end
                end
                if thrower.Aiming and aim.Enabled and aim.HasMark then
                    local x, y = ProjectSmooth(aim.MarkX, aim.MarkY, aim.MarkZ)
                    if x then
                        local size = aim.XSize
                        DrawLine(x - size, y - size, x + size, y + size, aim.XColor)
                        DrawLine(x - size, y + size, x + size, y - size, aim.XColor)
                    end
                end
                if (thrower.SpearEquipped or thrower.Aiming) and bVeilCrosshair and world.KillerType == "Veil" then
                    local cx, cy = frame.HalfWidth, frame.HalfHeight
                    local gap, len = 4, 9
                    DrawLine(cx - gap - len, cy, cx - gap, cy, crosshairColor)
                    DrawLine(cx + gap, cy, cx + gap + len, cy, crosshairColor)
                    DrawLine(cx, cy - gap - len, cx, cy - gap, crosshairColor)
                    DrawLine(cx, cy + gap, cx, cy + gap + len, crosshairColor)
                end
                if thrower.Aiming and bDaggerTrajectory then
                    local spd = ChargeAt(now)
                    DrawArc(
                        frame.PX, frame.PY, frame.PZ,
                        frame.LX * spd, frame.LY * spd, frame.LZ * spd,
                        frame.RX * localRightOffset + frame.LX * localForwardOffset,
                        frame.RY * localRightOffset + frame.LY * localForwardOffset,
                        frame.RZ * localRightOffset + frame.LZ * localForwardOffset,
                        thrower.EndY,
                        if thrower.Hit then hitGradient else missGradient
                    )
                end
            elseif thrower.Aiming and bDaggerTrajectory then
                if thrower.HasLine then
                    DrawStraight(thrower.OX, thrower.OY, thrower.OZ, thrower.FX, thrower.FY, thrower.FZ, gradient)
                end
            end
        end
    end
end

-- Unified world player & character cache (reuses resolved parts by Character.Address, zero redundant FindFirstChild)
local function RefreshWorld(now)
    local cache = world.PlayerCache
    local seen = {}
    local list = {}
    local localAddr = LocalPlayer and LocalPlayer.Address
    local plrs = Players:GetPlayers()
    local killerEntry = nil
    local localEntry = nil

    for i = 1, #plrs do
        local plr = plrs[i]
        local pAddr = plr and plr.Address
        if Valid(pAddr) then
            seen[pAddr] = true
            local entry = cache[pAddr]
            if not entry then
                entry = {Player = plr, PlayerAddr = pAddr, IsLocal = pAddr == localAddr, NextTeam = 0}
                cache[pAddr] = entry
            else
                entry.Player = plr
                entry.IsLocal = pAddr == localAddr
            end
            local ch = plr.Character
            local cAddr = ch and ch.Address
            if not Valid(cAddr) then
                if entry.CharAddr ~= nil then
                    entry.CharAddr, entry.Character, entry.Root, entry.RootAddr = nil, nil, nil, nil
                    entry.Humanoid, entry.Animator, entry.Head, entry.LeftLeg, entry.RightLeg = nil, nil, nil, nil, nil
                    entry.NextTeam = 0
                end
            elseif cAddr ~= entry.CharAddr then
                entry.CharAddr = cAddr
                entry.Character = ch
                entry.NextTeam = 0
                local root = ch:FindFirstChild("HumanoidRootPart")
                local hum = ch:FindFirstChild("Humanoid")
                local anim = hum and hum:FindFirstChild("Animator")
                entry.Root = root
                entry.RootAddr = root and root.Address
                entry.Humanoid = hum
                entry.Animator = anim and anim.Address
                entry.Head = (root and ch:FindFirstChild("Head")) or root
                entry.LeftLeg = (root and ch:FindFirstChild("Left Leg")) or root
                entry.RightLeg = (root and ch:FindFirstChild("Right Leg")) or root
            else
                entry.Character = ch
                if not entry.Root then
                    local root = ch:FindFirstChild("HumanoidRootPart")
                    if root then
                        entry.Root, entry.RootAddr = root, root.Address
                        entry.Head = ch:FindFirstChild("Head") or root
                        entry.LeftLeg = ch:FindFirstChild("Left Leg") or root
                        entry.RightLeg = ch:FindFirstChild("Right Leg") or root
                    end
                end
                if not entry.Animator then
                    local hum = entry.Humanoid or ch:FindFirstChild("Humanoid")
                    entry.Humanoid = hum
                    local anim = hum and hum:FindFirstChild("Animator")
                    entry.Animator = anim and anim.Address
                end
            end
            if not entry.Team or now >= entry.NextTeam then
                entry.Team = TeamName(plr)
                entry.NextTeam = now + 1.0
            end
            if entry.IsLocal then localEntry = entry end
            if entry.Team == "Killer" and not killerEntry then killerEntry = entry end
            list[#list + 1] = entry
        end
    end

    for pAddr in pairs(cache) do
        if not seen[pAddr] then cache[pAddr] = nil end
    end

    world.PlayerList = list
    world.Version += 1
    world.LocalTeam = localEntry and localEntry.Team or TeamName(LocalPlayer)
    world.LocalCharacter = localEntry and localEntry.Character
    world.LocalRoot = localEntry and localEntry.Root
    world.LocalAnimator = localEntry and localEntry.Animator

    local killerCharacter = killerEntry and killerEntry.Character
    local killerAddr = killerEntry and killerEntry.CharAddr
    if killerAddr ~= world.KillerAddr then
        world.KillerAddr = killerAddr
        world.NextKillerType = 0
        world.KillerTypeMisses = 0
    end
    world.KillerCharacter = killerCharacter
    world.KillerRoot = killerEntry and killerEntry.Root
    world.KillerAnimator = killerEntry and killerEntry.Animator
    if not killerCharacter then
        world.KillerType = ""
    elseif now >= world.NextKillerType then
        local raw = ReadAttribute(killerCharacter, "MorphedKiller")
        if raw ~= nil and raw ~= "" then
            world.KillerType = tostring(raw)
            world.KillerTypeMisses = 0
            world.NextKillerType = now + 2.5
        else
            world.KillerType = ""
            local misses = (world.KillerTypeMisses or 0) + 1
            world.KillerTypeMisses = misses
            world.NextKillerType = now + (if misses >= 2 then 4.0 else 1.5)
        end
    end
end

-- Bear traps and Cure zombies (render-rate smooth bones, flat arrays, zero per-frame allocations)
local RenderMapEntities, HasMapEntities
do
    local traps, zombies = {}, {}
    local trapList, zombieList = {}, {}
    local limbs = {"Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg"}
    local classifyWindow = 3

    local function RebuildEntityLists()
        local tl, zl = {}, {}
        for _, t in pairs(traps) do tl[#tl + 1] = t end
        for _, z in pairs(zombies) do zl[#zl + 1] = z end
        trapList, zombieList = tl, zl
    end

    local function GetLimbPosUp(part)
        if not part then return nil end
        local ok, cf = pcall(ReadPartCFrame, part)
        if ok and cf then
            local p, u = cf.Position, cf.UpVector
            return p.X, p.Y, p.Z, u.X, u.Y, u.Z
        end
        return nil
    end

    local lastZombiePosAt = 0
    local function UpdateZombiePositions(now)
        if now - lastZombiePosAt < 0.033 then return end
        lastZombiePosAt = now
        for i = 1, #zombieList do
            local zombie = zombieList[i]
            local parts = zombie.Parts
            local hx, hy, hz = GetLimbPosUp(parts.Head)
            local tx, ty, tz, tux, tuy, tuz = GetLimbPosUp(parts.Torso)
            local coords = zombie.Coords
            local n = 0
            if hx and tx then
                local nx, ny, nz = tx + tux, ty + tuy, tz + tuz
                local px, py, pz = tx - tux, ty - tuy, tz - tuz
                coords[1], coords[2], coords[3], coords[4], coords[5], coords[6] = hx, hy, hz, nx, ny, nz
                coords[7], coords[8], coords[9], coords[10], coords[11], coords[12] = nx, ny, nz, px, py, pz
                n = 12
                local laX, laY, laZ, laUX, laUY, laUZ = GetLimbPosUp(parts["Left Arm"])
                if laX then
                    local sx, sy, sz = laX + laUX, laY + laUY, laZ + laUZ
                    coords[n + 1], coords[n + 2], coords[n + 3], coords[n + 4], coords[n + 5], coords[n + 6] = nx, ny, nz, sx, sy, sz
                    coords[n + 7], coords[n + 8], coords[n + 9], coords[n + 10], coords[n + 11], coords[n + 12] = sx, sy, sz, laX - laUX, laY - laUY, laZ - laUZ
                    n += 12
                end
                local raX, raY, raZ, raUX, raUY, raUZ = GetLimbPosUp(parts["Right Arm"])
                if raX then
                    local sx, sy, sz = raX + raUX, raY + raUY, raZ + raUZ
                    coords[n + 1], coords[n + 2], coords[n + 3], coords[n + 4], coords[n + 5], coords[n + 6] = nx, ny, nz, sx, sy, sz
                    coords[n + 7], coords[n + 8], coords[n + 9], coords[n + 10], coords[n + 11], coords[n + 12] = sx, sy, sz, raX - raUX, raY - raUY, raZ - raUZ
                    n += 12
                end
                local llX, llY, llZ, llUX, llUY, llUZ = GetLimbPosUp(parts["Left Leg"])
                if llX then
                    local sx, sy, sz = llX + llUX, llY + llUY, llZ + llUZ
                    coords[n + 1], coords[n + 2], coords[n + 3], coords[n + 4], coords[n + 5], coords[n + 6] = px, py, pz, sx, sy, sz
                    coords[n + 7], coords[n + 8], coords[n + 9], coords[n + 10], coords[n + 11], coords[n + 12] = sx, sy, sz, llX - llUX, llY - llUY, llZ - llUZ
                    n += 12
                end
                local rlX, rlY, rlZ, rlUX, rlUY, rlUZ = GetLimbPosUp(parts["Right Leg"])
                if rlX then
                    local sx, sy, sz = rlX + rlUX, rlY + rlUY, rlZ + rlUZ
                    coords[n + 1], coords[n + 2], coords[n + 3], coords[n + 4], coords[n + 5], coords[n + 6] = px, py, pz, sx, sy, sz
                    coords[n + 7], coords[n + 8], coords[n + 9], coords[n + 10], coords[n + 11], coords[n + 12] = sx, sy, sz, rlX - rlUX, rlY - rlUY, rlZ - rlUZ
                    n += 12
                end
                zombie.HX, zombie.HY, zombie.HZ = hx, hy + 1.5, hz
                zombie.HasHead = true
            else
                zombie.HasHead = false
            end
            zombie.CoordCount = n
        end
    end

    SpawnLoop("Map entities", function()
        local known, firstSeen = {}, {}
        local mapAddress
        local prevWantTraps, prevWantZombies = false, false
        while Running() do
            local wantTraps, wantZombies = bTrapESP, bZombieESP
            if (wantTraps and not prevWantTraps) or (wantZombies and not prevWantZombies) then
                table.clear(known); table.clear(firstSeen)
            end
            prevWantTraps, prevWantZombies = wantTraps, wantZombies
            if not wantTraps and #trapList > 0 then table.clear(traps); trapList = {} end
            if not wantZombies and #zombieList > 0 then table.clear(zombies); zombieList = {} end
            local map = (wantTraps or wantZombies) and isrbxactive() and workspace:FindFirstChild("Map")
            if not map then
                mapAddress = nil
                task.wait(0.5)
            else
                if map.Address ~= mapAddress then
                    mapAddress = map.Address
                    table.clear(known); table.clear(firstSeen); table.clear(traps); table.clear(zombies)
                    trapList, zombieList = {}, {}
                end
                local now = tick()
                local seen = {}
                local queue = map:GetChildren()
                local changed = false
                local index, checked = 1, 0
                while index <= #queue and index <= 20000 do
                    local child = queue[index]
                    index += 1
                    local address = child.Address
                    if not seen[address] then
                        seen[address] = true
                        local kind = known[address]
                        if kind == nil then
                            local name = child.Name
                            if string.match(name, "^%d+$") then
                                kind = "Folder"
                                known[address] = kind
                            elseif name == "BearTrap" then
                                local cube = child:FindFirstChild("Cube")
                                local pos = cube and cube.Position
                                if pos then
                                    traps[address] = {
                                        X = pos.X, Y = pos.Y, Z = pos.Z,
                                        TopVec = Vector3.new(pos.X, pos.Y + 0.55, pos.Z),
                                        BotVec = Vector3.new(pos.X, pos.Y - 0.55, pos.Z),
                                        Dist = -1, Label = "",
                                    }
                                    kind = "Trap"
                                    known[address] = kind
                                    changed = true
                                end
                            elseif wantZombies and child.ClassName == "Model" then
                                firstSeen[address] = firstSeen[address] or now
                                if child:FindFirstChild("Humanoid") and child:FindFirstChild("HumanoidRootPart") and child:FindFirstChild("RagdollConstraints") then
                                    if Players:FindFirstChild(name) then
                                        known[address] = false
                                    else
                                        local parts = {}
                                        for i = 1, #limbs do parts[limbs[i]] = child:FindFirstChild(limbs[i]) end
                                        zombies[address] = {Parts = parts, Coords = table.create(60), CoordCount = 0, HasHead = false}
                                        kind = "Zombie"
                                        known[address] = kind
                                        changed = true
                                    end
                                elseif now - firstSeen[address] > classifyWindow then
                                    known[address] = false
                                end
                            else
                                known[address] = false
                            end
                            checked += 1
                            if checked % 200 == 0 then task.wait() end
                        end
                        if kind == "Folder" then
                            local gkids = child:GetChildren()
                            for g = 1, #gkids do queue[#queue + 1] = gkids[g] end
                        end
                    end
                end
                for address in pairs(known) do
                    if not seen[address] then
                        if traps[address] or zombies[address] then changed = true end
                        known[address], firstSeen[address], traps[address], zombies[address] = nil, nil, nil, nil
                    end
                end
                if changed then RebuildEntityLists() end
                task.wait(0.75)
            end
        end
    end)

    HasMapEntities = function()
        return (bTrapESP and #trapList > 0) or (bZombieESP and #zombieList > 0)
    end

    RenderMapEntities = function()
        if bTrapESP and #trapList > 0 then
            local fpx, fpy, fpz = frame.PX, frame.PY, frame.PZ
            local fw, fh = frame.Width, frame.Height
            for i = 1, #trapList do
                local trap = trapList[i]
                local tx, ty = ProjectVec(trap.TopVec, trap.X, trap.Y + 0.55, trap.Z)
                local bx, by = ProjectVec(trap.BotVec, trap.X, trap.Y - 0.55, trap.Z)
                if tx and bx and tx >= -60 and tx <= fw + 60 and by >= -60 and ty <= fh + 60 then
                    local cx = (tx + bx) * 0.5
                    local height = math.max(12, by - ty)
                    local width = math.max(18, height * 1.15)
                    local left = cx - width * 0.5
                    local topY = ty
                    local right = left + width
                    local bottomY = topY + height
                    DrawLine(left, topY, right, topY, trapColor)
                    DrawLine(right, topY, right, bottomY, trapColor)
                    DrawLine(right, bottomY, left, bottomY, trapColor)
                    DrawLine(left, bottomY, left, topY, trapColor)
                    local dx, dy, dz = trap.X - fpx, trap.Y - fpy, trap.Z - fpz
                    local dist = math.floor(math.sqrt(dx * dx + dy * dy + dz * dz) + 0.5)
                    if trap.Dist ~= dist then
                        trap.Dist = dist
                        trap.Label = "Trap " .. tostring(dist) .. "m"
                    end
                    DrawText(cx, topY - 15, trap.Label, trapColor)
                end
            end
        end
        if bZombieESP and #zombieList > 0 then
            UpdateZombiePositions(tick())
            for z = 1, #zombieList do
                local zombie = zombieList[z]
                local coords = zombie.Coords
                for i = 1, zombie.CoordCount, 6 do
                    local ax, ay = ProjectSmooth(coords[i], coords[i + 1], coords[i + 2])
                    local bx, by = ProjectSmooth(coords[i + 3], coords[i + 4], coords[i + 5])
                    if ax and bx then DrawLine(ax, ay, bx, by, zombieColor) end
                end
                if zombie.HasHead then
                    local x, y = ProjectSmooth(zombie.HX, zombie.HY, zombie.HZ)
                    if x then DrawText(x, y, "Zombie", zombieColor) end
                end
            end
        end
    end
end

-- Info HUD (dirty-flagged rendering: zero per-frame Drawing writes when unchanged)
local UpdateInfoHud, RenderInfoHud
do
    local style = {
        File = "vd_hud.txt",
        TitleHeight = 28,
        LineHeight = 18,
        TextSize = 13,
        CharWidth = 6.8,
        Padding = 8,
        GripSize = 12,
        MinWidth = 210,
        MaxLines = 40,
        Background = Color3.fromRGB(18, 19, 22),
        Border = Color3.fromRGB(48, 50, 56),
        Bar = Color3.fromRGB(22, 23, 27),
        Divider = Color3.fromRGB(42, 44, 50),
        BarBg = Color3.fromRGB(46, 48, 54),
        TextColor = Color3.fromRGB(235, 236, 240),
        Muted = Color3.fromRGB(135, 138, 148),
        Heading = Color3.fromRGB(235, 236, 240),
        Idle = Color3.fromRGB(185, 188, 198),
        Working = Color3.fromRGB(255, 210, 75),
        Failing = Color3.fromRGB(255, 85, 85),
        Done = Color3.fromRGB(82, 209, 100),
    }
    style.KillerAttributes = {
        Veil = {
            {Attribute = "spearmode", Name = "Spear equipped", Kind = "Bool", TrueColor = style.Failing},
            {Attribute = "Spears", Name = "Spears", Kind = "Number"},
            {Attribute = "special", Name = "Special spear", Kind = "Bool", TrueColor = style.Working},
        },
        Slasher = {
            {Attribute = "LakeMist", Name = "Invisible", Kind = "Bool", TrueColor = style.Failing},
            {Attribute = "Pursuit", Name = "Pursuiting", Kind = "Bool", TrueColor = style.Failing},
        },
        Butcher = {
            {Attribute = "Beartraps", Name = "Bear traps", Kind = "Number"},
        },
        Killer = {
            {Attribute = "Frenzy", Name = "Killer frenzy", Kind = "Bool", TrueColor = style.Failing},
        },
        Masked = {
            {Attribute = "Mask", Name = "Mask type", Kind = "Text", OtherColor = style.Working, Values = {
                Tony = {Text = "Lethal punches", Color = style.Working},
                Richard = {Text = "Basic"},
                Cobra = {Text = "Extended lunge", Color = style.Working},
                Rabbit = {Text = "Faster vaults", Color = style.Working},
                Brandon = {Text = "Walk faster", Color = style.Working},
                Richter = {Text = "Complete stealth", Color = style.Working},
                Alex = {Text = "Chainsaw time", Color = style.Working},
            }},
        },
    }

    -- Byte-indexed character width table (zero string.sub allocations)
    local charW = {}
    for b = 0, 127 do charW[b] = 5.8 end
    for b = 65, 90 do charW[b] = 7.0 end
    for _, ch in {"i", "l", "I", "1", ".", ":", " ", "|"} do charW[string.byte(ch)] = 3.5 end
    for _, ch in {"f", "j", "r", "t", "/", "-"} do charW[string.byte(ch)] = 4.5 end
    for _, ch in {"M", "W", "%", "m", "w"} do charW[string.byte(ch)] = 8.0 end

    local function TextWidth(str)
        local w = 0
        for i = 1, #str do
            w += charW[string.byte(str, i)] or 5.8
        end
        return math.ceil(w)
    end

    local hud = {
        X = 40, Y = 200, Width = 256, Height = 0,
        Lines = {}, NextKiller = 0, NextRead = 0, NextPerks = 0,
        Perks = {}, Values = {}, Shown = {}, ReadIndex = 0,
        WasDown = false, Dirty = true, Visible = false, Created = false,
    }
    if isfile(style.File) then
        local x, y, w = string.match(readfile(style.File), "(%-?%d+) (%-?%d+) (%d+)")
        if x then
            local cam = world.GetCamera(tick())
            local vp = cam and cam.ViewportSize
            local maxX = if vp and vp.X > 100 then vp.X - 100 else 1800
            local maxY = if vp and vp.Y > 100 then vp.Y - 60 else 1000
            hud.X = math.clamp(tonumber(x), 0, maxX)
            hud.Y = math.clamp(tonumber(y), 0, maxY)
            hud.Width = math.max(tonumber(w), style.MinWidth)
        end
    end

    local background, border, bar, headerLine, grip1, grip2, grip3, title
    local rows, vals, barsBg, barsFill, dividers, arrowLines, parts

    local function Create(kind, properties)
        local object = Drawing.new(kind)
        if kind == "Text" and textFont then object.Font = textFont end
        for key, value in pairs(properties) do object[key] = value end
        object.Visible = false
        allDrawings[#allDrawings + 1] = object
        return {Object = object, Visible = false}
    end

    -- Lazy-allocate HUD Drawings only if the user actually turns Info HUD on
    local function EnsureHudDrawings()
        if hud.Created then return end
        hud.Created = true
        background = Create("Square", {Filled = true, Color = style.Background, Transparency = 0.92, Rounding = 8, ZIndex = 10})
        border = Create("Square", {Filled = false, Thickness = 1, Color = style.Border, Transparency = 0.95, Rounding = 8, ZIndex = 11})
        bar = Create("Square", {Filled = true, Color = style.Bar, Transparency = 0.95, Rounding = 8, ZIndex = 11})
        headerLine = Create("Square", {Filled = true, Color = style.Divider, Transparency = 0.95, ZIndex = 12})
        grip1 = Create("Circle", {Filled = true, NumSides = 8, Radius = 1.2, Color = style.Muted, Transparency = 0.85, ZIndex = 13})
        grip2 = Create("Circle", {Filled = true, NumSides = 8, Radius = 1.2, Color = style.Muted, Transparency = 0.85, ZIndex = 13})
        grip3 = Create("Circle", {Filled = true, NumSides = 8, Radius = 1.2, Color = style.Muted, Transparency = 0.85, ZIndex = 13})
        title = Create("Text", {Size = style.TextSize, Outline = true, Center = false, Color = style.TextColor, Text = "Info HUD", ZIndex = 13})
        rows, vals, barsBg, barsFill, dividers, arrowLines = {}, {}, {}, {}, {}, {}
        parts = {background, border, bar, headerLine, grip1, grip2, grip3, title}
    end

    local function GrowRows(count, gaps)
        for i = #rows + 1, count do
            rows[i] = Create("Text", {Size = style.TextSize, Outline = true, Center = false, ZIndex = 13})
            vals[i] = Create("Text", {Size = style.TextSize, Outline = true, Center = false, ZIndex = 13})
            barsBg[i] = Create("Square", {Filled = true, Color = style.BarBg, Transparency = 0.95, Rounding = 3, ZIndex = 12})
            barsFill[i] = Create("Square", {Filled = true, Color = style.Done, Transparency = 1, Rounding = 3, ZIndex = 13})
        end
        for i = #dividers + 1, math.min(gaps, style.MaxLines) do
            dividers[i] = Create("Square", {Filled = true, Color = style.Divider, Transparency = 0.9, ZIndex = 12})
        end
    end

    local MAX_ARROWS = 24
    local function GetArrow(i)
        if not arrowLines[i] then
            arrowLines[i] = {
                Left = Create("Line", {Thickness = 1.5, Transparency = 1, ZIndex = 13}),
                Right = Create("Line", {Thickness = 1.5, Transparency = 1, ZIndex = 13}),
            }
        end
        return arrowLines[i]
    end

    local function Show(entry, visible)
        if entry.Visible ~= visible then
            entry.Visible = visible
            entry.Object.Visible = visible
        end
    end

    local function Place(entry, key, x, y)
        x, y = math.floor(x + 0.5), math.floor(y + 0.5)
        local kx, ky = key .. "X", key .. "Y"
        if entry[kx] ~= x or entry[ky] ~= y then
            entry[kx], entry[ky] = x, y
            entry.Object[key] = Vector2.new(x, y)
        end
    end

    local function Set(entry, key, value)
        if entry[key] ~= value then
            entry[key] = value
            entry.Object[key] = value
        end
    end

    local function FormatValue(shown, value)
        if shown.Kind == "Bool" then
            local state = value == true or value == "true"
            return if state then "ON" else "OFF", if state and shown.TrueColor then shown.TrueColor else style.Muted
        end
        if value == nil then value = shown.Missing end
        if value == nil then return "?", style.Muted end
        if shown.Kind == "Text" then
            local text = tostring(value)
            local mapped = shown.Values and shown.Values[text]
            if mapped then return mapped.Text, mapped.Color or style.TextColor end
            return text, shown.OtherColor or style.TextColor
        end
        local number = tonumber(value)
        if not number then return tostring(value), style.TextColor end
        local color = if shown.NormalValue and number > shown.NormalValue + 1e-6 then shown.ChangedColor else style.TextColor
        local text
        if shown.Decimals then
            local scale = 10 ^ shown.Decimals
            text = string.format("%." .. shown.Decimals .. "f", math.floor(number * scale + 1e-9) / scale)
        elseif number == math.floor(number) then
            text = string.format("%d", number)
        else
            text = string.format("%.4g", number)
        end
        return (shown.Prefix or "") .. text, color
    end

    local function RefreshLines(now)
        -- Membership changes replace the entries table. Progress updates only mutate its values.
        local entries = trackers.Generators.Entries
        if entries ~= hud.GenEntries then
            local sorted = {}
            for address in pairs(entries) do sorted[#sorted + 1] = address end
            table.sort(sorted)
            hud.GenEntries, hud.GenAddresses = entries, sorted
        end
        local addresses = hud.GenAddresses
        local doneCount = 0
        local out = {}
        for idx = 1, #addresses do
            local entry = entries[addresses[idx]]
            local state = entry.State
            if state == "Done" then doneCount += 1 end
            local color = if state == "Done" then style.Done elseif state == "Falling" then style.Failing elseif state == "Rising" then style.Working else style.Idle
            local frac = if state == "Done" then 1 else math.clamp((entry.Pct or 0) * 0.01, 0, 1)
            local pctText = if entry.Text ~= "" then entry.Text else "?"
            local etaText
            if state == "Rising" and entry.EtaEnd then
                local s = math.max(1, math.ceil(entry.EtaEnd - now))
                etaText = if s >= 60 then string.format("%dm%02ds", math.floor(s / 60), s % 60) else (tostring(s) .. "s")
            end
            local valStr = if etaText then (etaText .. " " .. pctText) else pctText
            out[idx + 1] = {
                Text = "G" .. tostring(idx),
                Value = valStr,
                ValWidth = TextWidth(valStr),
                Color = style.Muted,
                ValueColor = color,
                Progress = frac,
                BarColor = color,
                GenRow = true,
                State = state,
                Repairers = entry.Repairers or 0,
            }
        end
        local genHdrVal = string.format("%d / %d", doneCount, #addresses)
        out[1] = {Text = "Generators", Value = genHdrVal, ValWidth = TextWidth(genHdrVal), Color = style.Heading, ValueColor = style.Muted}
        if #addresses == 0 then out[#out + 1] = {Text = "No generators found", Color = style.Muted} end
        out[#out + 1] = {Gap = true}
        local giftCount = world.GiftCount or 0
        local giftVal = tostring(giftCount)
        out[#out + 1] = {
            Text = "Gifts left",
            Value = giftVal,
            ValWidth = TextWidth(giftVal),
            Color = style.TextColor,
            ValueColor = if giftCount > 0 then giftColor else style.Done,
        }
        local vaultText = vault.Status()
        local vaultColor = if vaultText == "ON" then style.Done else style.Muted
        out[#out + 1] = {
            Text = "Always vault",
            Value = vaultText,
            ValWidth = TextWidth(vaultText),
            Color = style.TextColor,
            ValueColor = vaultColor,
        }
        out[#out + 1] = {Gap = true}
        local kType = if world.KillerType ~= "" then world.KillerType else nil
        out[#out + 1] = {Text = "Killer", Value = kType, ValWidth = kType and TextWidth(kType) or 0, Color = style.Heading, ValueColor = style.Muted}
        if not world.KillerCharacter then
            out[#out + 1] = {Text = "No killer found", Color = style.Muted}
        else
            for i = 1, #hud.Shown do
                local shown = hud.Shown[i]
                local valText, valColor = FormatValue(shown, hud.Values[shown.Attribute])
                out[#out + 1] = {Text = shown.Name, Value = valText, ValWidth = TextWidth(valText), Color = style.TextColor, ValueColor = valColor}
            end
            out[#out + 1] = {Gap = true}
            out[#out + 1] = {Text = "Perks", Color = style.Heading}
            for i = 1, #hud.Perks do out[#out + 1] = {Text = "- " .. hud.Perks[i], Color = style.Muted} end
            if #hud.Perks == 0 then out[#out + 1] = {Text = "No perks detected", Color = style.Muted} end
        end
        hud.Lines = out
        hud.Dirty = true
    end

    local function ReadNextAttribute()
        local killer = world.KillerCharacter
        local killerAddr = world.KillerAddr
        if killerAddr ~= hud.KillerAddr or world.KillerType ~= hud.KillerType then
            hud.KillerAddr, hud.KillerType, hud.Values, hud.Misses, hud.ReadIndex = killerAddr, world.KillerType, {}, {}, 0
            local shownList = {}
            for _, shown in style.KillerAttributes[world.KillerType] or {} do shownList[#shownList + 1] = shown end
            hud.Shown = shownList
        end
        if not killer or #hud.Shown == 0 then return end
        hud.ReadIndex = hud.ReadIndex % #hud.Shown + 1
        local shown = hud.Shown[hud.ReadIndex]
        local attr = shown.Attribute
        local misses = hud.Misses and hud.Misses[attr] or 0
        if misses >= 2 and (misses % 4) ~= 0 then
            hud.Misses[attr] = misses + 1
            return
        end
        local val = ReadAttribute(killer, attr)
        hud.Values[attr] = val
        if hud.Misses then
            hud.Misses[attr] = if val == nil then (misses + 1) else 0
        end
    end

    local function HandleMouse()
        local down = ismouse1pressed() == true
        -- Only a new click or a drag needs cursor coordinates.
        if not hud.Drag then
            if not down then hud.WasDown = false; return end
            if hud.WasDown then return end
        end
        local mouse = hud.Mouse
        if not mouse then
            mouse = LocalPlayer:GetMouse()
            hud.Mouse = mouse
        end
        local x, y = mouse.X, mouse.Y
        if down and not hud.WasDown then
            local height = hud.Height
            if x >= hud.X + hud.Width - style.GripSize - 2 and x <= hud.X + hud.Width and y >= hud.Y + height - style.GripSize - 2 and y <= hud.Y + height then
                hud.Drag, hud.OffsetX = "Resize", hud.X + hud.Width - x
            elseif x >= hud.X and x <= hud.X + hud.Width and y >= hud.Y and y <= hud.Y + style.TitleHeight then
                hud.Drag, hud.OffsetX, hud.OffsetY = "Move", hud.X - x, hud.Y - y
            end
        elseif not down and hud.Drag then
            hud.Drag = nil
            pcall(writefile, style.File, string.format("%d %d %d", math.floor(hud.X), math.floor(hud.Y), math.floor(hud.Width)))
        end
        hud.WasDown = down
        if hud.Drag == "Move" then
            local nx, ny = x + hud.OffsetX, y + hud.OffsetY
            if nx ~= hud.X or ny ~= hud.Y then hud.X, hud.Y, hud.Dirty = nx, ny, true end
        elseif hud.Drag == "Resize" then
            local nw = math.max(x + hud.OffsetX - hud.X, style.MinWidth)
            if nw ~= hud.Width then hud.Width, hud.Dirty = nw, true end
        end
    end

    local function ReadPerks(now)
        local killer = world.KillerCharacter
        local killerAddr = world.KillerAddr
        if killerAddr ~= hud.PerkKillerAddr then
            hud.PerkKillerAddr, hud.Perks, hud.NextPerks = killerAddr, {}, 0
        end
        if killer and now >= hud.NextPerks then
            hud.NextPerks = now + 5
            local perks = {}
            for _, child in killer:GetChildren() do
                if child.ClassName == "Script" then
                    local name = string.match(child.Name, "^(.-)%s+%d+$")
                    if name and name ~= "" then perks[#perks + 1] = child.Name end
                end
            end
            table.sort(perks)
            hud.Perks = perks
        end
    end

    UpdateInfoHud = function(now)
        ReadPerks(now)
        if now >= hud.NextRead then
            hud.NextRead = now + 0.25
            ReadNextAttribute()
        end
        if now >= hud.NextKiller then
            hud.NextKiller = NextSlot(now, 0.42)
            RefreshLines(now)
        end
    end

    RenderInfoHud = function(visible)
        if not visible then
            if not hud.Visible then return end
            hud.Visible = false
            hud.GenEntries, hud.GenAddresses = nil, nil
            hud.Drag = nil
            if hud.Created then
                for i = 1, #parts do Show(parts[i], false) end
                for i = 1, #rows do
                    Show(rows[i], false)
                    Show(vals[i], false)
                    Show(barsBg[i], false)
                    Show(barsFill[i], false)
                end
                for i = 1, #dividers do Show(dividers[i], false) end
                for i = 1, #arrowLines do
                    Show(arrowLines[i].Left, false)
                    Show(arrowLines[i].Right, false)
                end
            end
            return
        end
        EnsureHudDrawings()
        HandleMouse()
        if not hud.Visible then
            hud.Visible = true
            hud.Dirty = true
        end
        if not hud.Dirty then return end
        hud.Dirty = false

        local lineCount, gaps = 0, 0
        local linesList = hud.Lines
        for i = 1, #linesList do
            if linesList[i].Gap then gaps += 1 else lineCount += 1 end
        end
        lineCount = math.min(lineCount, style.MaxLines)
        GrowRows(lineCount, gaps)
        local height = style.TitleHeight + 8 + lineCount * style.LineHeight + gaps * 10 + style.Padding
        hud.Height = height
        local hx, hy, hw = hud.X, hud.Y, hud.Width
        Place(background, "Position", hx, hy)
        Place(background, "Size", hw, height)
        Place(border, "Position", hx, hy)
        Place(border, "Size", hw, height)
        Place(bar, "Position", hx, hy)
        Place(bar, "Size", hw, style.TitleHeight)
        Place(headerLine, "Position", hx + 1, hy + style.TitleHeight)
        Place(headerLine, "Size", hw - 2, 1)
        Place(title, "Position", hx + style.Padding, hy + 7)
        Place(grip1, "Position", hx + hw - 6, hy + height - 6)
        Place(grip2, "Position", hx + hw - 10, hy + height - 6)
        Place(grip3, "Position", hx + hw - 6, hy + height - 10)
        for i = 1, #parts do Show(parts[i], true) end

        local innerW = hw - style.Padding * 2
        local maxChars = math.max(math.floor(innerW / style.CharWidth), 6)
        local y = hy + style.TitleHeight + 8
        local used, divUsed, arrowUsed = 0, 0, 0
        for i = 1, #linesList do
            local line = linesList[i]
            if line.Gap then
                if divUsed < style.MaxLines then
                    divUsed += 1
                    local d = dividers[divUsed]
                    Place(d, "Position", hx + style.Padding, y + 4)
                    Place(d, "Size", innerW, 1)
                    Show(d, true)
                end
                y += 10
            elseif used < style.MaxLines then
                used += 1
                local row, val, bg, fill = rows[used], vals[used], barsBg[used], barsFill[used]
                local text = line.Text
                local valText = line.Value
                if line.GenRow then
                    local vw = line.ValWidth or 0
                    if valText then
                        Set(val, "Text", valText)
                        Set(val, "Color", line.ValueColor or style.TextColor)
                        Place(val, "Position", hx + hw - style.Padding - vw, y)
                        Show(val, true)
                    else
                        Show(val, false)
                    end
                    local arrowsW = 0
                    if line.State == "Rising" then
                        local count = math.clamp(line.Repairers or 1, 1, 3)
                        arrowsW = count * 8 + 4
                        local startX = hx + hw - style.Padding - vw - arrowsW + 2
                        for k = 1, count do
                            if arrowUsed < MAX_ARROWS then
                                arrowUsed += 1
                                local al = GetArrow(arrowUsed)
                                local ax, ay = startX + (k - 1) * 8, y + 6
                                Place(al.Left, "From", ax, ay + 4)
                                Place(al.Left, "To", ax + 3, ay)
                                Set(al.Left, "Color", style.Working)
                                Show(al.Left, true)
                                Place(al.Right, "From", ax + 3, ay)
                                Place(al.Right, "To", ax + 6, ay + 4)
                                Set(al.Right, "Color", style.Working)
                                Show(al.Right, true)
                            end
                        end
                    elseif line.State == "Falling" then
                        arrowsW = 12
                        local ax, ay = hx + hw - style.Padding - vw - arrowsW + 2, y + 6
                        if arrowUsed < MAX_ARROWS then
                            arrowUsed += 1
                            local al = GetArrow(arrowUsed)
                            Place(al.Left, "From", ax, ay)
                            Place(al.Left, "To", ax + 3, ay + 4)
                            Set(al.Left, "Color", style.Failing)
                            Show(al.Left, true)
                            Place(al.Right, "From", ax + 3, ay + 4)
                            Place(al.Right, "To", ax + 6, ay)
                            Set(al.Right, "Color", style.Failing)
                            Show(al.Right, true)
                        end
                    end
                    local barX = hx + style.Padding + 24
                    local barW = math.max(36, innerW - 24 - vw - arrowsW - 6)
                    local barY = y + 6
                    Place(bg, "Position", barX, barY)
                    Place(bg, "Size", barW, 5)
                    Show(bg, true)
                    local fillW = math.floor(barW * line.Progress + 0.5)
                    if fillW > 0 then
                        Place(fill, "Position", barX, barY)
                        Place(fill, "Size", fillW, 5)
                        Set(fill, "Color", line.BarColor or style.Done)
                        Show(fill, true)
                    else
                        Show(fill, false)
                    end
                elseif valText then
                    local vw = line.ValWidth or 0
                    Set(val, "Text", valText)
                    Set(val, "Color", line.ValueColor or style.TextColor)
                    Place(val, "Position", hx + hw - style.Padding - vw, y)
                    Show(val, true)
                    Show(bg, false)
                    Show(fill, false)
                    local labelMax = math.max(math.floor((innerW - vw - 10) / style.CharWidth), 4)
                    if #text > labelMax then text = string.sub(text, 1, labelMax - 2) .. ".." end
                else
                    Show(val, false)
                    Show(bg, false)
                    Show(fill, false)
                    if #text > maxChars then text = string.sub(text, 1, maxChars - 2) .. ".." end
                end
                Place(row, "Position", hx + style.Padding, y)
                Set(row, "Text", text)
                Set(row, "Color", line.Color)
                Show(row, true)
                y += style.LineHeight
            end
        end
        for i = used + 1, #rows do
            Show(rows[i], false)
            Show(vals[i], false)
            Show(barsBg[i], false)
            Show(barsFill[i], false)
        end
        for i = divUsed + 1, #dividers do Show(dividers[i], false) end
        for i = arrowUsed + 1, #arrowLines do
            Show(arrowLines[i].Left, false)
            Show(arrowLines[i].Right, false)
        end
    end
end

-- Gift ESP (dirty-checked boxes/arrows, zero per-frame closures)
local UpdateGifts, RenderGifts
do
    local gifts, marks, modelCache = {}, {}, {}
    local nextScan = 0
    local giftMaxDistanceSq = 1000 * 1000
    local bgColor = Color3.fromRGB(15, 15, 18)
    local giftMovingColor = Color3.fromRGB(255, 70, 70)
    local giftFolder
    local giftFolderCheckedAt = 0
    local lastUsed = 0

    local function IsGift(name)
        name = string.lower(name)
        return string.find(name, "gift", 1, true) and not string.find(name, "fake", 1, true) and not string.find(name, "emote", 1, true)
    end

    local function GiftInfo(model, addr, seenModels)
        seenModels[addr] = true
        local cached = modelCache[addr]
        if cached and cached.Part then
            local ok, pos = pcall(ReadPartPos, cached.Part)
            if ok and pos then
                return cached.Part, pos, cached.HalfH
            end
        end
        local handle = model:FindFirstChild("GiftHandle")
        local fallback
        local halfH = 0.78
        for _, child in model:GetChildren() do
            local class = child.ClassName
            if class == "MeshPart" then
                if not fallback then fallback = child end
                local size = child.Size
                if size then halfH = math.max(halfH, size.Y * 0.5 + 0.14) end
            elseif not fallback and (class == "Part" or class == "UnionOperation") then
                fallback = child
            end
        end
        local part = handle or fallback
        if part then
            modelCache[addr] = {Part = part, HalfH = halfH}
        end
        return part, part and part.Position, halfH
    end

    local function FindGiftFolder(map)
        local christmas = map and map:FindFirstChild("Christmas")
        if not christmas then return nil end
        for _, child in christmas:GetChildren() do
            if child.ClassName == "Folder" and IsGift(child.Name) then return child end
        end
        return nil
    end

    local function AddGift(found, address, part, position, ox, oy, oz, halfH, carried, now)
        if not position then return end
        local px, py, pz = position.X, position.Y, position.Z
        if ox then
            local dx, dy, dz = px - ox, py - oy, pz - oz
            if dx * dx + dy * dy + dz * dz > giftMaxDistanceSq then return end
        end
        local prev = gifts[address]
        local movingUntil = prev and prev.MovingUntil or 0
        local hh = halfH or 0.78
        local topVec, botVec
        if prev then
            local mx, my, mz = px - prev.X, py - prev.Y, pz - prev.Z
            if mx * mx + my * my + mz * mz > 0.0144 then
                movingUntil = now + 0.6
            elseif mx == 0 and my == 0 and mz == 0 and prev.HalfH == hh then
                topVec, botVec = prev.TopVec, prev.BotVec
            end
        end
        found[address] = {
            Part = part,
            X = px, Y = py, Z = pz,
            HalfH = hh,
            TopVec = topVec or Vector3.new(px, py + hh, pz),
            BotVec = botVec or Vector3.new(px, py - hh, pz),
            Carried = carried == true,
            MovingUntil = movingUntil,
        }
    end

    local giftList = {}
    UpdateGifts = function(map, now)
        if now < nextScan then return end
        nextScan = if bGiftESP then NextSlot(now, 0.33) else (now + 1.5)
        local origin = world.LocalRoot and world.LocalRoot.Position
        if not origin then
            local cam = world.GetCamera(now)
            local cf = cam and cam.CFrame
            origin = cf and cf.Position
        end
        local ox, oy, oz
        if origin then ox, oy, oz = origin.X, origin.Y, origin.Z end
        if now - giftFolderCheckedAt > 2.0 then
            giftFolderCheckedAt = now
            giftFolder = FindGiftFolder(map)
        end
        local found, list, seenModels = {}, {}, {}
        if giftFolder then
            local kids = giftFolder:GetChildren()
            for i = 1, #kids do
                local child = kids[i]
                local addr = child.Address
                if Valid(addr) and (modelCache[addr] or (child.ClassName == "Model" and IsGift(child.Name))) then
                    local part, position, halfH = GiftInfo(child, addr, seenModels)
                    AddGift(found, addr, part, position, ox, oy, oz, halfH, false, now)
                end
            end
        end
        local plist = world.PlayerList
        for p = 1, #plist do
            local character = plist[p].Character
            if character then
                local kids = character:GetChildren()
                for i = 1, #kids do
                    local child = kids[i]
                    local addr = child.Address
                    if Valid(addr) then
                        local cached = modelCache[addr]
                        if cached then
                            local part, position, halfH = GiftInfo(child, addr, seenModels)
                            AddGift(found, addr, part, position, ox, oy, oz, halfH, true, now)
                        else
                            local class = child.ClassName
                            if class == "Model" and IsGift(child.Name) then
                                local part, position, halfH = GiftInfo(child, addr, seenModels)
                                AddGift(found, addr, part, position, ox, oy, oz, halfH, true, now)
                            elseif class == "Tool" and IsGift(child.Name) then
                                local handle = child:FindFirstChild("Handle")
                                if handle then
                                    seenModels[addr] = true
                                    modelCache[addr] = {Part = handle, HalfH = 0.78}
                                end
                                AddGift(found, addr, handle, handle and handle.Position, ox, oy, oz, 0.78, true, now)
                            end
                        end
                    end
                end
            end
        end
        for addr in pairs(modelCache) do
            if not seenModels[addr] then modelCache[addr] = nil end
        end
        for _, g in pairs(found) do list[#list + 1] = g end
        gifts, giftList = found, list
        local count = #list
        world.GiftCount = count
        if not bGiftESP then return end
        while #marks < count do
            local outline = Drawing.new("Square")
            outline.Thickness = 1
            outline.Filled = false
            outline.Transparency = 0.35
            outline.ZIndex = 10
            outline.Visible = false
            local corners = {}
            for c = 1, 8 do
                local line = Drawing.new("Line")
                line.Thickness = 1.6
                line.Transparency = 0.95
                line.ZIndex = 11
                line.Visible = false
                corners[c] = line
                allDrawings[#allDrawings + 1] = line
            end
            local arrowBg = Drawing.new("Triangle")
            arrowBg.Filled = true
            arrowBg.Color = bgColor
            arrowBg.Transparency = 0.85
            arrowBg.ZIndex = 12
            arrowBg.Visible = false
            local arrow = Drawing.new("Triangle")
            arrow.Filled = true
            arrow.Transparency = 1
            arrow.ZIndex = 13
            arrow.Visible = false
            local label = Drawing.new("Text")
            label.Text = ""
            label.Size = 12
            label.Center = true
            label.Outline = true
            if textFont then label.Font = textFont end
            label.ZIndex = 14
            label.Visible = false
            allDrawings[#allDrawings + 1] = outline
            allDrawings[#allDrawings + 1] = arrowBg
            allDrawings[#allDrawings + 1] = arrow
            allDrawings[#allDrawings + 1] = label
            marks[#marks + 1] = {
                Outline = outline, Corners = corners, ArrowBg = arrowBg, Arrow = arrow, Label = label,
                BoxVisible = false, DotVisible = false, LabelVisible = false,
            }
        end
    end

    local function SetCorner(corners, index, x1, y1, x2, y2)
        local line = corners[index]
        line.From = Vector2.new(x1, y1)
        line.To = Vector2.new(x2, y2)
    end

    local function SetBoxVisible(entry, show)
        if entry.BoxVisible == show then return end
        entry.BoxVisible = show
        entry.Outline.Visible = show
        local c = entry.Corners
        for i = 1, 8 do c[i].Visible = show end
    end

    local function SetDotVisible(entry, show)
        if entry.DotVisible == show then return end
        entry.DotVisible = show
        entry.ArrowBg.Visible = show
        entry.Arrow.Visible = show
    end

    local function SetLabelVisible(entry, show)
        if entry.LabelVisible == show then return end
        entry.LabelVisible = show
        entry.Label.Visible = show
    end

    RenderGifts = function(visible, now)
        if not visible then
            if lastUsed == 0 then return end
            for i = 1, lastUsed do
                local entry = marks[i]
                SetBoxVisible(entry, false)
                SetDotVisible(entry, false)
                SetLabelVisible(entry, false)
            end
            lastUsed = 0
            return
        end
        local used = 0
        local centerX, centerY = frame.HalfWidth, frame.HalfHeight
        local radiusX, radiusY = math.max(40, centerX - 32), math.max(40, centerY - 32)
        local fpx, fpy, fpz = frame.PX, frame.PY, frame.PZ
        for g = 1, #giftList do
            local gift = giftList[g]
            local isMoving = gift.Carried or now <= (gift.MovingUntil or 0)
            if isMoving and gift.Part then
                local ok, pos = pcall(ReadPartPos, gift.Part)
                if ok and pos and math.abs(pos.X) < 1e6 and math.abs(pos.Y) < 1e6 and math.abs(pos.Z) < 1e6 then
                    local mx, my, mz = pos.X - gift.X, pos.Y - gift.Y, pos.Z - gift.Z
                    local movedSq = mx * mx + my * my + mz * mz
                    if movedSq > 0.0001 then
                        if movedSq > 0.005 then gift.MovingUntil = now + 0.6 end
                        gift.X, gift.Y, gift.Z = pos.X, pos.Y, pos.Z
                        gift.TopVec = Vector3.new(pos.X, pos.Y + gift.HalfH, pos.Z)
                        gift.BotVec = Vector3.new(pos.X, pos.Y - gift.HalfH, pos.Z)
                    end
                end
            end
            local dx, dy, dz = gift.X - fpx, gift.Y - fpy, gift.Z - fpz
            local distSq = dx * dx + dy * dy + dz * dz
            if distSq <= giftMaxDistanceSq then
                local entry = marks[used + 1]
                if not entry then break end
                used += 1
                local dist = math.floor(math.sqrt(distSq) + 0.5)
                local color = if isMoving then giftMovingColor else giftColor
                if entry.Color ~= color then
                    entry.Color = color
                    entry.Outline.Color = color
                    local c = entry.Corners
                    for i = 1, 8 do c[i].Color = color end
                    entry.Arrow.Color = color
                    entry.Label.Color = color
                end
                if entry.Dist ~= dist then
                    entry.Dist = dist
                    entry.Label.Text = "Gift " .. tostring(dist) .. "m"
                end
                local tx, ty = ProjectVec(gift.TopVec, gift.X, gift.Y + gift.HalfH, gift.Z)
                local bx2, by2 = ProjectVec(gift.BotVec, gift.X, gift.Y - gift.HalfH, gift.Z)
                if tx and bx2 and tx >= -80 and tx <= frame.Width + 80 and by2 >= -80 and ty <= frame.Height + 80 then
                    local cx = (tx + bx2) * 0.5
                    local height = math.max(14, by2 - ty)
                    local width = math.max(18, height * 0.64)
                    local left = cx - width * 0.5
                    local topY = ty
                    if not entry.BoxVisible or not entry.BL or math.abs(entry.BL - left) > 0.01 or math.abs(entry.BT - topY) > 0.01 or math.abs(entry.BW - width) > 0.01 or math.abs(entry.BH - height) > 0.01 then
                        entry.BL, entry.BT, entry.BW, entry.BH = left, topY, width, height
                        local right, bottomY = left + width, topY + height
                        local arm = math.clamp(math.min(width, height) * 0.26, 5, 18)
                        entry.Outline.Position = Vector2.new(left, topY)
                        entry.Outline.Size = Vector2.new(width, height)
                        local c = entry.Corners
                        SetCorner(c, 1, left, topY + arm, left, topY)
                        SetCorner(c, 2, left, topY, left + arm, topY)
                        SetCorner(c, 3, right - arm, topY, right, topY)
                        SetCorner(c, 4, right, topY, right, topY + arm)
                        SetCorner(c, 5, left, bottomY - arm, left, bottomY)
                        SetCorner(c, 6, left, bottomY, left + arm, bottomY)
                        SetCorner(c, 7, right - arm, bottomY, right, bottomY)
                        SetCorner(c, 8, right, bottomY, right, bottomY - arm)
                        entry.Label.Position = Vector2.new(cx, topY - 16)
                    end
                    SetBoxVisible(entry, true)
                    SetDotVisible(entry, false)
                    SetLabelVisible(entry, true)
                elseif bGiftArrows then
                    SetBoxVisible(entry, false)
                    local sx = dx * frame.RX + dy * frame.RY + dz * frame.RZ
                    local sy = -(dx * frame.UX + dy * frame.UY + dz * frame.UZ)
                    if math.abs(sx) < 0.001 and math.abs(sy) < 0.001 then sy = 1 end
                    local scale = math.min(radiusX / math.max(math.abs(sx), 0.001), radiusY / math.max(math.abs(sy), 0.001))
                    local edgeX = centerX + sx * scale
                    local edgeY = centerY + sy * scale
                    local len = math.sqrt(sx * sx + sy * sy)
                    local ux, uy = sx / len, sy / len
                    local tipX, tipY = edgeX + ux * 11, edgeY + uy * 11
                    if not entry.DotVisible or not entry.AX or math.abs(entry.AX - tipX) > 0.02 or math.abs(entry.AY - tipY) > 0.02 then
                        entry.AX, entry.AY = tipX, tipY
                        local px, py = -uy, ux
                        local baseX, baseY = edgeX - ux * 6, edgeY - uy * 6
                        entry.ArrowBg.PointA = Vector2.new(tipX + ux * 2, tipY + uy * 2)
                        entry.ArrowBg.PointB = Vector2.new(baseX - ux * 1.5 + px * 9, baseY - uy * 1.5 + py * 9)
                        entry.ArrowBg.PointC = Vector2.new(baseX - ux * 1.5 - px * 9, baseY - uy * 1.5 - py * 9)
                        entry.Arrow.PointA = Vector2.new(tipX, tipY)
                        entry.Arrow.PointB = Vector2.new(baseX + px * 7, baseY + py * 7)
                        entry.Arrow.PointC = Vector2.new(baseX - px * 7, baseY - py * 7)
                        entry.Label.Position = Vector2.new(edgeX - ux * 26, edgeY - uy * 26 - 6)
                    end
                    SetDotVisible(entry, true)
                    SetLabelVisible(entry, true)
                else
                    SetBoxVisible(entry, false)
                    SetDotVisible(entry, false)
                    SetLabelVisible(entry, false)
                end
            end
        end
        for index = used + 1, lastUsed do
            local entry = marks[index]
            SetBoxVisible(entry, false)
            SetDotVisible(entry, false)
            SetLabelVisible(entry, false)
        end
        lastUsed = used
    end
end

-- Hide flashlight blind
world.Blind = {NextLookup = 0, NextStep = 0, Hidden = false, OverlayHidden = false, Enabled = false, Effects = {}, EffectHidden = {false, false}}
do
    local blind = world.Blind
    local postEffectEnabledOffset = 0xF0
    local cachedGui, cachedGuiAddr

    function blind.Restore()
        local sameServer = guard.SameServer()
        if sameServer then
            if blind.Hidden and blind.Address and Valid(blind.Address) then
                memory_write("byte", blind.Address + visibleOffset, 1)
            end
            if blind.OverlayHidden and blind.OverlayAddress and Valid(blind.OverlayAddress) then
                memory_write("byte", blind.OverlayAddress + visibleOffset, 1)
            end
            for i = 1, 2 do
                local addr = blind.Effects[i]
                if blind.EffectHidden[i] and addr and Valid(addr) then
                    memory_write("byte", addr + postEffectEnabledOffset, 1)
                end
            end
        end
        blind.Hidden = false
        blind.OverlayHidden = false
        blind.EffectHidden[1], blind.EffectHidden[2] = false, false
        table.clear(blind.Effects)
    end
    _G.MatchaVDBlindRestore = blind.Restore

    local function Lookup(now)
        blind.NextLookup = now + 1.0
        if not cachedGui or not Valid(cachedGuiAddr) or cachedGui.Address ~= cachedGuiAddr then
            cachedGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
            cachedGuiAddr = cachedGui and cachedGui.Address
        end
        local hud = cachedGui and cachedGui:FindFirstChild("Slasher")
        local container = hud and hud:FindFirstChild("Blind")
        local overlay = container and container:FindFirstChild("Overlay")
        local address = container and container.Address
        if address ~= blind.Address then blind.Address, blind.Hidden = address, false end
        local overlayAddr = overlay and overlay.Address
        if overlayAddr ~= blind.OverlayAddress then blind.OverlayAddress, blind.OverlayHidden = overlayAddr, false end
        local cam = world.GetCamera(now)
        if cam then
            local e1 = cam:FindFirstChild("FlashBlindBlur")
            local e2 = cam:FindFirstChild("FlashBlindColor")
            local a1, a2 = e1 and e1.Address or nil, e2 and e2.Address or nil
            if a1 ~= blind.Effects[1] then blind.Effects[1], blind.EffectHidden[1] = a1, false end
            if a2 ~= blind.Effects[2] then blind.Effects[2], blind.EffectHidden[2] = a2, false end
        end
    end

    function blind.Step(now)
        if not blind.Enabled then
            if blind.Hidden or blind.OverlayHidden or blind.EffectHidden[1] or blind.EffectHidden[2] or blind.Effects[1] or blind.Effects[2] then
                blind.Restore()
            end
            return
        end
        if now < blind.NextStep then return end
        blind.NextStep = now + 0.033
        if now >= blind.NextLookup then Lookup(now) end
        if blind.Address and memory_read("byte", blind.Address + visibleOffset) == 1 then
            memory_write("byte", blind.Address + visibleOffset, 0)
            blind.Hidden = true
        end
        if blind.OverlayAddress and memory_read("byte", blind.OverlayAddress + visibleOffset) == 1 then
            memory_write("byte", blind.OverlayAddress + visibleOffset, 0)
            blind.OverlayHidden = true
        end
        for i = 1, 2 do
            local addr = blind.Effects[i]
            if addr and Valid(addr) and memory_read("byte", addr + postEffectEnabledOffset) == 1 then
                memory_write("byte", addr + postEffectEnabledOffset, 0)
                blind.EffectHidden[i] = true
            end
        end
    end
end

-- Master render loop (early-exit when idle, O(delta) drawing hide)
local hadAnyVisuals = false
local function Render()
    local now = tick()
    world.Blind.Step(now)

    local scanning = vault.Scanning
    local giftActive = not scanning and bGiftESP and world.GiftCount > 0
    local hudActive = not scanning and bInfoHud
    local daggerActive = not scanning and WantDaggerWork()
    local etaActive = not scanning and bGenRepairEta and world.HasRisingGen
    local mapEntActive = not scanning and HasMapEntities()
    local any3D = not scanning and (
        (bPalletESP and #trackers.Pallets.List > 0)
        or (bWindowESP and #windowList > 0)
        or (bGeneratorESP and #trackers.Generators.List > 0)
        or etaActive or mapEntActive or daggerActive or giftActive
    )

    -- On the first empty frame the regular pool cleanup hides all previous drawings.
    if not any3D and not hudActive and not hadAnyVisuals then return end
    hadAnyVisuals = any3D or hudActive

    usedLines, usedTexts, usedTriangles = 0, 0, 0
    if any3D then
        UpdateCamera(now)
        if frame.Ready then
            if bPalletESP then
                local plist = trackers.Pallets.List
                for i = 1, #plist do
                    local entry = plist[i]
                    if not entry.Hidden then Highlight(entry.Pose, palletColor, false) end
                end
            end
            if bWindowESP then
                for i = 1, #windowList do
                    Highlight(windowList[i], windowColor, false)
                end
            end
            if bGeneratorESP then
                local glist = trackers.Generators.List
                for i = 1, #glist do
                    local entry = glist[i]
                    local color = GeneratorColor(entry)
                    Highlight(entry.Pose, color, true)
                    if entry.Text ~= "" then
                        local sp, vis = WorldToScreen(entry.Pose.CenterVec)
                        if vis then
                            DrawText(sp.X, sp.Y, entry.Text, color)
                        end
                    end
                end
            end
            if etaActive and world.LocalRoot then
                local lp = world.LocalRoot.Position
                if lp then
                    local lpx, lpy, lpz = lp.X, lp.Y, lp.Z
                    local best, bestDistSq = nil, 81
                    local glist = trackers.Generators.List
                    for i = 1, #glist do
                        local entry = glist[i]
                        if not entry.Completed and entry.State == "Rising" and entry.Pose then
                            local dx, dy, dz = entry.Pose.CX - lpx, entry.Pose.CY - lpy, entry.Pose.CZ - lpz
                            local d2 = dx * dx + dy * dy + dz * dz
                            if d2 <= bestDistSq then best, bestDistSq = entry, d2 end
                        end
                    end
                    if best then
                        local seconds = best.EtaEnd and math.max(1, math.ceil(best.EtaEnd - now))
                        if not best.TimerLabel or best.TimerSeconds ~= seconds or best.TimerText ~= best.Text then
                            local progress = best.Text ~= "" and best.Text or "?"
                            if seconds then
                                local etaStr = if seconds >= 60 then string.format("%dm%02ds", math.floor(seconds / 60), seconds % 60) else (tostring(seconds) .. "s")
                                best.TimerLabel = string.format("Repair: %s (%s)", etaStr, progress)
                            else
                                best.TimerLabel = string.format("Repairing (%s)", progress)
                            end
                            best.TimerSeconds, best.TimerText = seconds, best.Text
                        end
                        DrawText(frame.HalfWidth, frame.HalfHeight + 55, best.TimerLabel, repairingColor)
                    end
                end
            end
            if mapEntActive then RenderMapEntities() end
            if daggerActive then RenderDaggerTrajectory(now) end
        end
    end

    RenderGifts(giftActive and frame.Ready, now)
    RenderInfoHud(hudActive)

    for index = usedTriangles + 1, prevUsedTriangles do
        local e = triangles[index]
        if e.Visible then e.Visible = false; e.Object.Visible = false end
    end
    for index = usedLines + 1, prevUsedLines do
        local e = lines[index]
        if e.Visible then e.Visible = false; e.Object.Visible = false end
    end
    for index = usedTexts + 1, prevUsedTexts do
        local e = texts[index]
        if e.Visible then e.Visible = false; e.Object.Visible = false end
    end
    prevUsedTriangles, prevUsedLines, prevUsedTexts = usedTriangles, usedLines, usedTexts
end

-- Main collector loop (10 Hz, phase-staggered so collectors never spike on the same tick)
local SyncUI, PollSkillTimers
SpawnLoop("Main", function()
    local map, mapAddress
    local nextMapCheck = 0
    local nextTrackerStep = 0
    local mapWasEmpty = true

    ResetAllMapTrackers(0, true)
    local paused = false

    while Running() do
        if not isrbxactive() then
            paused = true
            task.wait(0.5)
        else
            local now = tick()
            if paused then
                paused = false
                nextMapCheck, world.NextRefresh, nextTrackerStep = 0, 0, 0
            end
            if now >= world.NextRefresh then
                world.NextRefresh = NextSlot(now, 0.0)
                if SyncUI then SyncUI() end
                RefreshWorld(now)
                now = tick()
            end
            if now >= nextMapCheck then
                nextMapCheck = now + 1.0
                map = workspace:FindFirstChild("Map")
                local address = map and map.Address
                local isEmpty = not map or (#map:GetChildren() == 0)
                world.MapAddress = address
                if address ~= mapAddress or (isEmpty and not mapWasEmpty) then
                    mapAddress = address
                    world.HasRisingGen = false
                    if ClearAnimCache then ClearAnimCache() end
                    ResetAllMapTrackers(now, true)
                elseif not isEmpty and mapWasEmpty then
                    ResetAllMapTrackers(now, false)
                end
                mapWasEmpty = isEmpty
            end
            if not mapWasEmpty and map then
                if now >= nextTrackerStep then
                    nextTrackerStep = now + (if bPalletESP then 0.125 else 0.25)
                    StepTrackersAndWindows(map, now)
                end
                if bGiftESP or bInfoHud then
                    UpdateGifts(map, tick())
                end
            elseif bGiftESP or bInfoHud then
                world.GiftCount = 0
            end
            if bInfoHud then
                UpdateInfoHud(tick())
            end
            task.wait(0.1)
        end
    end
end)

-- Auto Skill Check (Heartbeat ~60 Hz sampling + dual Heartbeat/RenderStepped timer dispatch)
do
    local version = tostring(getrbxversion())
    local saved = _G.MatchaVDSkillLayout
    local layout = saved and saved.Version == version and saved.Visible == visibleOffset and saved or nil
    if saved and not layout then _G.MatchaVDSkillLayout = nil end

    local visibleOffsetUsed = layout and layout.Visible
    local guiRotationOffset = layout and layout.Rotation
    local candidates = {
        {Visible = visibleOffset, Rotation = visibleOffset - 0x19, Rises = 0},
        {Visible = visibleOffset, Rotation = 0xD0, Rises = 0},
    }
    local cachedPlayerGui, cachedPlayerGuiAddr
    local cachedPromptGui, cachedPromptGuiAddr
    local check, line, goal, trapPerfect, trapGoal
    local movedDt, nextFind = 0, 0
    local pressed, lastNeedle, lastGoal, step, movedAt, seenNeedle = false, nil, 0, 0, 0, nil
    local scan, nextScan, scanStartedFor = nil, 0, nil
    local detectVisibleSince = nil
    local speedSamples, lastDir, lastStepAt, pendingDelay = {}, 0, 0, nil
    local fireAt, releaseAt = nil, nil
    local wasEnabled = false

    local function Angle(value) return value % 360 end

    local function DetectLayout(now)
        local anyVisible = false
        for i = 1, #candidates do
            local candidate = candidates[i]
            if memory_read("byte", check.Address + candidate.Visible) == 1 then
                anyVisible = true
                local needle = memory_read("float", line.Address + candidate.Rotation)
                local rise = candidate.Last and needle and Angle(needle - candidate.Last)
                if rise == 0 then
                    -- same frame read twice
                elseif rise and ((rise >= 0.2 and rise <= 100) or (rise >= 260 and rise <= 359.8)) then
                    candidate.Rises += 1
                else
                    candidate.Rises = 0
                end
                candidate.Last = needle
                if candidate.Rises >= 3 then
                    visibleOffsetUsed, guiRotationOffset = candidate.Visible, candidate.Rotation
                    _G.MatchaVDSkillLayout = {Version = version, Visible = visibleOffsetUsed, Rotation = guiRotationOffset}
                    lastNeedle = needle
                    detectVisibleSince = nil
                    return true
                end
            else
                candidate.Rises, candidate.Last = 0, nil
            end
        end
        if anyVisible then
            detectVisibleSince = detectVisibleSince or now
            if now - detectVisibleSince > 1.2 then
                return false
            end
            return true
        end
        detectVisibleSince = nil
        return false
    end

    local function Find()
        local oldCheck, oldLine, oldGoal = check, line, goal
        if not cachedPlayerGui or not Valid(cachedPlayerGuiAddr) or cachedPlayerGui.Address ~= cachedPlayerGuiAddr then
            cachedPlayerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
            cachedPlayerGuiAddr = cachedPlayerGui and cachedPlayerGui.Address
            cachedPromptGui, cachedPromptGuiAddr = nil, nil
        end
        if cachedPlayerGui and (not cachedPromptGui or not Valid(cachedPromptGuiAddr) or cachedPromptGui.Address ~= cachedPromptGuiAddr) then
            cachedPromptGui = cachedPlayerGui:FindFirstChild("SkillCheckPromptGui")
            cachedPromptGuiAddr = cachedPromptGui and cachedPromptGui.Address
        end
        check = cachedPromptGui and cachedPromptGui:FindFirstChild("Check")
        if not check and cachedPlayerGui then
            cachedPromptGui = cachedPlayerGui:FindFirstChild("SkillCheckPromptGui")
            cachedPromptGuiAddr = cachedPromptGui and cachedPromptGui.Address
            check = cachedPromptGui and cachedPromptGui:FindFirstChild("Check")
        end
        line = check and check:FindFirstChild("Line")
        goal = check and check:FindFirstChild("Goal")
        trapPerfect = check and check:FindFirstChild("TrapPerfect")
        trapGoal = check and check:FindFirstChild("TrapGoal")
        if (oldCheck and (not check or check.Address ~= oldCheck.Address))
            or (oldLine and (not line or line.Address ~= oldLine.Address))
            or (oldGoal and (not goal or goal.Address ~= oldGoal.Address)) then
            pressed, lastNeedle, lastGoal, step, movedAt, seenNeedle, pendingDelay = false, nil, 0, 0, 0, nil, nil
        end
    end

    local function Shown(object)
        if visibleOffsetUsed then return memory_read("byte", object.Address + visibleOffsetUsed) == 1 end
        return math.abs(memory_read("float", object.Address + guiRotationOffset) or 0) >= 1
    end

    local function ZoneStart()
        local goalRotation = memory_read("float", goal.Address + guiRotationOffset)
        if Shown(goal) or math.abs(goalRotation) >= 1 then return goalRotation end
        if trapPerfect and Shown(trapPerfect) then
            return memory_read("float", trapPerfect.Address + guiRotationOffset)
        end
        if trapGoal and Shown(trapGoal) then
            return memory_read("float", trapGoal.Address + guiRotationOffset)
        end
        return nil
    end

    local function ScanRotation()
        if scanStartedFor ~= line.Address then
            scan, scanStartedFor = {}, line.Address
            for offset = 0, 0x800, 4 do
                local l = memory_read("float", line.Address + offset)
                local g = memory_read("float", goal.Address + offset)
                if l and g and l == l and g == g and math.abs(l) <= 380 and math.abs(g) <= 380 then
                    scan[offset] = {Line = l, Goal = g, Hits = 0, Bad = 0, Min = l, Max = l}
                end
            end
            return false
        end
        for offset, data in pairs(scan) do
            local l = memory_read("float", line.Address + offset)
            local g = memory_read("float", goal.Address + offset)
            if not (l and g and l == l and g == g and math.abs(l) <= 380 and math.abs(g) <= 380) then
                scan[offset] = nil
            else
                local delta = Angle(l - data.Line + 180) - 180
                if math.abs(delta) > 0.001 and math.abs(delta) <= 100 then
                    if math.abs(g - data.Goal) < 0.05 then
                        data.Hits += 1
                        if l < data.Min then data.Min = l end
                        if l > data.Max then data.Max = l end
                    else
                        data.Bad += 1
                        if data.Bad >= 3 and data.Bad > data.Hits then scan[offset] = nil end
                    end
                end
                data.Line, data.Goal = l, g
                if scan[offset] and data.Hits >= 8 and data.Max - data.Min > 1.05 then
                    visibleOffsetUsed, guiRotationOffset = nil, offset
                    _G.MatchaVDSkillLayout = {Version = version, Rotation = offset}
                    lastNeedle, scan, scanStartedFor = nil, nil, nil
                    return true
                end
            end
        end
        return false
    end

    local function FireSpaceNow(now)
        pcall(setrobloxinput, true)
        keypress(0x20)
        releaseAt = now + 0.015
    end

    local function SchedulePress(now, finalDelay)
        if finalDelay <= 0 then
            FireSpaceNow(now)
        else
            fireAt = now + finalDelay
        end
    end

    PollSkillTimers = function(now)
        if not releaseAt and not fireAt then return end
        now = now or tick()
        if releaseAt and now >= releaseAt then
            releaseAt = nil
            keyrelease(0x20)
        end
        if fireAt and now >= fireAt then
            fireAt = nil
            if Running() and bAutoSkillCheck then
                FireSpaceNow(now)
            end
        end
    end

    connections[#connections + 1] = RunService.Heartbeat:Connect(function()
        local now = tick()
        PollSkillTimers(now)
        if not bAutoSkillCheck then
            if wasEnabled then
                wasEnabled = false
                check, line, goal, trapPerfect, trapGoal, nextFind = nil, nil, nil, nil, nil, 0
                pressed, lastNeedle, lastGoal, step, lastDir, pendingDelay = false, nil, 0, 0, 0, nil
                fireAt, detectVisibleSince = nil, nil
                table.clear(speedSamples)
            end
            return
        end
        wasEnabled = true
        if not Running() or not isrbxactive() then return end

        local dt = now - lastStepAt
        if lastNeedle == nil and not (check and line and goal) and dt < 0.2 then return end
        lastStepAt = now

        if now >= nextFind then
            nextFind = now + (if check and line and goal then 0.35 else 0.2)
            Find()
        end
        if check and line and goal and not guiRotationOffset then
            if DetectLayout(now) then return end
            if now >= nextScan then
                nextScan = now + 0.08
                ScanRotation()
            end
        elseif check and line and goal then
            local needle = memory_read("float", line.Address + guiRotationOffset)
            if needle ~= seenNeedle then
                movedDt = now - movedAt
                seenNeedle, movedAt = needle, now
            end
            local visibleNow
            if visibleOffsetUsed then
                visibleNow = memory_read("byte", check.Address + visibleOffsetUsed) == 1
            else
                visibleNow = needle ~= 0 and now - movedAt <= 0.35
            end
            if visibleOffsetUsed and visibleNow and needle ~= 0 and now - movedAt > 2.5 then
                _G.MatchaVDSkillLayout = nil
                visibleOffsetUsed, guiRotationOffset, detectVisibleSince = nil, nil, nil
                for i = 1, #candidates do candidates[i].Rises, candidates[i].Last = 0, nil end
                pressed, lastNeedle, step, lastDir, movedAt, seenNeedle, pendingDelay, fireAt = false, nil, 0, 0, now, nil, nil, nil
                table.clear(speedSamples)
            elseif visibleNow and now - movedAt <= 1.5 then
                local zone = ZoneStart()
                local delta = lastNeedle ~= nil and (Angle(needle - lastNeedle + 180) - 180) or 0
                if lastNeedle == nil or math.abs(delta) > 100 or (zone and math.abs(Angle(zone - lastGoal + 180) - 180) > 1) then
                    pressed, step, lastDir, pendingDelay, fireAt = false, 0, 0, nil, nil
                    table.clear(speedSamples)
                elseif delta ~= 0 then
                    step = delta
                    lastDir = if delta > 0 then 1 else -1
                    local frameDt = (dt > 0 and dt < 0.25) and dt or (movedDt > 0 and movedDt < 0.25 and movedDt) or (1 / 60)
                    speedSamples[#speedSamples + 1] = delta / frameDt
                    if #speedSamples > 5 then table.remove(speedSamples, 1) end
                end
                lastNeedle, lastGoal = needle, zone or lastGoal
                local avgSpeed = 0
                if #speedSamples >= 2 then
                    local sum = 0
                    for i = 1, #speedSamples do sum += speedSamples[i] end
                    avgSpeed = sum / #speedSamples
                end
                local diff = zone and Angle(needle - zone)
                if zone and not pressed then
                    if pendingDelay == nil then
                        pendingDelay = if bSkillRandomDelay then (math.random(15, 50) * 0.001) else bSkillFixedDelay
                    end
                    local effectiveSpeed = if avgSpeed ~= 0 then math.clamp(math.abs(avgSpeed), 200, 320) else 280
                    local delayLead = math.clamp(effectiveSpeed * pendingDelay, 0, 15)
                    if lastDir > 0 then
                        local lookahead = math.clamp(step * 0.5, 0, 4)
                        if (diff + lookahead + delayLead >= 109 and diff <= 116) or (diff >= 103 and diff <= 159) then
                            pressed = true
                            SchedulePress(now, pendingDelay)
                        end
                    elseif lastDir < 0 then
                        local lookahead = math.clamp(step * 0.5, -6, 0)
                        if (diff + lookahead - delayLead <= 109 and diff >= 102) or (diff >= 100 and diff <= 111) then
                            pressed = true
                            SchedulePress(now, pendingDelay)
                        end
                    end
                end
            else
                pressed, lastNeedle, step, lastDir = false, nil, 0, 0
                table.clear(speedSamples)
                if not visibleNow and visibleOffsetUsed then DetectLayout(now) end
            end
        end
    end)
end

-- Dagger Aim updater (Heartbeat-driven ~60 Hz only when Veil is present, zero overhead otherwise)
if activeAnimationsOffset and trackAnimationOffset and animationIdOffset then
    local lastDaggerStep = 0
    local daggerPaused = true
    local daggerInterval = 1 / 60
    connections[#connections + 1] = RunService.Heartbeat:Connect(function()
        if not WantDaggerWork() then
            daggerPaused = true
            return
        end
        if not Running() or not isrbxactive() then
            daggerPaused = true
            return
        end
        local now = tick()
        if now - lastDaggerStep < daggerInterval then return end
        lastDaggerStep = now
        local active = UpdateDaggerAim(now, daggerPaused)
        daggerPaused = false
        daggerInterval = if active then (1 / 60) else 0.08
    end)
end

-- Fast Vault (GC scanner, lazy popup drawing)
do
    local keys = {"DISTANCE", "REPEAT_DISTANCE", "DOT", "MIN_SPEED", "ARRIVE_GRACE", "SIDESTEP_TIME"}
    local gameDefaults = {DISTANCE = 3.5, REPEAT_DISTANCE = 4, DOT = 0.7071067811865476, MIN_SPEED = 12.5, ARRIVE_GRACE = 0.12, SIDESTEP_TIME = 0.25}
    local fastPreset = {ARRIVE_GRACE = 1, SIDESTEP_TIME = 5}
    local tolerance = 0.006
    local clusterSpan = 0x400
    local saveFolder = "AndrisMatchaVD"
    local saveFile = saveFolder .. "/vault_scan.json"

    local function FastValues()
        fastPreset.DISTANCE = vault.Distance
        fastPreset.REPEAT_DISTANCE = vault.Distance
        fastPreset.DOT = math.cos(math.rad(vault.Angle))
        fastPreset.MIN_SPEED = if vault.Speed > 0 then vault.Speed else -1
        return fastPreset
    end

    local function Matches(value, target)
        value = tonumber(value)
        return value ~= nil and target ~= nil and math.abs(value - target) < tolerance
    end

    local function Cluster(numeric)
        table.sort(numeric, function(a, b) return a.Addr < b.Addr end)
        for first = 1, #numeric do
            local picked, count = {}, 0
            local baseAddr = numeric[first].Addr
            for index = first, #numeric do
                local entry = numeric[index]
                if entry.Addr - baseAddr > clusterSpan then break end
                local k = entry.Entry.key
                if not picked[k] then
                    picked[k] = entry.Entry
                    count += 1
                end
            end
            if count == #keys then
                local entries = {}
                for i = 1, #keys do entries[i] = picked[keys[i]] end
                return entries
            end
        end
        return nil
    end

    local function Scan(desired)
        local ok, result = pcall(getgc, keys)
        if not ok or type(result) ~= "table" then return nil end
        local numeric = {}
        for i = 1, #result do
            local entry = result[i]
            local addr = tonumber(entry.addr)
            if entry.type == "number" and addr then numeric[#numeric + 1] = {Entry = entry, Addr = addr} end
        end
        local entries = Cluster(numeric)
        if not entries then
            local applied = _G.MatchaVDVaultApplied or {}
            entries = {}
            for i = 1, #numeric do
                local entry = numeric[i].Entry
                local key = entry.key
                if Matches(entry.value, gameDefaults[key]) or Matches(entry.value, desired[key]) or Matches(entry.value, applied[key]) then
                    entries[#entries + 1] = entry
                end
            end
        end
        local found, distinct = {}, 0
        for i = 1, #entries do
            local k = entries[i].key
            if not found[k] then found[k] = true; distinct += 1 end
        end
        return if distinct == #keys and #entries >= #keys then entries else nil
    end

    local function Apply(entries, values)
        if not guard.SameServer() then return false end
        local ok = pcall(applygc, entries, values)
        if ok then _G.MatchaVDVaultApplied = values end
        return ok
    end

    local function SameValues(a, b)
        if not a or not b then return false end
        for i = 1, #keys do
            if not Matches(a[keys[i]], b[keys[i]]) then return false end
        end
        return true
    end

    local function SaveEntries(list)
        local saved = {}
        for i = 1, #list do
            local entry = list[i]
            saved[i] = {Key = entry.key, Addr = string.format("%.0f", tonumber(entry.addr) or 0)}
        end
        if not isfolder(saveFolder) then makefolder(saveFolder) end
        pcall(writefile, saveFile, JsonEncode({JobId = game.JobId, Entries = saved}))
    end

    local function LoadEntries()
        if not isfile(saveFile) then return nil end
        local data = JsonDecode(readfile(saveFile))
        if type(data) ~= "table" or data.JobId ~= game.JobId or type(data.Entries) ~= "table" then return nil end
        local list, found = {}, {}
        for i = 1, #data.Entries do
            local item = data.Entries[i]
            local addr = tonumber(item.Addr)
            if not addr or not Valid(addr) then return nil end
            local readOk, slots = pcall(readtbl, addr, 1)
            local slot = readOk and type(slots) == "table" and slots[1]
            if type(slot) ~= "table" or slot.key ~= item.Key or slot.type ~= "number" then return nil end
            list[#list + 1] = {key = item.Key, type = "number", addr = addr, value = slot.value}
            found[item.Key] = true
        end
        for i = 1, #keys do
            if not found[keys[i]] then return nil end
        end
        return list
    end

    local session = _G.MatchaVDVaultScan
    if not session or session.JobId ~= game.JobId then
        session = {JobId = game.JobId}
        _G.MatchaVDVaultScan = session
    end
    if not session.Entries then session.Entries = LoadEntries() end
    local entries = session.Entries
    vault.Ready = entries ~= nil
    local requested = false
    local popup

    local function ScanWithPopup()
        vault.Scanning = true
        if not popup then
            popup = Drawing.new("Text")
            if textFont then popup.Font = textFont end
            popup.Size = 20
            popup.Center = true
            popup.Outline = true
            popup.Color = Color3.fromRGB(255, 255, 255)
            popup.Text = "Scanning memory for always fast vault\nESP is turned off for a few seconds."
            allDrawings[#allDrawings + 1] = popup
        end
        local camera = world.GetCamera(tick())
        local size = camera and camera.ViewportSize
        if size then popup.Position = Vector2.new(math.floor(size.X * 0.5), math.floor(size.Y * 0.5 - 40)) end
        popup.Visible = true
        task.wait(0.25)
        local ok, scanned = pcall(Scan, FastValues())
        entries = if ok then scanned else nil
        session.Entries = entries
        if entries then SaveEntries(entries) end
        popup.Visible = false
        vault.Scanning = false
        vault.Ready = entries ~= nil
    end

    vault.ScanNow = function()
        if vault.Scanning or requested then
            notify("Scan already in progress...", "Fast vault", 3)
            return
        end
        local team = world.LocalTeam or TeamName(LocalPlayer)
        if team ~= "Survivors" then
            notify("You need to be a survivor to scan for always fast vault.", "Fast vault", 4)
            return
        end
        entries = nil
        session.Entries = nil
        session.Written = nil
        vault.Ready = false
        requested = true
    end

    SpawnLoop("Fast vault", function()
        local nextVerify = 0
        while Running() do
            if requested then
                requested = false
                ScanWithPopup()
                if entries then
                    notify("Fast vault scanned! Press bind to toggle ON/OFF.", "Fast vault", 3)
                else
                    notify("Scan failed, try again.", "Fast vault", 4)
                end
            end
            if entries then
                local wanted = if vault.Enabled then FastValues() else gameDefaults
                local now = tick()
                if vault.Enabled and session.Written and now >= nextVerify then
                    nextVerify = now + 3.0
                    local first = entries[1]
                    local addr = first and tonumber(first.addr)
                    if addr and Valid(addr) then
                        local ok, slots = pcall(readtbl, addr, 1)
                        local slot = ok and type(slots) == "table" and slots[1]
                        if type(slot) == "table" and slot.key == first.key and not Matches(slot.value, wanted[first.key]) then
                            session.Written = nil
                        end
                    end
                end
                if not SameValues(session.Written, wanted) and Apply(entries, wanted) then
                    session.Written = table.clone(wanted)
                end
            end
            task.wait(0.5)
        end
    end)
end

-- Native Matcha UI Binding (zero animations, zero Drawing menu overhead, zero per-frame closures)
local PollVaultKey
if UI and UI.AddTab then
    local veilKbWidget, giftKbWidget, vaultKbWidget
    local vaultKeyWasDown, giftKeyWasDown = false, false
    local savedKeys = {veil = 0x06, vault = 0x77, gift = 0}
    local keysApplied = {veil = false, vault = false, gift = false}

    local cfgFolder = "AndrisMatchaVD"
    local cfgFile = cfgFolder .. "/config.json"
    local configDirty = false

    local function ColorToArr(c)
        return {math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)}
    end
    local function ArrToColor(a, fallback)
        if type(a) == "table" and type(a[1]) == "number" and type(a[2]) == "number" and type(a[3]) == "number" then
            return Color3.fromRGB(math.clamp(a[1], 0, 255), math.clamp(a[2], 0, 255), math.clamp(a[3], 0, 255))
        end
        return fallback
    end

    local function SaveConfig()
        configDirty = false
        local data = {
            bAutoCrouch = bAutoCrouch,
            bBlind = world.Blind.Enabled,
            bAutoSkillCheck = bAutoSkillCheck,
            bSkillRandomDelay = bSkillRandomDelay,
            bSkillFixedDelay = bSkillFixedDelay,
            bVeilAim = world.VeilAim.Enabled,
            veilFov = world.VeilAim.Fov,
            veilSpeed = world.VeilAim.Speed,
            vaultAngle = vault.Angle,
            bGeneratorESP = bGeneratorESP,
            bKickedColor = bKickedColor,
            bPalletESP = bPalletESP,
            bWindowESP = bWindowESP,
            bTrapESP = bTrapESP,
            bZombieESP = bZombieESP,
            bGiftESP = bGiftESP,
            bInfoHud = bInfoHud,
            bGenRepairEta = bGenRepairEta,
            bDaggerTrajectory = bDaggerTrajectory,
            bVeilCrosshair = bVeilCrosshair,
            keyVeil = savedKeys.veil,
            keyVault = savedKeys.vault,
            keyGift = savedKeys.gift,
            colGen = ColorToArr(generatorColor),
            colGenDone = ColorToArr(completedColor),
            colKicked = ColorToArr(regressingColor),
            colPal = ColorToArr(palletColor),
            colWin = ColorToArr(windowColor),
            colTrap = ColorToArr(trapColor),
            colZombie = ColorToArr(zombieColor),
            colDagS = ColorToArr(daggerColor),
            colDagE = ColorToArr(daggerEndColor),
            colXhair = ColorToArr(crosshairColor),
        }
        if not isfolder(cfgFolder) then makefolder(cfgFolder) end
        pcall(writefile, cfgFile, JsonEncode(data))
    end
    SaveOnUnload = function()
        if configDirty then SaveConfig() end
    end

    local function LoadConfig()
        if not isfile(cfgFile) then return end
        local ok, raw = pcall(readfile, cfgFile)
        if not ok or type(raw) ~= "string" then return end
        local data = JsonDecode(raw)
        if type(data) ~= "table" then return end
        if type(data.bAutoCrouch) == "boolean" then bAutoCrouch = data.bAutoCrouch end
        if type(data.bBlind) == "boolean" then world.Blind.Enabled = data.bBlind end
        if type(data.bAutoSkillCheck) == "boolean" then bAutoSkillCheck = data.bAutoSkillCheck end
        if type(data.bSkillRandomDelay) == "boolean" then bSkillRandomDelay = data.bSkillRandomDelay end
        if type(data.bSkillFixedDelay) == "number" then bSkillFixedDelay = math.clamp(data.bSkillFixedDelay, 0, 0.1) end
        if type(data.bVeilAim) == "boolean" then world.VeilAim.Enabled = data.bVeilAim end
        if type(data.veilFov) == "number" then world.VeilAim.Fov = math.clamp(data.veilFov, 5, 180) end
        if type(data.veilSpeed) == "number" then world.VeilAim.Speed = math.clamp(data.veilSpeed, 0.05, 1) end
        if type(data.vaultAngle) == "number" then vault.Angle = math.clamp(data.vaultAngle, 0, 180) end
        if type(data.bGeneratorESP) == "boolean" then bGeneratorESP = data.bGeneratorESP end
        if type(data.bKickedColor) == "boolean" then bKickedColor = data.bKickedColor end
        if type(data.bPalletESP) == "boolean" then bPalletESP = data.bPalletESP end
        if type(data.bWindowESP) == "boolean" then bWindowESP = data.bWindowESP end
        if type(data.bTrapESP) == "boolean" then bTrapESP = data.bTrapESP end
        if type(data.bZombieESP) == "boolean" then bZombieESP = data.bZombieESP end
        if type(data.bGiftESP) == "boolean" then bGiftESP = data.bGiftESP end
        if type(data.bInfoHud) == "boolean" then bInfoHud = data.bInfoHud end
        if type(data.bGenRepairEta) == "boolean" then bGenRepairEta = data.bGenRepairEta end
        if type(data.bDaggerTrajectory) == "boolean" then bDaggerTrajectory = data.bDaggerTrajectory end
        if type(data.bVeilCrosshair) == "boolean" then bVeilCrosshair = data.bVeilCrosshair end
        if type(data.keyVeil) == "number" then savedKeys.veil = data.keyVeil end
        if type(data.keyVault) == "number" then savedKeys.vault = data.keyVault end
        if type(data.keyGift) == "number" then savedKeys.gift = data.keyGift end
        generatorColor = ArrToColor(data.colGen, generatorColor)
        completedColor = ArrToColor(data.colGenDone, completedColor)
        regressingColor = ArrToColor(data.colKicked, regressingColor)
        palletColor = ArrToColor(data.colPal, palletColor)
        windowColor = ArrToColor(data.colWin, windowColor)
        trapColor = ArrToColor(data.colTrap, trapColor)
        zombieColor = ArrToColor(data.colZombie, zombieColor)
        daggerColor = ArrToColor(data.colDagS, daggerColor)
        daggerEndColor = ArrToColor(data.colDagE, daggerEndColor)
        crosshairColor = ArrToColor(data.colXhair, crosshairColor)
        RebuildDaggerGradient()

        local set = UI.SetValue
        if set then
            set("vd_crouch2", bAutoCrouch)
            set("vd_blind", world.Blind.Enabled)
            set("vd_skill", bAutoSkillCheck)
            set("vd_skill_rand", bSkillRandomDelay)
            set("vd_skill_delay", math.floor(bSkillFixedDelay * 1000 + 0.5))
            set("vd_veil_aim", world.VeilAim.Enabled)
            set("vd_veil_fov", world.VeilAim.Fov)
            set("vd_veil_aimspeed", world.VeilAim.Speed)
            set("vd_veil_xhair", bVeilCrosshair)
            set("vd_vault", vault.Enabled)
            set("vd_vault_angle", vault.Angle)
            set("vd_gen", bGeneratorESP)
            set("vd_kicked", bKickedColor)
            set("vd_pal", bPalletESP)
            set("vd_win", bWindowESP)
            set("vd_trap", bTrapESP)
            set("vd_zombie", bZombieESP)
            set("vd_gift_esp", bGiftESP)
            set("vd_hud", bInfoHud)
            set("vd_gen_eta", bGenRepairEta)
            set("vd_dagger2", bDaggerTrajectory)
        end
    end
    LoadConfig()

    -- AddTab runs every frame. Reuse the four RGBA arrays until a picker changes.
    local function SetRGBA(rgba, color)
        rgba[1], rgba[2], rgba[3], rgba[4] = color.R, color.G, color.B, 1
        return rgba
    end
    local genRGBA, doneRGBA = SetRGBA({}, generatorColor), SetRGBA({}, completedColor)
    local startRGBA, endRGBA = SetRGBA({}, daggerColor), SetRGBA({}, daggerEndColor)

    local enumToVK = {}
    do
        local okE, kc = pcall(function() return Enum.KeyCode end)
        if okE and kc then
            for b = 0x41, 0x5A do
                local ok, e = pcall(function() return kc[string.char(b)] end)
                if ok and e then enumToVK[e] = b end
            end
            for f = 1, 12 do
                local ok, e = pcall(function() return kc["F" .. f] end)
                if ok and e then enumToVK[e] = 0x70 + f - 1 end
            end
            local numNames = {"Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"}
            for i = 1, 10 do
                local ok, e = pcall(function() return kc[numNames[i]] end)
                if ok and e then enumToVK[e] = 0x30 + i - 1 end
            end
            local extra = {
                Space = 0x20, Tab = 0x09, LeftShift = 0xA0, RightShift = 0xA1,
                LeftControl = 0xA2, RightControl = 0xA3, LeftAlt = 0xA4, RightAlt = 0xA5,
                Insert = 0x2D, Delete = 0x2E, Home = 0x24, End = 0x23,
            }
            for name, vk in pairs(extra) do
                local ok, e = pcall(function() return kc[name] end)
                if ok and e then enumToVK[e] = vk end
            end
        end
        local okU, uit = pcall(function() return Enum.UserInputType end)
        if okU and uit then
            local mb = {MouseButton1 = 0x01, MouseButton2 = 0x02, MouseButton3 = 0x04}
            for name, vk in pairs(mb) do
                local ok, e = pcall(function() return uit[name] end)
                if ok and e then enumToVK[e] = vk end
            end
        end
    end

    local function ToVK(k)
        if type(k) == "number" then return k end
        if k ~= nil then return enumToVK[k] or 0 end
        return 0
    end

    PollVaultKey = function()
        if (savedKeys.vault == 0 and savedKeys.gift == 0) or not isrbxactive() then
            vaultKeyWasDown, giftKeyWasDown = false, false
            return
        end

        local vKey = savedKeys.vault
        if vKey ~= 0 then
            local down = iskeypressed(vKey) == true
            if down and not vaultKeyWasDown then
                if not vault.Ready then
                    if vault.ScanNow then vault.ScanNow() end
                else
                    vault.Enabled = not vault.Enabled
                    UI.SetValue("vd_vault", vault.Enabled)
                    notify("Always fast vault: " .. (if vault.Enabled then "ON" else "OFF"), "Fast vault", 2)
                end
            end
            vaultKeyWasDown = down
        else
            vaultKeyWasDown = false
        end

        local gKey = savedKeys.gift
        if gKey ~= 0 then
            local down = iskeypressed(gKey) == true
            if down and not giftKeyWasDown then
                bGiftESP = not bGiftESP
                UI.SetValue("vd_gift_esp", bGiftESP)
                configDirty = true
                notify("Gift ESP: " .. (if bGiftESP then "ON" else "OFF"), "Gift ESP", 2)
            end
            giftKeyWasDown = down
        else
            giftKeyWasDown = false
        end
    end

    world.VeilAim.KeyHeld = function()
        if savedKeys.veil ~= 0 and iskeypressed(savedKeys.veil) == true then return true end
        if veilKbWidget then return veilKbWidget:IsEnabled() == true end
        return false
    end

    -- Pre-allocated static callbacks (never recreated inside UI.AddTab)
    local function cbAutoCrouch(v) bAutoCrouch = v == true; configDirty = true end
    local function cbBlind(v) world.Blind.Enabled = v == true; configDirty = true end
    local function cbSkillCheck(v) bAutoSkillCheck = v == true; configDirty = true end
    local function cbSkillRand(v) bSkillRandomDelay = v == true; configDirty = true end
    local function cbSkillDelay(v) bSkillFixedDelay = math.clamp(tonumber(v) or 0, 0, 100) * 0.001; configDirty = true end
    local function cbVeilAim(v) world.VeilAim.Enabled = v == true; configDirty = true end
    local function cbVeilFov(v) world.VeilAim.Fov = math.clamp(tonumber(v) or 30, 5, 180); configDirty = true end
    local function cbVeilSpeed(v) world.VeilAim.Speed = math.clamp(tonumber(v) or 1, 0.05, 1); configDirty = true end
    local function cbVeilXhair(v) bVeilCrosshair = v == true; configDirty = true end
    local function cbVeilXhairCol(c) if c then crosshairColor = c; configDirty = true end end
    local function cbVault(v)
        local want = v == true
        if want and not vault.Ready then
            UI.SetValue("vd_vault", false)
            vault.Enabled = false
            if vault.ScanNow then vault.ScanNow() end
            return
        end
        vault.Enabled = want
    end
    local function cbVaultAngle(v) vault.Angle = math.clamp(tonumber(v) or 180, 0, 180); configDirty = true end
    local function cbUnload() SaveConfig(); if Running() then guard.Unload("menu unloaded") end end

    local function cbGenESP(v) bGeneratorESP = v == true; configDirty = true end
    local function cbGenColors(c1, _, c2)
        if c1 and c1 ~= generatorColor then
            generatorColor = c1
            SetRGBA(genRGBA, c1)
            configDirty = true
        end
        if c2 and c2 ~= completedColor then
            completedColor = c2
            SetRGBA(doneRGBA, c2)
            configDirty = true
        end
    end
    local function cbKicked(v) bKickedColor = v == true; configDirty = true end
    local function cbKickedColor(c) if c then regressingColor = c; configDirty = true end end
    local function cbPalESP(v) bPalletESP = v == true; configDirty = true end
    local function cbPalColor(c) if c then palletColor = c; configDirty = true end end
    local function cbWinESP(v) bWindowESP = v == true; configDirty = true end
    local function cbWinColor(c) if c then windowColor = c; configDirty = true end end
    local function cbTrapESP(v) bTrapESP = v == true; configDirty = true end
    local function cbTrapColor(c) if c then trapColor = c; configDirty = true end end
    local function cbZombieESP(v) bZombieESP = v == true; configDirty = true end
    local function cbZombieColor(c) if c then zombieColor = c; configDirty = true end end
    local function cbGiftESP(v) bGiftESP = v == true; configDirty = true end
    local function cbInfoHud(v) bInfoHud = v == true; configDirty = true end
    local function cbGenEta(v) bGenRepairEta = v == true; configDirty = true end
    local function cbDagger(v) bDaggerTrajectory = v == true; configDirty = true end
    local function cbDaggerColors(c1, _, c2)
        local changed = false
        if c1 and c1 ~= daggerColor then
            daggerColor = c1
            SetRGBA(startRGBA, c1)
            changed = true
        end
        if c2 and c2 ~= daggerEndColor then
            daggerEndColor = c2
            SetRGBA(endRGBA, c2)
            changed = true
        end
        if changed then RebuildDaggerGradient(); configDirty = true end
    end

    -- Text labels can be cached by the binding. Keep a separate, display-only value.
    local statusID = "vd_vault_status"
    local lastStatus
    local function RefreshStatus()
        local current = vault.Status()
        if lastStatus ~= current then
            UI.SetValue(statusID, current)
            lastStatus = current
        end
    end
    local function RestoreStatus(value)
        if value ~= vault.Status() then
            lastStatus = nil
            RefreshStatus()
        end
    end

    -- Callbacks update the local state immediately. Reconcile external writes and rebinds at 2 Hz.
    SyncUI = function()
        local get = UI.GetValue
        if get then
            local v
            v = get("vd_crouch2"); if v ~= nil and bAutoCrouch ~= (v == true) then bAutoCrouch = v == true; configDirty = true end
            v = get("vd_blind"); if v ~= nil and world.Blind.Enabled ~= (v == true) then world.Blind.Enabled = v == true; configDirty = true end
            v = get("vd_skill"); if v ~= nil and bAutoSkillCheck ~= (v == true) then bAutoSkillCheck = v == true; configDirty = true end
            v = get("vd_skill_rand"); if v ~= nil and bSkillRandomDelay ~= (v == true) then bSkillRandomDelay = v == true; configDirty = true end
            v = get("vd_skill_delay"); if type(v) == "number" then
                local d = math.clamp(v, 0, 100) * 0.001
                if math.abs(bSkillFixedDelay - d) > 1e-6 then bSkillFixedDelay = d; configDirty = true end
            end
            v = get("vd_veil_aim"); if v ~= nil and world.VeilAim.Enabled ~= (v == true) then world.VeilAim.Enabled = v == true; configDirty = true end
            v = get("vd_veil_fov"); if type(v) == "number" then
                local f = math.clamp(v, 5, 180)
                if world.VeilAim.Fov ~= f then world.VeilAim.Fov = f; configDirty = true end
            end
            v = get("vd_veil_aimspeed"); if type(v) == "number" then
                local s = math.clamp(v, 0.05, 1)
                if math.abs(world.VeilAim.Speed - s) > 1e-6 then world.VeilAim.Speed = s; configDirty = true end
            end
            v = get("vd_veil_xhair"); if v ~= nil and bVeilCrosshair ~= (v == true) then bVeilCrosshair = v == true; configDirty = true end
            v = get("vd_vault"); if v ~= nil then
                if vault.Ready then vault.Enabled = v == true
                elseif v == true then vault.Enabled = false; UI.SetValue("vd_vault", false) end
            end
            v = get("vd_vault_angle"); if type(v) == "number" then
                local a = math.clamp(v, 0, 180)
                if vault.Angle ~= a then vault.Angle = a; configDirty = true end
            end
            v = get("vd_gen"); if v ~= nil and bGeneratorESP ~= (v == true) then bGeneratorESP = v == true; configDirty = true end
            v = get("vd_kicked"); if v ~= nil and bKickedColor ~= (v == true) then bKickedColor = v == true; configDirty = true end
            v = get("vd_pal"); if v ~= nil and bPalletESP ~= (v == true) then bPalletESP = v == true; configDirty = true end
            v = get("vd_win"); if v ~= nil and bWindowESP ~= (v == true) then bWindowESP = v == true; configDirty = true end
            v = get("vd_trap"); if v ~= nil and bTrapESP ~= (v == true) then bTrapESP = v == true; configDirty = true end
            v = get("vd_zombie"); if v ~= nil and bZombieESP ~= (v == true) then bZombieESP = v == true; configDirty = true end
            v = get("vd_gift_esp"); if v ~= nil and bGiftESP ~= (v == true) then bGiftESP = v == true; configDirty = true end
            v = get("vd_hud"); if v ~= nil and bInfoHud ~= (v == true) then bInfoHud = v == true; configDirty = true end
            v = get("vd_gen_eta"); if v ~= nil and bGenRepairEta ~= (v == true) then bGenRepairEta = v == true; configDirty = true end
            v = get("vd_dagger2"); if v ~= nil and bDaggerTrajectory ~= (v == true) then bDaggerTrajectory = v == true; configDirty = true end
        end
        if veilKbWidget then
            local k = ToVK(veilKbWidget:GetKey())
            if k ~= savedKeys.veil then savedKeys.veil = k; configDirty = true end
        end
        if vaultKbWidget then
            local k = ToVK(vaultKbWidget:GetKey())
            if k ~= savedKeys.vault then savedKeys.vault = k; configDirty = true end
        end
        if giftKbWidget then
            local k = ToVK(giftKbWidget:GetKey())
            if k ~= savedKeys.gift then savedKeys.gift = k; configDirty = true end
        end
        RefreshStatus()
        if configDirty then SaveConfig() end
    end

    UI.AddTab(UI_TAB_NAME, function(tab)
        -- LEFT COLUMN
        local main = tab:Section("Main", "Left")
        main:Toggle("vd_crouch2", "Auto crouch (Abysswalker)", bAutoCrouch, cbAutoCrouch)
        main:Toggle("vd_blind", "Hide flashlight blind", world.Blind.Enabled, cbBlind)

        local skillSec = tab:Section("Skill check", "Left")
        skillSec:Toggle("vd_skill", "Auto skill check", bAutoSkillCheck, cbSkillCheck)
        skillSec:Toggle("vd_skill_rand", "Random delay (15-50ms)", bSkillRandomDelay, cbSkillRand)
        if not bSkillRandomDelay then
            skillSec:SliderInt("vd_skill_delay", "Skill check delay (ms)", 0, 100, math.floor(bSkillFixedDelay * 1000 + 0.5), cbSkillDelay)
        end

        local aimSec = tab:Section("Veil aimbot", "Left")
        aimSec:Toggle("vd_veil_aim", "Aimbot", world.VeilAim.Enabled, cbVeilAim)
        veilKbWidget = aimSec:Keybind("vd_veil_kb", savedKeys.veil, "hold")
        if not keysApplied.veil then keysApplied.veil = true; veilKbWidget:SetKey(savedKeys.veil) end
        aimSec:SliderInt("vd_veil_fov", "Aimbot FOV", 5, 180, world.VeilAim.Fov, cbVeilFov)
        aimSec:SliderFloat("vd_veil_aimspeed", "Aimbot speed", 0.05, 1.0, world.VeilAim.Speed, "%.2f", cbVeilSpeed)
        aimSec:Toggle("vd_veil_xhair", "Veil crosshair", bVeilCrosshair, cbVeilXhair)
        aimSec:ColorPicker("vd_veil_xhair_col", crosshairColor.R, crosshairColor.G, crosshairColor.B, 1, cbVeilXhairCol)

        local vaultSec = tab:Section("Fast vault", "Left")
        vaultSec:InputText(statusID, "Status", vault.Status(), RestoreStatus)
        RefreshStatus()
        vaultSec:Toggle("vd_vault", "Always fast vault", vault.Enabled, cbVault)
        vaultKbWidget = vaultSec:Keybind("vd_vault_kb", savedKeys.vault, "click")
        if not keysApplied.vault then keysApplied.vault = true; vaultKbWidget:SetKey(savedKeys.vault) end
        vaultSec:SliderInt("vd_vault_angle", "Approach angle", 0, 180, vault.Angle, cbVaultAngle)

        local ctrlSec = tab:Section("Script", "Left")
        ctrlSec:Button("Unload", cbUnload)

        -- RIGHT COLUMN
        local esp = tab:Section("ESP", "Right")
        esp:Toggle("vd_gen", "Generator ESP", bGeneratorESP, cbGenESP)
        esp:ColorPicker2("vd_gen_col", genRGBA, "vd_gen_done", doneRGBA, cbGenColors)
        esp:Toggle("vd_kicked", "Kicked generator color", bKickedColor, cbKicked)
        esp:ColorPicker("vd_kicked_col", regressingColor.R, regressingColor.G, regressingColor.B, 1, cbKickedColor)
        esp:Toggle("vd_pal", "Pallet ESP", bPalletESP, cbPalESP)
        esp:ColorPicker("vd_pal_col", palletColor.R, palletColor.G, palletColor.B, 1, cbPalColor)
        esp:Toggle("vd_win", "Window ESP", bWindowESP, cbWinESP)
        esp:ColorPicker("vd_win_col", windowColor.R, windowColor.G, windowColor.B, 1, cbWinColor)
        esp:Toggle("vd_trap", "Bear trap ESP", bTrapESP, cbTrapESP)
        esp:ColorPicker("vd_trap_col", trapColor.R, trapColor.G, trapColor.B, 1, cbTrapColor)
        esp:Toggle("vd_zombie", "Cure zombie skeleton ESP", bZombieESP, cbZombieESP)
        esp:ColorPicker("vd_zombie_col", zombieColor.R, zombieColor.G, zombieColor.B, 1, cbZombieColor)
        esp:Toggle("vd_gift_esp", "Gift ESP", bGiftESP, cbGiftESP)
        giftKbWidget = esp:Keybind("vd_gift_kb", savedKeys.gift, "click")
        if not keysApplied.gift then keysApplied.gift = true; giftKbWidget:SetKey(savedKeys.gift) end

        local hudSec = tab:Section("HUD", "Right")
        hudSec:Toggle("vd_hud", "Info HUD", bInfoHud, cbInfoHud)
        hudSec:Toggle("vd_gen_eta", "Generator repair timer", bGenRepairEta, cbGenEta)
        hudSec:Toggle("vd_dagger2", "Veil dagger trajectory", bDaggerTrajectory, cbDagger)
        hudSec:ColorPicker2("vd_dagger_start", startRGBA, "vd_dagger_end", endRGBA, cbDaggerColors)
    end)
else
    print("[MatchaVD] UI Binding unavailable, running without menu")
end

-- Render connection (uncapped 1:1 RenderStepped lockstep for 240/270+ Hz smoothness)
local renderConn = RunService.RenderStepped:Connect(function()
    if not Running() then return end
    if PollSkillTimers then PollSkillTimers() end
    if PollVaultKey then PollVaultKey() end
    Render()
end)
connections[#connections + 1] = renderConn
_G.MatchaVDConnection = renderConn

print("[MatchaVD] loaded")
