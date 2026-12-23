-- ==========================================================
-- SCRIPT BLACK JACK  |  By KingDeez
-- BOTHAX CREATIVE PS
-- Target: BOTHAX (hooks OnDraw / OnSendPacket / OnInput)
--
-- GUI mode is picked automatically:
--   1 NEON   : ImGui + DrawList (dashboard like the reference)
--   2 BASIC  : ImGui.Text + ImGui.Button only
--   3 DIALOG : Growtopia dialog (no ImGui needed)
--
-- COMMANDS
--   /bj         show / hide GUI
--   /bj menu    open dialog GUI
--   /bj mode N  force mode 1, 2 or 3
--   /bj info    print detected GUI functions
--   /wl N  /d N  /bl N   drop locks
--   F1          show / hide (Windows only)
-- ==========================================================

local BJ = {
    visible = true,
    autoScan = true,
    initialized = false,

    target = 21,
    gemsID = 112,

    dlID = 1796,
    bglID = 7188,
    wlID = 242,

    totalBet = 0,

    left = {score = 0, centerX = nil},
    right = {score = 0, centerX = nil},

    betLeft = nil,
    betRight = nil,

    payoutLeft = nil,
    payoutRight = nil,

    payoutDone = false,
    payoutBusy = false,
    payoutStatus = "WAITING",

    takeBusy = false,
    takeDone = false,
    takeStatus = "WAITING",

    takeLeftBefore = 0,
    takeRightBefore = 0,

    seen = {}
}

-- ==========================================================
-- MESSAGE
-- ==========================================================

local function msg(text)
    LogToConsole("`6[BJ] `w" .. tostring(text))
end

-- ==========================================================
-- PLAYER POSITION
-- ==========================================================

local function getPosition()
    local player = GetLocal()

    if not player or not player.pos then
        return nil, nil
    end

    return math.floor(player.pos.x / 32),
           math.floor(player.pos.y / 32)
end

local function inArea(x, center)
    if not center then
        return false
    end

    return x >= center - 1 and x <= center + 1
end

local function getOwner(x)
    local leftArea = inArea(x, BJ.left.centerX)
    local rightArea = inArea(x, BJ.right.centerX)

    if leftArea and not rightArea then
        return "left"
    elseif rightArea and not leftArea then
        return "right"
    end

    return nil
end

-- ==========================================================
-- INVENTORY
-- ==========================================================

local function inventoryAmount(id)
    local inventory = GetInventory()

    if not inventory then
        return 0
    end

    local total = 0

    for _, item in pairs(inventory) do
        if item.id == id then
            total = total + (item.amount or 0)
        end
    end

    return total
end

local function totalLockValue()
    local wl = inventoryAmount(BJ.wlID)
    local dl = inventoryAmount(BJ.dlID)
    local bgl = inventoryAmount(BJ.bglID)

    return wl + (dl * 100) + (bgl * 10000)
end

local function formatLocks(amount)
    amount = math.floor(tonumber(amount) or 0)

    local bgl = math.floor(amount / 10000)
    amount = amount % 10000

    local dl = math.floor(amount / 100)
    local wl = amount % 100

    return bgl .. " BGL | " ..
           dl .. " DL | " ..
           wl .. " WL"
end

-- ==========================================================
-- AREA SETTINGS
-- ==========================================================

local function setArea(side)
    local x, y = getPosition()

    if not x then
        msg("CANNOT READ PLAYER POSITION.")
        return
    end

    BJ[side].centerX = x

    msg(string.upper(side) ..
        " AREA SET AT X: " .. x)
end

local function setLocation(field, label)
    local x, y = getPosition()

    if not x then
        msg("CANNOT READ PLAYER POSITION.")
        return
    end

    BJ[field] = {
        x = x,
        y = y
    }

    msg(label .. " LOCATION SET: " ..
        x .. ", " .. y)
end

local function resetBetLocations()
    BJ.betLeft = nil
    BJ.betRight = nil

    BJ.takeStatus = "WAITING"
    BJ.takeDone = false

    msg("BET LOCATIONS RESET.")
end

local function resetPayoutLocations()
    BJ.payoutLeft = nil
    BJ.payoutRight = nil

    BJ.payoutStatus = "WAITING"
    BJ.payoutDone = false

    msg("PAYOUT LOCATIONS RESET.")
end

-- ==========================================================
-- GEMS SCANNER
-- ==========================================================

local function scanGems()
    if not BJ.autoScan then
        return
    end

    local objects = GetObjectList()

    if not objects then
        return
    end

    if not BJ.initialized then
        for _, obj in pairs(objects) do
            if obj.id == BJ.gemsID then
                BJ.seen[obj.oid] = true
            end
        end

        BJ.initialized = true
        msg("GEMS SCANNER READY.")
        return
    end

    for _, obj in pairs(objects) do
        if obj.id == BJ.gemsID then
            local oid = obj.oid

            if oid and not BJ.seen[oid] then
                BJ.seen[oid] = true

                local tileX = math.floor(obj.pos.x / 32)
                local owner = getOwner(tileX)

                if owner then
                    local amount = tonumber(obj.amount) or 0

                    BJ[owner].score =
                        BJ[owner].score + amount

                    msg(string.upper(owner) ..
                        " + " .. amount ..
                        " GEMS | TOTAL: " ..
                        BJ[owner].score)
                end
            end
        end
    end
end

-- ==========================================================
-- BLACKJACK RESULT
-- PRIORITY: NOT OVER 21
-- ==========================================================

local function result()
    local leftScore = tonumber(BJ.left.score) or 0
    local rightScore = tonumber(BJ.right.score) or 0
    local target = BJ.target or 21

    local leftOver = leftScore > target
    local rightOver = rightScore > target

    if leftOver and not rightOver then
        return "RIGHT WIN"
    end

    if rightOver and not leftOver then
        return "LEFT WIN"
    end

    if not leftOver and not rightOver then
        if leftScore > rightScore then
            return "LEFT WIN"
        elseif rightScore > leftScore then
            return "RIGHT WIN"
        end

        return "DRAW"
    end

    if leftScore < rightScore then
        return "LEFT WIN"
    elseif rightScore < leftScore then
        return "RIGHT WIN"
    end

    return "DRAW"
end

-- ==========================================================
-- GEMS PUBLIC BUBBLE CHAT
-- SHOW BOTH PLAYERS IN ONE MESSAGE
-- ==========================================================

local function sendGemsStatus()
    local leftScore = tonumber(BJ.left.score) or 0
    local rightScore = tonumber(BJ.right.score) or 0

    local winner = result()

    local leftStatus = "LOSE"
    local rightStatus = "LOSE"

    if winner == "LEFT WIN" then
        leftStatus = "WIN"
        rightStatus = "LOSE"

    elseif winner == "RIGHT WIN" then
        leftStatus = "LOSE"
        rightStatus = "WIN"

    elseif winner == "DRAW" then
        leftStatus = "DRAW"
        rightStatus = "DRAW"
    end

    local chatMessage = string.format(
        "LEFT (%d) %s - RIGHT (%d) %s",
        leftScore,
        leftStatus,
        rightScore,
        rightStatus
    )

    msg("PUBLIC CHAT: " .. chatMessage)

    SendPacket(2,
        "action|input\n" ..
        "text|" .. chatMessage
    )
end

-- ==========================================================
-- TAX & PAYOUT
-- ==========================================================

local function getTax()
    return math.floor(
        (BJ.totalBet * 0.05 / 100) + 0.5
    ) * 100
end

local function getPayout()
    return math.max(0, BJ.totalBet - getTax())
end

-- ==========================================================
-- DROP ITEM
-- ==========================================================

local function dropItem(itemID, count)
    count = math.floor(tonumber(count) or 0)

    if count <= 0 then
        return false
    end

    if inventoryAmount(itemID) < count then
        return false
    end

    SendPacket(2,
        "action|dialog_return\n" ..
        "dialog_name|drop\n" ..
        "item_drop|" .. itemID .. "|\n" ..
        "item_count|" .. count .. "\n"
    )

    msg("DROP REQUEST: " ..
        itemID .. " X " .. count)

    return true
