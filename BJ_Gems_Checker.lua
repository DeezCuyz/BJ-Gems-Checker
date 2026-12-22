
-- ==========================================================
-- BJ GEMS CHECKER AUTO
-- BOTHAX CREATIVE PS
-- AUTO GEMS SCANNER + BLACKJACK
-- TOTAL GEMS SCANNER - BASELINE ROUND
-- SEPARATE BET & PAYOUT LOCATIONS
-- AUTO DROP COMMAND
-- GEMS PUBLIC CHAT - BOTH PLAYERS
-- NO BLACK BGL
-- ==========================================================

local BJ = {
    visible = true,
    autoScan = true,
    initialized = false,
    baselineReady = false,

    target = 21,
    gemsID = 112,

    dlID = 1796,
    bglID = 7188,
    wlID = 242,

    totalBet = 0,

    left = {
        score = 0,
        centerX = nil,
        baseline = 0,
        floorTotal = 0
    },

    right = {
        score = 0,
        centerX = nil,
        baseline = 0,
        floorTotal = 0
    },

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
    takeRightBefore = 0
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

    for _, item in pairs(inventory) do
        if item.id == id then
            return item.amount or 0
        end
    end

    return 0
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
-- GEMS SCANNER
-- READ OBJECT POSITION DIRECTLY AS TILE X
-- COUNT TOTAL AMOUNT, NOT OID
-- ==========================================================

local function getFloorGems()
    local objects = GetObjectList()

    local totals = {
        left = 0,
        right = 0
    }

    if not objects then
        return totals
    end

    for _, obj in pairs(objects) do
        if tonumber(obj.id) == BJ.gemsID and obj.pos then

            local amount = tonumber(obj.amount) or 0

            if amount > 0 then

                -- IMPORTANT:
                -- OBJECT POS X IS READ DIRECTLY
                -- DO NOT DIVIDE BY 32 HERE

                local tileX = math.floor(
                    tonumber(obj.pos.x) or 0
                )

                local owner = getOwner(tileX)

                if owner then
                    totals[owner] =
                        totals[owner] + amount
                end
            end
        end
    end

    return totals
end

-- ==========================================================
-- BASELINE SYSTEM
-- ==========================================================

local function captureBaseline()
    if not BJ.left.centerX or not BJ.right.centerX then
        BJ.baselineReady = false
        msg("SET BOTH PLAYER AREAS FIRST.")
        return false
    end

    local totals = getFloorGems()

    BJ.left.baseline = totals.left
    BJ.right.baseline = totals.right

    BJ.left.floorTotal = totals.left
    BJ.right.floorTotal = totals.right

    BJ.left.score = 0
    BJ.right.score = 0

    BJ.baselineReady = true
    BJ.initialized = true

    msg("ROUND BASELINE CAPTURED.")
    msg("LEFT BASELINE: " .. totals.left)
    msg("RIGHT BASELINE: " .. totals.right)

    return true
end

-- ==========================================================
-- SCAN GEMS
-- SCORE = FLOOR TOTAL - BASELINE
-- ==========================================================

local function scanGems()
    if not BJ.autoScan then
        return
    end

    if not BJ.left.centerX or not BJ.right.centerX then
        return
    end

    local totals = getFloorGems()

    if not BJ.baselineReady then
        BJ.left.baseline = totals.left
        BJ.right.baseline = totals.right

        BJ.left.floorTotal = totals.left
        BJ.right.floorTotal = totals.right

        BJ.left.score = 0
        BJ.right.score = 0

        BJ.baselineReady = true
        BJ.initialized = true

        msg("GEMS BASELINE READY.")
        return
    end

    BJ.left.floorTotal = totals.left
    BJ.right.floorTotal = totals.right

    BJ.left.score = math.max(
        0,
        totals.left - BJ.left.baseline
    )

    BJ.right.score = math.max(
        0,
        totals.right - BJ.right.baseline
    )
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

    if BJ.left.centerX and BJ.right.centerX then
        captureBaseline()
    end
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
        "|text|" .. chatMessage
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
        "item_count|" .. count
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

AddHook("onsendpacket", "BJ_AUTO_DROP_COMMAND",
    function(packetType, packet)

        if packetType ~= 2 or type(packet) ~= "string" then
            return false
        end

        local commandText = packet:match(
            "action|input\n|text|([^\n]+)"
        )

        if commandText and processDropCommand(commandText) then
            return true
        end

        return false
    end
)

-- ==========================================================
-- MOVEMENT
-- ==========================================================

local function moveToLocation(location, label, statusField)
    if not location then
        msg(label .. " LOCATION NOT SET.")
        return false
    end

    FindPath(location.x, location.y, 100)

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

    RunThread(function()
        takeBetWorker()
    end)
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

    BJ.payoutStatus = "DROP SENT - VERIFY"
    BJ.payoutDone = true
    BJ.payoutBusy = false

    msg("PAYOUT DROP REQUEST COMPLETED.")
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

    RunThread(function()
        payoutWorker(side)
    end)
end

-- ==========================================================
-- RESET FUNCTIONS
-- ==========================================================

local function resetScore()
    if not captureBaseline() then
        return
    end

    BJ.payoutDone = false
    BJ.payoutBusy = false
    BJ.payoutStatus = "WAITING"

    msg("SCORES RESET. NEW ROUND BASELINE SET.")
end

local function resetBet()
    BJ.totalBet = 0

    BJ.takeLeftBefore = 0
    BJ.takeRightBefore = 0

    BJ.takeDone = false
    BJ.takeBusy = false
    BJ.takeStatus = "WAITING"

    msg("BET DATA RESET.")
end

local function resetArea()
    BJ.left.centerX = nil
    BJ.right.centerX = nil

    BJ.baselineReady = false
    BJ.initialized = false

    BJ.left.baseline = 0
    BJ.right.baseline = 0

    BJ.left.floorTotal = 0
    BJ.right.floorTotal = 0

    BJ.left.score = 0
    BJ.right.score = 0

    msg("PLAYER AREAS RESET.")
end

local function resetAll()
    BJ.left.score = 0
    BJ.right.score = 0

    BJ.left.centerX = nil
    BJ.right.centerX = nil

    BJ.left.baseline = 0
    BJ.right.baseline = 0

    BJ.left.floorTotal = 0
    BJ.right.floorTotal = 0

    BJ.baselineReady = false
    BJ.initialized = false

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

    msg("ALL DATA RESET.")
end

-- ==========================================================
-- GUI
-- ==========================================================

AddHook("draw", "BJ_GEMS_CHECKER_AUTO", function()
    scanGems()

    if not BJ.visible then
        return
    end

    ImGui.Begin("BJ GEMS CHECKER AUTO")

    ImGui.Text("BOTHAX CREATIVE PS")
    ImGui.Separator()

    ImGui.Text("BLACKJACK RESULT: " .. result())
    ImGui.Text("TARGET: 21")
    ImGui.Separator()

    ImGui.Text("LEFT SCORE: " .. BJ.left.score)
    ImGui.Text("LEFT FLOOR: " .. BJ.left.floorTotal)
    ImGui.Text("LEFT BASELINE: " .. BJ.left.baseline)

    if ImGui.Button("SET LEFT AREA") then
        setArea("left")
    end

    ImGui.SameLine()

    ImGui.Text("AREA X: " ..
        tostring(BJ.left.centerX or "NOT SET"))

    ImGui.Separator()

    ImGui.Text("RIGHT SCORE: " .. BJ.right.score)
    ImGui.Text("RIGHT FLOOR: " .. BJ.right.floorTotal)
    ImGui.Text("RIGHT BASELINE: " .. BJ.right.baseline)

    if ImGui.Button("SET RIGHT AREA") then
        setArea("right")
    end

    ImGui.SameLine()

    ImGui.Text("AREA X: " ..
        tostring(BJ.right.centerX or "NOT SET"))

    ImGui.Separator()

    ImGui.Text("PUBLIC GEMS STATUS")

    if ImGui.Button("GEMS") then
        sendGemsStatus()
    end

    ImGui.Separator()

    ImGui.Text("BET LEFT LOCATION")

    if ImGui.Button("SET BET LEFT") then
        setLocation("betLeft", "BET LEFT")
    end

    ImGui.SameLine()

    ImGui.Text(
        BJ.betLeft and
        (BJ.betLeft.x .. ", " .. BJ.betLeft.y)
        or "NOT SET"
    )

    ImGui.Text("BET RIGHT LOCATION")

    if ImGui.Button("SET BET RIGHT") then
        setLocation("betRight", "BET RIGHT")
    end

    ImGui.SameLine()

    ImGui.Text(
        BJ.betRight and
        (BJ.betRight.x .. ", " .. BJ.betRight.y)
        or "NOT SET"
    )

    if ImGui.Button("RESET BET LOCATIONS") then
        resetBetLocations()
    end

    ImGui.Separator()

    ImGui.Text("PAYOUT LEFT LOCATION")

    if ImGui.Button("SET PAYOUT LEFT") then
        setLocation("payoutLeft", "PAYOUT LEFT")
    end

    ImGui.SameLine()

    ImGui.Text(
        BJ.payoutLeft and
        (BJ.payoutLeft.x .. ", " .. BJ.payoutLeft.y)
        or "NOT SET"
    )

    ImGui.Text("PAYOUT RIGHT LOCATION")

    if ImGui.Button("SET PAYOUT RIGHT") then
        setLocation("payoutRight", "PAYOUT RIGHT")
    end

    ImGui.SameLine()

    ImGui.Text(
        BJ.payoutRight and
        (BJ.payoutRight.x .. ", " .. BJ.payoutRight.y)
        or "NOT SET"
    )

    if ImGui.Button("RESET PAYOUT LOCATIONS") then
        resetPayoutLocations()
    end

    ImGui.Separator()

    ImGui.Text("TOTAL BET: " .. BJ.totalBet .. " WL VALUE")
    ImGui.Text("TOTAL BET LOCKS: " .. formatLocks(BJ.totalBet))
    ImGui.Text("TAX 5%: " .. getTax() .. " WL VALUE")
    ImGui.Text("PAYOUT: " .. getPayout() .. " WL VALUE")
    ImGui.Text("PAYOUT LOCKS: " .. formatLocks(getPayout()))

    ImGui.Separator()

    ImGui.Text("TAKE BET STATUS: " .. BJ.takeStatus)

    if ImGui.Button("TAKE BET") then
        startTakeBet()
    end

    ImGui.Text("LEFT DETECTED: " .. BJ.takeLeftBefore)
    ImGui.Text("RIGHT DETECTED: " .. BJ.takeRightBefore)

    ImGui.Separator()

    ImGui.Text("PAYOUT STATUS: " .. BJ.payoutStatus)

    if ImGui.Button("PAYOUT LEFT") then
        startPayout("left")
    end

    ImGui.SameLine()

    if ImGui.Button("PAYOUT RIGHT") then
        startPayout("right")
    end

    ImGui.Separator()

    if ImGui.Button("RESET SCORE") then
        resetScore()
    end

    ImGui.SameLine()

    if ImGui.Button("RESET BET") then
        resetBet()
    end

    if ImGui.Button("RESET AREA") then
        resetArea()
    end

    ImGui.SameLine()

    if ImGui.Button("RESET ALL") then
        resetAll()
    end

    ImGui.Separator()

    if ImGui.Button("HIDE GUI - F1") then
        BJ.visible = false
    end

    ImGui.End()
end)

-- ==========================================================
-- F1 HIDE / SHOW GUI
-- ==========================================================

AddHook("input", "BJ_GEMS_F1", function(key)
    if key == 112 then
        BJ.visible = not BJ.visible
        return true
    end

    return false
end)

-- ==========================================================
-- START MESSAGE
-- ==========================================================

msg("BJ GEMS CHECKER AUTO LOADED.")
msg("TOTAL GEMS BASELINE SCANNER READY.")
msg("OBJECT POS X READ DIRECTLY.")
msg("NO BLACK BGL FEATURES.")
msg("BET LEFT / RIGHT LOCATIONS READY.")
msg("PAYOUT LEFT / RIGHT LOCATIONS READY.")
msg("GEMS PUBLIC CHAT READY.")
msg("AUTO DROP COMMAND READY.")
msg("/wl N = WORLD LOCK.")
msg("/d N = DIAMOND LOCK.")
msg("/bl N = BLUE GEM LOCK.")
msg("PLAYER UNDER 21 HAS PRIORITY.")
msg("F1 = HIDE / SHOW GUI.")
