-- BJ GEMS CHECKER
-- Bothax Creative PS
-- Player 1 = LEFT
-- Player 2 = RIGHT
-- Gems ID = 112
-- Area otomatis: 3 tile (X-1 sampai X+1)

local BJ = {
    visible = true,
    autoScan = true,
    initialized = false,
    target = 21,
    gemsID = 112,

    left = {
        score = 0,
        bet = 0,
        centerX = nil
    },

    right = {
        score = 0,
        bet = 0,
        centerX = nil
    },

    seen = {}
}

-- =====================================
-- MESSAGE
-- =====================================

local function msg(text)
    LogToConsole("`9[BJ GEMS] `w" .. tostring(text))
end

-- =====================================
-- PLAYER POSITION
-- =====================================

local function getPlayerTile()
    if not GetLocal then return nil end

    local player = GetLocal()
    if not player or not player.pos then
        return nil
    end

    return math.floor(player.pos.x / 32)
end

-- =====================================
-- AREA SETUP
-- =====================================

local function setArea(side)
    local x = getPlayerTile()

    if not x then
        msg("Gagal membaca posisi player!")
        return
    end

    BJ[side].centerX = x

    msg(
        string.upper(side) ..
        " AREA SET: X " ..
        (x - 1) .. " - " .. (x + 1)
    )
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

    if leftArea and rightArea then
        return nil
    elseif leftArea then
        return "left"
    elseif rightArea then
        return "right"
    end

    return nil
end

-- =====================================
-- WINNER SYSTEM
-- =====================================

local function result()
    local leftScore = BJ.left.score
    local rightScore = BJ.right.score

    local leftBust = leftScore > BJ.target
    local rightBust = rightScore > BJ.target

    -- Pemain yang tidak melewati 21 diprioritaskan
    if not leftBust and rightBust then
        return "LEFT WIN"
    elseif leftBust and not rightBust then
        return "RIGHT WIN"
    end

    -- Jika status sama, bandingkan jarak ke 21
    local leftDistance = math.abs(BJ.target - leftScore)
    local rightDistance = math.abs(BJ.target - rightScore)

    if leftDistance < rightDistance then
        return "LEFT WIN"
    elseif rightDistance < leftDistance then
        return "RIGHT WIN"
    else
        return "DRAW"
    end
end

-- =====================================
-- MANUAL SCORE
-- =====================================

local function addManual(side, amount)
    BJ[side].score = BJ[side].score + amount

    msg(
        string.upper(side) ..
        " +" .. amount ..
        " | SCORE: " .. BJ[side].score
    )
end

-- =====================================
-- OBJECT SCANNER
-- =====================================

local function scanGems()
    if not BJ.autoScan then return end
    if not GetObjectList then return end

    local success, objects = pcall(GetObjectList)

    if not success or type(objects) ~= "table" then
        return
    end

    -- Scan pertama hanya menyimpan object lama
    if not BJ.initialized then
        for _, obj in pairs(objects) do
            if obj and obj.id == BJ.gemsID and obj.oid then
                BJ.seen[obj.oid] = true
            end
        end

        BJ.initialized = true
        msg("Scanner aktif. Object lama diabaikan.")
        return
    end

    for _, obj in pairs(objects) do
        if obj and obj.id == BJ.gemsID and obj.oid and obj.pos then

            local oid = obj.oid

            if not BJ.seen[oid] then
                BJ.seen[oid] = true

                local amount = tonumber(obj.amount) or 0
                local x = math.floor(obj.pos.x / 32)

                local owner = getOwner(x)

                if owner and amount > 0 then
                    BJ[owner].score = BJ[owner].score + amount

                    msg(
                        string.upper(owner) ..
                        " GEM +" .. amount ..
                        " | TOTAL: " .. BJ[owner].score
                    )
                elseif amount > 0 then
                    msg("Gem di luar area: X " .. x)
                end
            end
        end
    end
end

-- =====================================
-- BET SYSTEM
-- =====================================

local function addBet(side, amount)
    BJ[side].bet = BJ[side].bet + amount

    msg(
        string.upper(side) ..
        " BET: " .. BJ[side].bet
    )
end

local function payout(side)
    msg(
        string.upper(side) ..
        " PAYOUT: " .. BJ[side].bet
    )

    BJ[side].bet = 0
end

-- =====================================
-- RESET SYSTEM
-- =====================================

local function resetScore()
    BJ.left.score = 0
    BJ.right.score = 0
    BJ.seen = {}
    BJ.initialized = false

    msg("Score dan scanner direset.")