end

-- ==========================================================
-- AUTO DROP COMMAND
-- /wl N = WORLD LOCK
-- /d N  = DIAMOND LOCK
-- /bl N = BLUE GEM LOCK
-- ==========================================================

local function processDropCommand(commandText)
    if type(commandText) ~= "string" then
        return false
    end

    local command, count = commandText:match(
        "^%s*(/%a+)%s+(%d+)%s*$"
    )

    if not command or not count then
        return false
    end

    command = string.lower(command)
    count = tonumber(count)

    local itemID
    local itemName

    if command == "/wl" then
        itemID = BJ.wlID
        itemName = "WORLD LOCK"

    elseif command == "/d" then
        itemID = BJ.dlID
        itemName = "DIAMOND LOCK"

    elseif command == "/bl" then
        itemID = BJ.bglID
        itemName = "BLUE GEM LOCK"

    else
        return false
    end

    if count <= 0 then
        msg("INVALID DROP AMOUNT.")
        return true
    end

    local available = inventoryAmount(itemID)

    if available < count then
        msg("NOT ENOUGH " .. itemName)
        msg("AVAILABLE: " .. available)
        return true
    end

    msg("AUTO DROP: " ..
        itemName .. " X " .. count)

    dropItem(itemID, count)

    return true
end

-- ==========================================================
-- MOVEMENT
-- ==========================================================

local function moveToLocation(location, label, statusField)
    if not location then
        msg(label .. " LOCATION NOT SET.")
        return false
    end

    FindPath(location.x, location.y)

    for i = 1, 100 do
        Sleep(200)

        local x, y = getPosition()

        if x == location.x and y == location.y then
            if statusField then
                BJ[statusField] = "ARRIVED"
            end

            msg("ARRIVED AT " .. label)
            return true
        end
    end

    if statusField then
        BJ[statusField] = "MOVE FAILED"
    end

    msg("FAILED TO REACH " .. label)
    return false
end

-- ==========================================================
-- TAKE BET WORKER
-- INVENTORY CHANGE DETECTION ONLY
-- DISPLAY BOX INTERACTION NOT IMPLEMENTED
-- ==========================================================

local function takeBetWorker()
    BJ.takeBusy = true
    BJ.takeStatus = "STARTING"

    local beforeLeft = totalLockValue()

    if not moveToLocation(
        BJ.betLeft,
        "BET LEFT",
        nil
    ) then
        BJ.takeStatus = "FAILED LEFT"
        BJ.takeBusy = false
        return
    end

    Sleep(2000)

    local afterLeft = totalLockValue()
    local leftBet = math.max(0, afterLeft - beforeLeft)

    BJ.takeLeftBefore = leftBet
    BJ.totalBet = leftBet

    BJ.takeStatus = "CHECKING RIGHT"

    local beforeRight = totalLockValue()

    if not moveToLocation(
        BJ.betRight,
        "BET RIGHT",
        nil
    ) then
        BJ.takeStatus = "FAILED RIGHT"
        BJ.takeBusy = false
        return
    end

    Sleep(2000)

    local afterRight = totalLockValue()
    local rightBet = math.max(0, afterRight - beforeRight)

    BJ.takeRightBefore = rightBet
    BJ.totalBet = leftBet + rightBet

    BJ.takeStatus = "PICKUP NOT IMPLEMENTED"
    BJ.takeDone = true
    BJ.takeBusy = false

    msg("BET LEFT DETECTED: " .. leftBet .. " WL VALUE")
    msg("BET RIGHT DETECTED: " .. rightBet .. " WL VALUE")
    msg("TOTAL BET: " .. BJ.totalBet .. " WL VALUE")
    msg("DISPLAY BOX INTERACTION REQUIRED.")
end

local function startTakeBet()
    if BJ.takeBusy then
        msg("TAKE BET ALREADY RUNNING.")
        return
    end

    if not BJ.betLeft or not BJ.betRight then
        msg("SET BOTH BET LOCATIONS FIRST.")
        return
    end

    if not RunThread then
        msg("RUNTHREAD NOT AVAILABLE.")
        return
    end

    if BJ.payoutBusy then
        msg("WAIT FOR PAYOUT TO FINISH.")
        return
    end

    -- new round: clear the previous bet and unlock payout
    BJ.totalBet = 0
    BJ.takeLeftBefore = 0
    BJ.takeRightBefore = 0
    BJ.payoutDone = false
    BJ.payoutStatus = "WAITING"
    BJ.takeBusy = true

    RunThread(function()
        takeBetWorker()
    end)
end

-- ==========================================================
-- AUTO RESET SCORE FUNCTION
-- ==========================================================

local function autoResetScores()
    BJ.left.score = 0
    BJ.right.score = 0

    BJ.seen = {}

    -- MARK CURRENT FLOOR GEMS AS ALREADY SEEN
    local objects = GetObjectList()

    if objects then
        for _, obj in pairs(objects) do
            if tonumber(obj.id) == BJ.gemsID and obj.oid then
                BJ.seen[obj.oid] = true
            end
        end
    end

    BJ.initialized = true

    msg("AUTO RESET SCORE SUCCESS.")
    msg("LEFT SCORE: " .. BJ.left.score)
    msg("RIGHT SCORE: " .. BJ.right.score)
    msg("NEW ROUND READY.")
end

-- ==========================================================
-- PAYOUT WORKER
-- ==========================================================

local function payoutWorker(side)
    BJ.payoutBusy = true
    BJ.payoutStatus = "STARTING"

    local location

    if side == "left" then
        location = BJ.payoutLeft
    else
        location = BJ.payoutRight
    end

    if not moveToLocation(
        location,
        "PAYOUT " .. string.upper(side),
        nil
    ) then
        BJ.payoutStatus = "MOVE FAILED"
        BJ.payoutBusy = false
        return
    end

    local amount = getPayout()

    if amount <= 0 then
        BJ.payoutStatus = "NO PAYOUT"
        BJ.payoutBusy = false
        return
    end

    local bgl = math.floor(amount / 10000)
    local remainder = amount % 10000

    local dl = math.floor(remainder / 100)
    local wl = remainder % 100

    if inventoryAmount(BJ.bglID) < bgl or
       inventoryAmount(BJ.dlID) < dl or
       inventoryAmount(BJ.wlID) < wl then

        BJ.payoutStatus = "NOT ENOUGH LOCKS"
        msg("NOT ENOUGH LOCKS FOR PAYOUT.")
        BJ.payoutBusy = false
        return
    end

    BJ.payoutStatus = "DROPPING LOCKS"

    if bgl > 0 then
        dropItem(BJ.bglID, bgl)
        Sleep(1500)
    end

    if dl > 0 then
        dropItem(BJ.dlID, dl)
        Sleep(1500)
    end

    if wl > 0 then
        dropItem(BJ.wlID, wl)
        Sleep(1500)
    end

    -- RESET BOTH SCORES AFTER PAYOUT REQUESTS
    autoResetScores()

    BJ.payoutStatus = "PAYOUT COMPLETED - SCORE RESET"
    BJ.payoutDone = true
    BJ.payoutBusy = false

    msg("PAYOUT DROP REQUEST COMPLETED.")
    msg("BOTH PLAYER SCORES RESET TO 0.")
    msg("VERIFY DROPPED LOCKS IN GAME.")
end

local function startPayout(side)
    if BJ.payoutBusy then
        msg("PAYOUT ALREADY RUNNING.")
        return
    end

    if BJ.payoutDone then
        msg("PAYOUT ALREADY COMPLETED.")
        return
    end

    local winner = result()

    if side == "left" and winner ~= "LEFT WIN" then
        msg("LEFT IS NOT THE WINNER.")
        return
    end

    if side == "right" and winner ~= "RIGHT WIN" then
        msg("RIGHT IS NOT THE WINNER.")
        return
    end

    if BJ.totalBet <= 0 then
        msg("NO BET RECORDED.")
        return
    end

    local location =
        side == "left" and BJ.payoutLeft or BJ.payoutRight

    if not location then
        msg("PAYOUT LOCATION NOT SET.")
        return
    end

    if not RunThread then
        msg("RUNTHREAD NOT AVAILABLE.")
        return
    end

    BJ.payoutBusy = true -- block a second click before the thread starts

    RunThread(function()
        payoutWorker(side)
    end)
end

-- ==========================================================
-- RESET FUNCTIONS
-- ==========================================================

local function isBusy()
    if BJ.payoutBusy or BJ.takeBusy then
        msg("WAIT: TAKE BET / PAYOUT IS STILL RUNNING.")
        return true
    end

    return false
end

-- MANUAL RESET SCORE
local function resetScore()
    if isBusy() then return end

    BJ.left.score = 0
    BJ.right.score = 0

    BJ.seen = {}
    BJ.initialized = false

    BJ.payoutDone = false
    BJ.payoutBusy = false
    BJ.payoutStatus = "WAITING"

    msg("LEFT SCORE RESET TO 0.")
    msg("RIGHT SCORE RESET TO 0.")
    msg("SCORES RESET MANUALLY.")
end

local function resetBet()
    if isBusy() then return end

    BJ.totalBet = 0

    BJ.takeLeftBefore = 0
    BJ.takeRightBefore = 0

    BJ.takeDone = false
    BJ.takeBusy = false
    BJ.takeStatus = "WAITING"

    msg("BET DATA RESET.")
end

local function resetArea()
    if isBusy() then return end

    BJ.left.centerX = nil
    BJ.right.centerX = nil

    msg("PLAYER AREAS RESET.")
end

local function resetAll()
    if isBusy() then return end

    BJ.left.score = 0
    BJ.right.score = 0

    BJ.left.centerX = nil
    BJ.right.centerX = nil

    BJ.betLeft = nil
    BJ.betRight = nil

    BJ.payoutLeft = nil
    BJ.payoutRight = nil

    BJ.totalBet = 0

    BJ.payoutDone = false
    BJ.payoutBusy = false
    BJ.payoutStatus = "WAITING"

    BJ.takeBusy = false
    BJ.takeDone = false
    BJ.takeStatus = "WAITING"

    BJ.takeLeftBefore = 0
    BJ.takeRightBefore = 0

    BJ.seen = {}
    BJ.initialized = false

    msg("ALL DATA RESET.")
end


-- ==========================================================
-- GUI ACTIONS (every button in every mode calls one of these)
-- ==========================================================

local UI = {
    mode = nil,          -- 1 neon, 2 basic, 3 dialog
    minimized = false,
    width = nil,         -- set a number (e.g. 900) to force the dashboard width
    dirtySize = true
}

local openDialog         -- defined below

local function winnerSide()
    local winner = result()
    if winner == "LEFT WIN" then return "left" end
    if winner == "RIGHT WIN" then return "right" end
    return nil
end

local ACTIONS = {
    left_area = function() setArea("left") end,
    right_area = function() setArea("right") end,
    send_gems = function() sendGemsStatus() end,
    payout_locks = function()
        local side = winnerSide()
        if side then startPayout(side) else msg("NO WINNER YET.") end
    end,
    bet_left = function() setLocation("betLeft", "BET LEFT") end,
    bet_right = function() setLocation("betRight", "BET RIGHT") end,
    reset_bet_loc = function() resetBetLocations() end,
    take_bet = function() startTakeBet() end,
    pay_left_loc = function() setLocation("payoutLeft", "PAYOUT LEFT") end,
    pay_right_loc = function() setLocation("payoutRight", "PAYOUT RIGHT") end,
    reset_pay_loc = function() resetPayoutLocations() end,
    pay_left = function() startPayout("left") end,
    pay_right = function() startPayout("right") end,
    reset_score = function() resetScore() end,
    reset_bet = function() resetBet() end,
    reset_area = function() resetArea() end,
    reset_all = function() resetAll() end,
    hide = function() BJ.visible = false end,
    show = function() BJ.visible = true; UI.dirtySize = true end,
    minimize = function() UI.minimized = not UI.minimized; UI.dirtySize = true end
}

local function run(id)
    local ok, err = pcall(ACTIONS[id])
    if not ok then msg("ERROR " .. id .. ": " .. tostring(err)) end
end

local function resultText()
    if BJ.left.score == 0 and BJ.right.score == 0 then
        return "WAITING..."
    end
    return result()
end

local function playerState(side)
    if BJ.left.score == 0 and BJ.right.score == 0 then return "WAITING" end
    local winner = result()
    if winner == "DRAW" then return "DRAW" end
    if winner == string.upper(side) .. " WIN" then return "WIN" end
    return "LOSE"
end

local function locText(loc)
    return loc and (loc.x .. ", " .. loc.y) or "NOT SET"
end

-- ==========================================================
-- IMGUI DETECTION (nothing is assumed to exist)
-- ==========================================================

local function lookup(tbl, key)
    local ok, value = pcall(function() return tbl[key] end)
    if ok then return value end
    return nil
end

local function has(name)
    return ImGui ~= nil and lookup(ImGui, name) ~= nil
end

local function vec2(x, y)
    local ctor = ImVec2 or (ImGui and lookup(ImGui, "ImVec2"))
    return ctor(x, y)
end

local NEON_NEEDS = {
    "Begin", "End", "Text", "GetWindowDrawList",
    "GetCursorScreenPos", "GetCursorPos", "SetCursorPos",
    "InvisibleButton"
}

local function detectMode()
    if not (has("Begin") and has("End") and has("Text") and has("Button")) then
        return 3
    end
    for _, name in ipairs(NEON_NEEDS) do
        if not has(name) then return 2 end
    end
    if not (ImVec2 or lookup(ImGui, "ImVec2")) then return 2 end
    return 1
end

-- bindings return either an ImVec2 or two numbers
local function xy(a, b)
    if type(a) == "number" then return a, b end
    return a.x, a.y
end

-- ==========================================================
-- MODE 1: NEON DASHBOARD (virtual canvas 1672 x 941)
-- ==========================================================

local function rgb(r, g, b, a)
    return (a or 255) * 16777216 + b * 65536 + g * 256 + r
end

local C = {
    bg = rgb(3, 6, 20), panel = rgb(8, 14, 38), blue = rgb(0, 110, 255),
    cyan = rgb(0, 224, 255), btn = rgb(8, 58, 190), purple = rgb(150, 60, 255),
    purpleDark = rgb(62, 20, 135), green = rgb(70, 255, 90),
    greenDark = rgb(22, 150, 40), yellow = rgb(255, 230, 50),
    red = rgb(255, 70, 90), white = rgb(235, 245, 255),
    glow = rgb(0, 130, 255, 70)
}

local dl, ox, oy, lx, ly, S = nil, 0, 0, 0, 0, 1

local function box(x, y, w, h, fill, border)
    local a = vec2(ox + x * S, oy + y * S)
    local b = vec2(ox + (x + w) * S, oy + (y + h) * S)
    if fill then dl:AddRectFilled(a, b, fill, 8 * S) end
    if border and has("GetWindowDrawList") then
        -- thick border made of filled strips (works without AddRect)
        local t = math.max(1, 3 * S)
        local x1, y1 = ox + x * S, oy + y * S
        local x2, y2 = ox + (x + w) * S, oy + (y + h) * S
        dl:AddRectFilled(vec2(x1, y1), vec2(x2, y1 + t), border)
        dl:AddRectFilled(vec2(x1, y2 - t), vec2(x2, y2), border)
        dl:AddRectFilled(vec2(x1, y1), vec2(x1 + t, y2), border)
        dl:AddRectFilled(vec2(x2 - t, y1), vec2(x2, y2), border)
    end