end

local function resetBet()
    BJ.left.bet = 0
    BJ.right.bet = 0

    msg("Bet direset.")
end

local function resetArea()
    BJ.left.centerX = nil
    BJ.right.centerX = nil

    msg("Area direset.")
end

local function resetAll()
    BJ.left.score = 0
    BJ.right.score = 0

    BJ.left.bet = 0
    BJ.right.bet = 0

    BJ.left.centerX = nil
    BJ.right.centerX = nil

    BJ.seen = {}
    BJ.initialized = false

    msg("Semua data berhasil direset.")
end

-- =====================================
-- GUI
-- =====================================

AddHook("draw", "BJ_GEMS_DRAW", function()
    pcall(scanGems)

    if not BJ.visible then return end
    if not ImGui then return end

    ImGui.Begin("BJ GEMS CHECKER AUTO")

    ImGui.Separator()
    ImGui.Text("PLAYER 1 - LEFT")
    ImGui.Text("SCORE: " .. BJ.left.score)
    ImGui.Text("BET: " .. BJ.left.bet)

    if BJ.left.centerX then
        ImGui.Text(
            "AREA X: " ..
            (BJ.left.centerX - 1) ..
            " - " ..
            (BJ.left.centerX + 1)
        )
    else
        ImGui.Text("AREA: NOT SET")
    end

    if ImGui.Button("SET LEFT AREA") then
        setArea("left")
    end

    if ImGui.Button("LEFT +1") then
        addManual("left", 1)
    end

    if ImGui.Button("LEFT +5") then
        addManual("left", 5)
    end

    if ImGui.Button("LEFT +10") then
        addManual("left", 10)
    end

    ImGui.Separator()
    ImGui.Text("PLAYER 2 - RIGHT")
    ImGui.Text("SCORE: " .. BJ.right.score)
    ImGui.Text("BET: " .. BJ.right.bet)

    if BJ.right.centerX then
        ImGui.Text(
            "AREA X: " ..
            (BJ.right.centerX - 1) ..
            " - " ..
            (BJ.right.centerX + 1)
        )
    else
        ImGui.Text("AREA: NOT SET")
    end

    if ImGui.Button("SET RIGHT AREA") then
        setArea("right")
    end

    if ImGui.Button("RIGHT +1") then
        addManual("right", 1)
    end

    if ImGui.Button("RIGHT +5") then
        addManual("right", 5)
    end

    if ImGui.Button("RIGHT +10") then
        addManual("right", 10)
    end

    ImGui.Separator()
    ImGui.Text("GAME RESULT")
    ImGui.Text("TARGET: " .. BJ.target)
    ImGui.Text("RESULT: " .. result())

    ImGui.Text(
        "LEFT DISTANCE: " ..
        math.abs(BJ.target - BJ.left.score)
    )

    ImGui.Text(
        "RIGHT DISTANCE: " ..
        math.abs(BJ.target - BJ.right.score)
    )

    ImGui.Separator()
    ImGui.Text("BET CONTROL")

    if ImGui.Button("LEFT BET +100") then
        addBet("left", 100)
    end

    if ImGui.Button("RIGHT BET +100") then
        addBet("right", 100)
    end

    if ImGui.Button("LEFT PAYOUT") then
        payout("left")
    end

    if ImGui.Button("RIGHT PAYOUT") then
        payout("right")
    end

    ImGui.Separator()
    ImGui.Text("SCANNER CONTROL")

    if ImGui.Button("TOGGLE AUTO SCAN") then
        BJ.autoScan = not BJ.autoScan
        msg("AUTO SCAN: " .. tostring(BJ.autoScan))
    end

    if ImGui.Button("RESET SCORE") then
        resetScore()
    end

    if ImGui.Button("RESET BET") then
        resetBet()
    end

    if ImGui.Button("RESET AREA") then
        resetArea()
    end

    if ImGui.Button("RESET ALL") then
        resetAll()
    end

    ImGui.Separator()
    ImGui.Text("Press F1 to hide/show GUI")

    ImGui.End()
end)

-- =====================================
-- F1 HIDE / SHOW
-- =====================================

AddHook("input", "BJ_GEMS_F1", function(key)
    if key == 112 then
        BJ.visible = not BJ.visible
        return true
    end

    return false
end)

-- =====================================
-- START
-- =====================================

msg("BJ GEMS CHECKER LOADED")
msg("Player 1 = LEFT | Player 2 = RIGHT")
msg("Stand at center tile, then SET AREA.")
msg("Gem ID: 112")