end

-- size = text height in virtual pixels, maxW = shrink to fit
local function label(x, y, str, color, size, align, maxW)
    local scale = 1
    local width = #str * 7
    if has("SetWindowFontScale") then
        scale = math.max(0.5, size * S / 13)
        if maxW and width * scale > maxW * S then
            scale = maxW * S / width
        end
        ImGui.SetWindowFontScale(scale)
    end
    local px, py = ox + x * S, oy + y * S
    if align == "center" then px = px - width * scale / 2 end
    dl:AddText(vec2(px, py - 13 * scale / 2), color, str)
    if has("SetWindowFontScale") then ImGui.SetWindowFontScale(1) end
end

local function button(id, x, y, w, h, str, fill, border, size)
    box(x, y, w, h, fill or C.btn, border or C.cyan)
    label(x + w / 2, y + h / 2, str, C.white, size or 24, "center", w - 16)
    ImGui.SetCursorPos(vec2(lx + x * S, ly + y * S))
    if ImGui.InvisibleButton("##bj_" .. id, vec2(w * S, h * S)) then
        run(id)
    end
end

local function panel(x, y, w, h, title, center)
    box(x - 4, y - 4, w + 8, h + 8, C.glow)
    box(x, y, w, h, C.panel, C.blue)
    if center then
        label(x + w / 2, y + 28, title, C.white, 30, "center", w - 20)
    else
        label(x + 20, y + 24, title, C.white, 25, nil, w - 30)
    end
    box(x + 14, y + 46, w - 28, 3, C.blue)
end

local function crown(x, y)
    box(x, y + 45, 90, 16, C.cyan)
    box(x, y + 8, 14, 40, C.blue)
    box(x + 38, y - 4, 14, 52, C.cyan)
    box(x + 76, y + 8, 14, 40, C.blue)
    box(x + 19, y + 30, 14, 18, C.blue)
    box(x + 57, y + 30, 14, 18, C.blue)
end

local function stateColor(state)
    if state == "WIN" then return C.green end
    if state == "LOSE" then return C.red end
    if state == "DRAW" then return C.yellow end
    return C.cyan
end

local function playerPanel(side, x, title, areaId, btnText)
    panel(x, 140, 492, 238, title, true)
    crown(x + 35, 230)
    local state = playerState(side)
    label(x + 180, 222, "SCORE : " .. BJ[side].score, C.cyan, 36, nil, 290)
    label(x + 180, 268, "AREA X : " ..
        tostring(BJ[side].centerX or "NOT SET"), C.white, 26, nil, 290)
    label(x + 180, 300, state, stateColor(state), 24)
    button(areaId, x + 30, 322, 432, 44, btnText)
end

local function drawDashboard()
    box(0, 0, 1672, 941, C.bg, C.blue)

    -- header
    box(440, 10, 795, 112, C.panel, C.blue)
    label(836, 52, "SCRIPT BLACK JACK", C.cyan, 62, "center", 760)
    label(836, 102, "By KingDeez", C.white, 30, "center")
    crown(330, 34)
    crown(1252, 34)
    button("hide", 1415, 22, 125, 48, "F1 - Hide")
    button("minimize", 1562, 22, 42, 48, UI.minimized and "+" or "-")
    button("hide_x", 1610, 22, 42, 48, "X")
    if UI.minimized then return end

    playerPanel("left", 16, "LEFT PLAYER", "left_area", "SET LEFT AREA")
    playerPanel("right", 1164, "RIGHT PLAYER", "right_area", "SET RIGHT AREA")

    -- result
    panel(526, 140, 620, 208, "BLACKJACK RESULT", true)
    local res = resultText()
    local color = C.green
    if res == "DRAW" then color = C.yellow end
    label(836, 250, res, color, 72, "center", 580)
    label(836, 320, "TARGET : " .. BJ.target, C.cyan, 30, "center")

    -- gems scanner
    panel(16, 394, 560, 145, "GEMS SCANNER")
    local ready = BJ.initialized and "READY" or "STARTING"
    if not BJ.autoScan then ready = "OFF" end
    label(45, 466, "Status : " .. ready, C.green, 24)
    label(45, 505, "Gems ID : " .. BJ.gemsID, C.white, 24)
    button("send_gems", 335, 448, 220, 76, "SEND GEMS STATUS")

    -- total bet
    panel(594, 394, 452, 145, "TOTAL BET", true)
    label(820, 468, BJ.totalBet .. " WL VALUE", C.yellow, 32, "center", 420)
    label(820, 512, formatLocks(BJ.totalBet), C.white, 24, "center", 420)

    -- tax & payout
    panel(1064, 394, 592, 145, "TAX & PAYOUT")
    label(1090, 466, "Tax 5% : " .. getTax() .. " WL", C.yellow, 24, nil, 320)
    label(1090, 498, "Payout : " .. getPayout() .. " WL", C.yellow, 24, nil, 320)
    label(1090, 525, formatLocks(getPayout()), C.white, 18, nil, 320)
    button("payout_locks", 1432, 448, 205, 76, "PAYOUT LOCKS")

    -- bet locations
    panel(16, 555, 448, 210, "BET LOCATIONS")
    label(40, 632, "BET LEFT : " .. locText(BJ.betLeft), C.white, 23, nil, 295)
    button("bet_left", 348, 612, 92, 40, "SET")
    label(40, 680, "BET RIGHT : " .. locText(BJ.betRight), C.white, 23, nil, 295)
    button("bet_right", 348, 660, 92, 40, "SET")
    button("reset_bet_loc", 36, 710, 405, 42, "RESET BET LOCATIONS")

    -- take bet
    panel(480, 555, 348, 210, "TAKE BET STATUS", true)
    label(654, 625, BJ.takeStatus, C.green, 27, "center", 320)
    button("take_bet", 500, 648, 312, 52, "TAKE BET", C.greenDark, C.green, 30)
    label(654, 722, "LEFT DETECTED : " .. BJ.takeLeftBefore, C.white, 19, "center")
    label(654, 746, "RIGHT DETECTED : " .. BJ.takeRightBefore, C.white, 19, "center")

    -- payout locations
    panel(846, 555, 438, 210, "PAYOUT LOCATIONS")
    label(866, 632, "PAYOUT LEFT : " .. locText(BJ.payoutLeft), C.white, 22, nil, 305)
    button("pay_left_loc", 1180, 612, 84, 40, "SET")
    label(866, 680, "PAYOUT RIGHT : " .. locText(BJ.payoutRight), C.white, 22, nil, 305)
    button("pay_right_loc", 1180, 660, 84, 40, "SET")
    button("reset_pay_loc", 866, 710, 398, 42, "RESET PAYOUT LOCATIONS")

    -- payout status
    panel(1302, 555, 354, 210, "PAYOUT STATUS", true)
    label(1479, 640, BJ.payoutStatus, C.purple, 30, "center", 330)
    button("pay_left", 1316, 680, 158, 70, "PAYOUT LEFT", C.purpleDark, C.purple)
    button("pay_right", 1486, 680, 158, 70, "PAYOUT RIGHT", C.purpleDark, C.purple)

    -- bottom bar
    button("reset_score", 152, 778, 270, 68, "RESET SCORE", nil, nil, 26)
    button("reset_bet", 446, 778, 242, 68, "RESET BET", nil, nil, 26)
    button("reset_area", 716, 778, 246, 68, "RESET AREA", nil, nil, 26)
    button("reset_all", 992, 778, 240, 68, "RESET ALL", nil, nil, 26)
    button("hide_bottom", 1258, 778, 270, 68, "HIDE GUI - F1",
        C.purpleDark, C.purple, 26)

    box(490, 882, 692, 46, C.panel, C.blue)
    label(836, 905, "BOTHAX CREATIVE PS", C.cyan, 27, "center")
end

ACTIONS.hide_x = ACTIONS.hide
ACTIONS.hide_bottom = ACTIONS.hide

local function dashboardWidth()
    if UI.width then return UI.width end
    local ok, w = pcall(function()
        local size = ImGui.GetIO().DisplaySize
        return math.min(size.x * 0.82, size.y * 0.85 * 1672 / 941)
    end)
    if ok and type(w) == "number" and w > 300 then return w end
    return 900
end

local function drawNeonBody()
    local width = dashboardWidth()
    S = width / 1672
    ox, oy = xy(ImGui.GetCursorScreenPos())
    lx, ly = xy(ImGui.GetCursorPos())
    dl = ImGui.GetWindowDrawList()
    drawDashboard()
    -- reserve the canvas size so the window can scroll/resize correctly
    if has("Dummy") then
        ImGui.SetCursorPos(vec2(lx, ly))
        ImGui.Dummy(vec2(width, (UI.minimized and 130 or 941) * S))
    end
end

-- ==========================================================
-- MODE 2: BASIC IMGUI
-- ==========================================================

local function btn(text, id)
    if ImGui.Button(text) then run(id) end
end

local function same()
    if has("SameLine") then ImGui.SameLine() end
end

local function line()
    if has("Separator") then ImGui.Separator()
    else ImGui.Text("------------------------------") end
end

local function drawBasicBody()
    local T = ImGui.Text
    T("SCRIPT BLACK JACK  -  By KingDeez")
    btn("F1 - HIDE", "hide"); same()
    btn(UI.minimized and "MAXIMIZE" or "MINIMIZE", "minimize")
    if UI.minimized then return end
    line()
    T("LEFT PLAYER  | SCORE: " .. BJ.left.score .. " | AREA X: " ..
        tostring(BJ.left.centerX or "NOT SET") .. " | " .. playerState("left"))
    btn("SET LEFT AREA", "left_area")
    T("RIGHT PLAYER | SCORE: " .. BJ.right.score .. " | AREA X: " ..
        tostring(BJ.right.centerX or "NOT SET") .. " | " .. playerState("right"))
    btn("SET RIGHT AREA", "right_area")
    line()
    T("BLACKJACK RESULT: " .. resultText() .. "  (TARGET " .. BJ.target .. ")")
    line()
    T("GEMS SCANNER: " .. (BJ.initialized and "READY" or "STARTING") ..
        " | Gems ID: " .. BJ.gemsID)
    btn("SEND GEMS STATUS", "send_gems")
    line()
    T("TOTAL BET: " .. BJ.totalBet .. " WL VALUE | " .. formatLocks(BJ.totalBet))
    T("TAX 5%: " .. getTax() .. " WL | PAYOUT: " .. getPayout() .. " WL")
    T("PAYOUT LOCKS: " .. formatLocks(getPayout()))
    btn("PAYOUT LOCKS", "payout_locks")
    line()
    T("BET LEFT: " .. locText(BJ.betLeft) .. " | BET RIGHT: " .. locText(BJ.betRight))
    btn("SET BET LEFT", "bet_left"); same()
    btn("SET BET RIGHT", "bet_right"); same()
    btn("RESET BET LOCATIONS", "reset_bet_loc")
    T("TAKE BET STATUS: " .. BJ.takeStatus)
    T("LEFT DETECTED: " .. BJ.takeLeftBefore ..
        " | RIGHT DETECTED: " .. BJ.takeRightBefore)
    btn("TAKE BET", "take_bet")
    line()
    T("PAYOUT LEFT: " .. locText(BJ.payoutLeft) ..
        " | PAYOUT RIGHT: " .. locText(BJ.payoutRight))
    btn("SET PAYOUT LEFT", "pay_left_loc"); same()
    btn("SET PAYOUT RIGHT", "pay_right_loc"); same()
    btn("RESET PAYOUT LOCATIONS", "reset_pay_loc")
    T("PAYOUT STATUS: " .. BJ.payoutStatus)
    btn("PAYOUT LEFT", "pay_left"); same()
    btn("PAYOUT RIGHT", "pay_right")
    line()
    btn("RESET SCORE", "reset_score"); same()
    btn("RESET BET", "reset_bet"); same()
    btn("RESET AREA", "reset_area"); same()
    btn("RESET ALL", "reset_all")
    T("BOTHAX CREATIVE PS")
end

-- ==========================================================
-- MODE 2 STYLED: neon panels without DrawList
-- Uses BeginChild + PushStyleColor when the proxy has them.
-- ==========================================================

local SCALE = 1.0 -- change to 1.2 / 0.9 if the window is too small / big
local pushed = 0

local function vec4(r, g, b, a)
    local ctor = ImVec4 or lookup(ImGui, "ImVec4")
    return ctor(r / 255, g / 255, b / 255, (a or 255) / 255)
end

-- Dear ImGui colour indexes, used if the enum is not exposed
local COL_ID = {
    Text = 0, WindowBg = 2, ChildBg = 3, Border = 5,
    TitleBg = 10, TitleBgActive = 11, TitleBgCollapsed = 12,
    Button = 21, ButtonHovered = 22, ButtonActive = 23
}

local function push(name, r, g, b, a)
    if not (has("PushStyleColor") and has("PopStyleColor")) then
        return false
    end
    local ok = pcall(function()
        local enum = lookup(ImGui, "Col")
        local id = (enum and lookup(enum, name)) or
            _G["ImGuiCol_" .. name] or COL_ID[name]
        ImGui.PushStyleColor(id, vec4(r, g, b, a))
    end)
    if ok then pushed = pushed + 1 end
    return ok
end

local function pop(n)
    for _ = 1, n do
        ImGui.PopStyleColor()
        pushed = pushed - 1
    end
end

local function popTo(mark)
    pop(pushed - mark)
end

local function colored(str, r, g, b)
    local mark = pushed
    if push("Text", r, g, b) then
        ImGui.Text(str)
        popTo(mark)
    elseif not (has("TextColored", "CalcTextSize") and
        pcall(function() ImGui.TextColored(vec4(r, g, b), str) end)) then
        ImGui.Text(str)
    end
end

local function cyan(s) colored(s, 0, 224, 255) end
local function green(s) colored(s, 70, 255, 90) end
local function yellow(s) colored(s, 255, 230, 50) end
local function purple(s) colored(s, 190, 120, 255) end

local K = 0.5 * SCALE          -- reference image (1672 x 941) -> screen
local baseX, baseY = 0, 0      -- origin of the current window / child
local panelX, panelY = 0, 0    -- reference position of the current panel
local uid = 0

local function at(x, y)
    ImGui.SetCursorPos(vec2(baseX + (x - panelX) * K, baseY + (y - panelY) * K))
end

local COLOR = {
    white = {235, 245, 255}, cyan = {0, 224, 255}, blue = {0, 120, 255},
    dblue = {8, 62, 200}, navy = {10, 34, 100}, green = {70, 255, 90},
    dgreen = {25, 160, 45}, yellow = {255, 225, 50}, red = {255, 70, 90},
    purple = {175, 90, 255}, dpurple = {75, 30, 160}, cloud = {16, 60, 170},
    cloud2 = {30, 95, 215}, black = {3, 6, 20}
}

-- coloured block (not clickable)
local function block(x, y, w, h, name)
    local c = COLOR[name]
    local mark = pushed
    push("Button", c[1], c[2], c[3])
    push("ButtonHovered", c[1], c[2], c[3])
    push("ButtonActive", c[1], c[2], c[3])
    uid = uid + 1
    at(x, y)
    ImGui.Button("##d" .. uid, vec2(math.max(1, w * K), math.max(1, h * K)))
    popTo(mark)
end

local function frame(x, y, w, h, name)
    block(x, y, w, 4, name)
    block(x, y + h - 4, w, 4, name)
    block(x, y + 4, 4, h - 8, name)
    block(x + w - 4, y + 4, 4, h - 8, name)
end

local function textWidth(s)
    if has("CalcTextSize") then
        local ok, w = pcall(function()
            local a, b = ImGui.CalcTextSize(s)
            return (xy(a, b))
        end)
        if ok and type(w) == "number" then return w end
    end
    return #s * 7
end

local function write(x, y, s, name, centered)
    local c = COLOR[name or "white"]
    if centered then x = x - textWidth(s) / 2 / K end
    at(x, y)
    colored(s, c[1], c[2], c[3])
end

-- ---------- pixel font and pixel art ----------
local FONT = {
    A="01110,10001,10001,11111,10001,10001,10001",
    B="11110,10001,10001,11110,10001,10001,11110",
    C="01111,10000,10000,10000,10000,10000,01111",
    D="11110,10001,10001,10001,10001,10001,11110",
    E="11111,10000,10000,11110,10000,10000,11111",
    F="11111,10000,10000,11110,10000,10000,10000",
    G="01111,10000,10000,10111,10001,10001,01111",
    H="10001,10001,10001,11111,10001,10001,10001",
    I="11111,00100,00100,00100,00100,00100,11111",
    J="00111,00010,00010,00010,00010,10010,01100",
    K="10001,10010,10100,11000,10100,10010,10001",
    L="10000,10000,10000,10000,10000,10000,11111",
    N="10001,11001,11001,10101,10011,10011,10001",
    P="11110,10001,10001,11110,10000,10000,10000",
    R="11110,10001,10001,11110,10100,10010,10001",
    S="01111,10000,10000,01110,00001,00001,11110",
    T="11111,00100,00100,00100,00100,00100,00100",
    W="10001,10001,10001,10101,10101,11011,10001",
    ["0"]="01110,10001,10011,10101,11001,10001,01110",
    ["1"]="00100,01100,00100,00100,00100,00100,01110",
    ["2"]="01110,10001,00001,00010,00100,01000,11111",
    ["3"]="11110,00001,00001,01110,00001,00001,11110",
    ["4"]="00010,00110,01010,10010,11111,00010,00010",
    ["5"]="11111,10000,11110,00001,00001,10001,01110",
    ["6"]="01110,10000,10000,11110,10001,10001,01110",
    ["7"]="11111,00001,00010,00100,01000,01000,01000",
    ["8"]="01110,10001,10001,01110,10001,10001,01110",
    ["9"]="01110,10001,10001,01111,00001,00001,01110",
    ["."]="00000,00000,00000,00000,00000,01100,01100",
    [" "]="00000,00000,00000,00000,00000,00000,00000"
}

local ART = {
    crown  = "000010000,100111001,110111011,111111111,111111111,000000000,111111111",
    gem    = "0011100,0111110,1111111,0111110,0011100,0001000",
    lock   = "0011100,0100010,0100010,1111111,1110111,1110111,1111111",
    paper  = "1111100,1000110,1011001,1000001,1011101,1000001,1111111",
    dice   = "1111111,1011101,1111111,1110111,1111111,1011101,1111111",
    play   = "1100000,1111000,1111110,1111111,1111110,1111000,1100000",
    gift   = "0110110,0011100,1111111,1110111,0110110,0110110,0111110",
    star   = "0001000,0011100,1111111,0111110,0011100,0110110,0100010",
    pagoda = "00000100000,00011111000,01111111110,00010101000,00111111100,11111111111,00101010100,00111111100,00100100100",
    bird   = "110000000011,011100001110,000111111000,000011110000,000001100000"
}

local function pixels(x, y, pattern, size, name)
    local row = 0
    for bits in pattern:gmatch("[01]+") do
        local from = 1
        while true do
            local a, b = bits:find("1+", from)
            if not a then break end
            block(x + (a - 1) * size, y + row * size,
                (b - a + 1) * size, size, name)
            from = b + 1
        end
        row = row + 1
    end
end

-- big pixel text, cx = centre
local function big(cx, y, s, size, name)
    local x = cx - (#s * 6 - 1) * size / 2
    for ch in s:gmatch(".") do
        if FONT[ch] then pixels(x, y, FONT[ch], size, name) end
        x = x + 6 * size
    end
end

local function nbtn(id, x, y, w, h, text, fill, edge)
    fill, edge = fill or "dblue", edge or "cyan"
    frame(x - 3, y - 3, w + 6, h + 6, edge)
    local c, e = COLOR[fill], COLOR[edge]
    local mark = pushed
    push("Button", c[1], c[2], c[3])
    push("ButtonHovered", e[1], e[2], e[3], 150)
    push("ButtonActive", e[1], e[2], e[3])
    push("Text", 255, 255, 255)
    at(x + 1, y + 1)
    local clicked = ImGui.Button(text .. "##bj_" .. id,
        vec2((w - 2) * K, (h - 2) * K))
    popTo(mark)
    if clicked then run(id) end
end

-- panel = child window at an exact position with a neon frame
local function card(id, x, y, w, h, title, centered, body)
    at(x, y)
    local oldX, oldY = baseX, baseY
    local began = pcall(function()
        ImGui.BeginChild("bj_" .. id, vec2(w * K, h * K), false)
    end)
    if not began then error("BeginChild not usable") end

    local mark = pushed
    local ok, err = pcall(function()
        baseX, baseY, panelX, panelY = 0, 0, x, y
        frame(x, y, w, h, "blue")
        block(x + 4, y + 4, 40, 5, "cyan")
        block(x + w - 44, y + h - 9, 40, 5, "cyan")
        if centered then
            write(x + w / 2, y + 14, title, "white", true)
        else
            write(x + 76, y + 14, title, "white")
        end
        block(x + 14, y + 44, w - 28, 3, "navy")
        body()
    end)
    popTo(mark)
    baseX, baseY, panelX, panelY = oldX, oldY, 0, 0
    ImGui.EndChild()
    if not ok then error(err, 0) end
end

local function cloud(x, y)
    block(x + 30, y, 80, 34, "cloud2")
    block(x, y + 22, 90, 36, "cloud")
    block(x + 70, y + 16, 100, 42, "cloud")
    block(x + 40, y + 44, 190, 24, "cloud2")
end

local function playerCard(side, x, title)
    card(side, x, 138, 490, 240, title, true, function()
        pixels(x + 34, 216, ART.crown, 11, "cyan")
        write(x + 175, 212, "SCORE :")
        big(x + 340, 204, tostring(BJ[side].score), 5, "cyan")
        write(x + 175, 250, "AREA X : " ..
            tostring(BJ[side].centerX or "NOT SET"))
        local state = playerState(side)
        local color = "cyan"
        if state == "WIN" then color = "green"
        elseif state == "LOSE" then color = "red"
        elseif state == "DRAW" then color = "yellow" end
        write(x + 175, 282, state, color)
        nbtn(side .. "_area", x + 30, 318, 430, 42,
            "SET " .. string.upper(side) .. " AREA")
    end)
end

local function styledContent()
    uid = 0
    baseX, baseY = xy(ImGui.GetCursorPos())
    panelX, panelY = 0, 0

    cloud(0, 12)
    cloud(70, 64)

    -- header
    frame(440, 8, 794, 116, "blue")
    block(470, 118, 180, 6, "cyan")
    block(1022, 118, 180, 6, "cyan")
    big(837, 24, "SCRIPT BLACK JACK", 6, "cyan")
    write(837, 82, "By KingDeez", "white", true)
    pixels(326, 36, ART.crown, 10, "cyan")
    pixels(1260, 36, ART.crown, 10, "cyan")
    nbtn("hide", 1418, 24, 124, 44, "F1 - Hide")
    nbtn("minimize", 1562, 24, 40, 44, UI.minimized and "+" or "-")
    nbtn("hide_x", 1610, 24, 40, 44, "X")
    if UI.minimized then return end
    cloud(1420, 70)

    playerCard("left", 16, "LEFT PLAYER")
    playerCard("right", 1166, "RIGHT PLAYER")

    card("result", 524, 138, 624, 212, "BLACKJACK RESULT", true, function()
        local res = resultText()
        local color = "green"
        if res == "DRAW" then color = "yellow" end
        big(836, 210, res, 8, color)
        write(836, 298, "TARGET : " .. BJ.target, "cyan", true)
        block(560, 312, 130, 6, "cyan")
        block(982, 312, 130, 6, "cyan")
    end)

    card("gems", 16, 394, 562, 147, "GEMS SCANNER", false, function()
        pixels(36, 404, ART.gem, 6, "cyan")
        block(46, 460, 18, 18, "green")
        write(76, 456, "Status : " ..
            (BJ.initialized and "READY" or "STARTING"), "green")
        write(76, 498, "Gems ID : " .. BJ.gemsID)
        nbtn("send_gems", 334, 448, 220, 76, "SEND\nGEMS STATUS")
    end)

    card("total", 592, 394, 456, 147, "TOTAL BET", true, function()
        pixels(618, 458, ART.lock, 9, "yellow")
        write(850, 458, BJ.totalBet .. " WL VALUE", "yellow", true)
        write(850, 500, formatLocks(BJ.totalBet), "white", true)
    end)

    card("tax", 1062, 394, 594, 147, "TAX & PAYOUT", false, function()
        pixels(1082, 402, ART.paper, 5, "white")
        pixels(1090, 458, ART.paper, 9, "white")
        write(1176, 452, "Tax 5% : " .. getTax() .. " WL", "yellow")
        write(1176, 482, "Payout : " .. getPayout() .. " WL", "yellow")
        write(1176, 510, (formatLocks(getPayout()):gsub(" | ", " "):gsub(" BGL", "BGL"):gsub(" DL", "DL"):gsub(" WL", "WL")))
        nbtn("payout_locks", 1436, 448, 200, 76, "PAYOUT\nLOCKS")
    end)

    card("bet", 16, 555, 446, 212, "BET LOCATIONS", false, function()
        pixels(32, 564, ART.dice, 5, "white")
        write(36, 620, "BET LEFT : " .. locText(BJ.betLeft))
        nbtn("bet_left", 348, 612, 90, 38, "SET")
        write(36, 668, "BET RIGHT : " .. locText(BJ.betRight))
        nbtn("bet_right", 348, 660, 90, 38, "SET")
        nbtn("reset_bet_loc", 36, 712, 402, 40, "RESET BET LOCATIONS")
    end)

    card("take", 478, 555, 350, 212, "TAKE BET STATUS", false, function()
        pixels(494, 564, ART.play, 5, "green")
        write(653, 612, BJ.takeStatus, "green", true)
        nbtn("take_bet", 500, 646, 306, 50, "> TAKE BET", "dgreen", "green")
        write(653, 708, "LEFT DETECTED : " .. BJ.takeLeftBefore, "white", true)
        write(653, 736, "RIGHT DETECTED : " .. BJ.takeRightBefore, "white", true)
    end)

    card("payloc", 844, 555, 442, 212, "PAYOUT LOCATIONS", false, function()
        pixels(860, 564, ART.gift, 5, "red")
        write(860, 620, "PAYOUT LEFT : " .. locText(BJ.payoutLeft))
        nbtn("pay_left_loc", 1196, 612, 72, 38, "SET")
        write(860, 668, "PAYOUT RIGHT : " .. locText(BJ.payoutRight))
        nbtn("pay_right_loc", 1196, 660, 72, 38, "SET")
        nbtn("reset_pay_loc", 866, 712, 398, 40, "RESET PAYOUT LOCATIONS")
    end)

    card("status", 1302, 555, 354, 212, "PAYOUT STATUS", false, function()
        pixels(1318, 564, ART.star, 5, "yellow")
        write(1479, 620, BJ.payoutStatus, "purple", true)
        nbtn("pay_left", 1318, 678, 154, 72, "PAYOUT\n LEFT",
            "dpurple", "purple")
        nbtn("pay_right", 1486, 678, 154, 72, "PAYOUT\n RIGHT",
            "dpurple", "purple")
    end)

    -- bottom bar
    nbtn("reset_score", 154, 784, 264, 60, "RESET SCORE")
    nbtn("reset_bet", 448, 784, 236, 60, "RESET BET")
    nbtn("reset_area", 718, 784, 240, 60, "RESET AREA")
    nbtn("reset_all", 994, 784, 234, 60, "RESET ALL")
    nbtn("hide_bottom", 1262, 784, 262, 60, "HIDE GUI - F1",
        "dpurple", "purple")

    pixels(30, 800, ART.pagoda, 10, "cloud2")
    pixels(1548, 790, ART.bird, 5, "cloud2")
    pixels(1590, 835, ART.bird, 4, "cloud2")
    cloud(0, 870)
    cloud(200, 872)
    cloud(1210, 872)
    cloud(1420, 868)

    frame(490, 884, 694, 48, "blue")
    write(837, 896, "BOTHAX  CREATIVE  PS", "cyan", true)
    block(510, 906, 100, 4, "cyan")
    block(1064, 906, 100, 4, "cyan")
end

local function canStyle()
    return has("BeginChild") and has("EndChild") and has("SetCursorPos")
        and has("GetCursorPos")
        and (ImVec2 or lookup(ImGui, "ImVec2")) ~= nil
        and (ImVec4 or lookup(ImGui, "ImVec4")) ~= nil
end

-- neon colours for the window itself (pushed before Begin)
local function pushTheme()
    push("WindowBg", 3, 6, 20, 245)
    push("ChildBg", 8, 14, 38, 255)
    push("Border", 0, 140, 255, 255)
    push("TitleBg", 8, 40, 120)
    push("TitleBgActive", 10, 70, 190)
    push("TitleBgCollapsed", 8, 40, 120)
    push("Button", 8, 58, 190)
    push("ButtonHovered", 0, 140, 255)
    push("ButtonActive", 0, 200, 255)
end

local styleBroken = false

local function drawStyled()
    if UI.dirtySize and has("SetNextWindowSize") then
        pcall(function()
            local h = UI.minimized and 140 or 941
            ImGui.SetNextWindowSize(vec2(1672 * K + 16, h * K + 40))
        end)
        UI.dirtySize = false
    end

    local mark = pushed
    pushTheme()
    ImGui.Begin("SCRIPT BLACK JACK##styled")
    local ok, err = pcall(styledContent)
    ImGui.End()
    popTo(mark)

    if not ok then
        styleBroken = true
        msg("NEON STYLE OFF: " .. tostring(err))
    end
end

-- ==========================================================
-- MODE 3: GROWTOPIA DIALOG (documented SendVariantList)
-- ==========================================================

openDialog = function()
    local d = {
        "set_default_color|`o",
        "set_border_color|0,200,255,255",
        "set_bg_color|5,8,28,245",
        "add_label_with_icon|big|`cSCRIPT BLACK JACK|left|" .. BJ.bglID .. "|",
        "add_smalltext|`5By KingDeez|left|",
        "add_spacer|small|"
    }
    local function text(s) d[#d + 1] = "add_smalltext|" .. s .. "|left|" end
    local function add(id, s) d[#d + 1] = "add_button|" .. id .. "|" .. s .. "|noflags|0|0|" end
    local function gap() d[#d + 1] = "add_spacer|small|" end

    text("`9RESULT: `2" .. resultText() .. " `o(TARGET " .. BJ.target .. ")")
    text("LEFT: " .. BJ.left.score .. " | AREA X: " .. tostring(BJ.left.centerX or "NOT SET"))
    add("left_area", "`cSET LEFT AREA")
    text("RIGHT: " .. BJ.right.score .. " | AREA X: " .. tostring(BJ.right.centerX or "NOT SET"))
    add("right_area", "`cSET RIGHT AREA")
    gap()
    text("GEMS SCANNER: " .. (BJ.initialized and "READY" or "STARTING") .. " | ID " .. BJ.gemsID)
    add("send_gems", "SEND GEMS STATUS")
    gap()
    text("TOTAL BET: " .. BJ.totalBet .. " WL (" .. formatLocks(BJ.totalBet):gsub("|", "/") .. ")")
    text("TAX 5%: " .. getTax() .. " WL | PAYOUT: " .. getPayout() .. " WL")
    add("payout_locks", "PAYOUT LOCKS")
    gap()
    text("BET L: " .. locText(BJ.betLeft) .. " | BET R: " .. locText(BJ.betRight))
    add("bet_left", "SET BET LEFT")
    add("bet_right", "SET BET RIGHT")
    add("reset_bet_loc", "RESET BET LOCATIONS")
    text("TAKE BET: " .. BJ.takeStatus .. " | L " .. BJ.takeLeftBefore .. " / R " .. BJ.takeRightBefore)
    add("take_bet", "`2TAKE BET")
    gap()
    text("PAY L: " .. locText(BJ.payoutLeft) .. " | PAY R: " .. locText(BJ.payoutRight))
    add("pay_left_loc", "SET PAYOUT LEFT")
    add("pay_right_loc", "SET PAYOUT RIGHT")
    add("reset_pay_loc", "RESET PAYOUT LOCATIONS")
    text("PAYOUT STATUS: " .. BJ.payoutStatus)
    add("pay_left", "`5PAYOUT LEFT")
    add("pay_right", "`5PAYOUT RIGHT")
    gap()
    add("reset_score", "RESET SCORE")
    add("reset_bet", "RESET BET")
    add("reset_area", "RESET AREA")
    add("reset_all", "`4RESET ALL")
    add("refresh", "REFRESH")
    text("`cBOTHAX CREATIVE PS")
    d[#d + 1] = "end_dialog|bj_dash|Close||"
    d[#d + 1] = "add_quick_exit|"

    SendVariantList({
        [0] = "OnDialogRequest",
        [1] = table.concat(d, "\n") .. "\n"
    }, -1)
end

ACTIONS.refresh = function() end

-- ==========================================================
-- DRAW HOOK
-- ==========================================================

local function drawWindow(title, body)
    ImGui.Begin(title)
    local ok, err = pcall(body)
    ImGui.End() -- always closed, even if the body failed
    return ok, err
end

local function onDraw()
    scanGems()

    if not UI.mode then UI.mode = detectMode() end
    if UI.mode == 3 then return end

    local ok, err
    if not BJ.visible then
        ok, err = drawWindow("BJ", function() btn("SHOW BLACK JACK", "show") end)
    elseif UI.mode == 1 then
        if UI.dirtySize and has("SetNextWindowSize") then
            local width = dashboardWidth()
            local height = (UI.minimized and 130 or 941) * width / 1672
            pcall(function()
                ImGui.SetNextWindowSize(vec2(width + 20, height + 45))
            end)
            UI.dirtySize = false
        end
        ok, err = drawWindow("SCRIPT BLACK JACK", drawNeonBody)
    elseif canStyle() and not styleBroken then
        drawStyled()
        return
    else
        ok, err = drawWindow("SCRIPT BLACK JACK - BASIC", drawBasicBody)
    end

    if not ok then
        msg("GUI MODE " .. UI.mode .. " FAILED: " .. tostring(err))
        UI.mode = UI.mode + 1
        msg("SWITCHED TO MODE " .. UI.mode ..
            (UI.mode == 3 and " (TYPE /bj menu)" or ""))
    end
end

-- ==========================================================
-- COMMANDS AND DIALOG CLICKS
-- ==========================================================

local function printInfo()
    msg("GUI MODE: " .. tostring(UI.mode or detectMode()))
    local names = {
        "Begin", "End", "Text", "Button", "SameLine", "Separator",
        "GetWindowDrawList", "GetCursorScreenPos", "GetCursorPos",
        "SetCursorPos", "InvisibleButton", "SetWindowFontScale",
        "SetNextWindowSize", "GetIO", "Dummy",
        "BeginChild", "EndChild", "PushStyleColor", "PopStyleColor",
        "TextColored", "CalcTextSize"
    }
    for _, name in ipairs(names) do
        msg("ImGui." .. name .. " : " .. (has(name) and "`2YES" or "`4NO"))
    end
end

local function toggle()
    local mode = UI.mode or detectMode()
    if mode == 3 then
        openDialog()
    else
        BJ.visible = not BJ.visible
        UI.dirtySize = true
    end
end

local function processBjCommand(text)
    local cmd = text:lower():match("^%s*(.-)%s*$")
    if cmd == "/bj" then toggle()
    elseif cmd == "/bj menu" then openDialog()
    elseif cmd == "/bj info" then printInfo()
    else
        local n = cmd:match("^/bj mode ([123])$")
        if not n then return false end
        UI.mode = tonumber(n)
        BJ.visible = true
        UI.dirtySize = true
        msg("GUI MODE " .. n)
        if UI.mode == 3 then openDialog() end
    end
    return true
end

local function onSendPacket(packetType, packet)
    if packetType ~= 2 or type(packet) ~= "string" then
        return false
    end

    if packet:find("dialog_name|bj_dash", 1, true) then
        local id = packet:match("buttonClicked|([%w_]+)")
        if id and ACTIONS[id] then
            run(id)
            if RunDelayed then RunDelayed(300, openDialog) else openDialog() end
        end
        return true -- our local dialog is never sent to the server
    end

    local commandText = packet:match("action|input\n|?text|([^\n]+)")

    if commandText then
        if processBjCommand(commandText) then return true end
        if processDropCommand(commandText) then return true end
    end

    return false
end

-- ==========================================================
-- HOOKS
-- Two naming styles are registered. The first one that fires
-- is used and the other is ignored, so nothing runs twice.
--   "draw" / "onsendpacket" / "input"       (your old script)
--   "OnDraw" / "OnSendPacket" / "OnInput"   (community docs)
-- ==========================================================

local active = {}

local function only(kind, name, fn)
    return function(...)
        active[kind] = active[kind] or name
        if active[kind] ~= name then return false end
        return fn(...)
    end
end

local drawError

local function safeDraw()
    local ok, err = pcall(onDraw)
    if not ok and tostring(err) ~= drawError then
        drawError = tostring(err)
        msg("DRAW ERROR: " .. drawError)
    end
end

-- F1 = virtual key 112 (Windows only; on Android type /bj)
local function onInput(key)
    if key == 112 then
        toggle()
        return true
    end
    return false
end

local function hook(kind, name, label, fn)
    local ok, err = pcall(AddHook, name, label, only(kind, name, fn))
    if not ok then
        msg("HOOK " .. name .. " FAILED: " .. tostring(err))
    end
end

if RemoveHook then
    for label = 771001, 771003 do pcall(RemoveHook, label) end
end

-- old style first, with text labels like your original script
hook("packet", "onsendpacket", "BJ_PACKET", onSendPacket)
hook("draw", "draw", "BJ_DRAW", safeDraw)
hook("input", "input", "BJ_INPUT", onInput)

hook("packet", "OnSendPacket", 771002, onSendPacket)
hook("draw", "OnDraw", 771001, safeDraw)
hook("input", "OnInput", 771003, onInput)

-- if no window can be drawn, open the dialog GUI instead
local function checkGui()
    msg("DRAW HOOK: " .. (active.draw or "`4NOT FIRING"))
    printInfo()

    if not active.draw or UI.mode == 3 then
        msg("OPENING DIALOG GUI...")
        local ok, err = pcall(openDialog)
        if not ok then msg("DIALOG FAILED: " .. tostring(err)) end
    end
end

if RunDelayed then
    RunDelayed(2000, checkGui)
elseif RunThread then
    RunThread(function() Sleep(2000) checkGui() end)
else
    checkGui()
end

msg("SCRIPT BLACK JACK LOADED - By KingDeez")
msg("/bj = SHOW/HIDE | /bj menu | /bj info")
msg("/wl N = WORLD LOCK | /d N = DIAMOND LOCK | /bl N = BLUE GEM LOCK")
