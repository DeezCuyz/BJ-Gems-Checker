
-- ==========================================
-- BJ GEMS CHECKER
-- Bothax Creative PS
-- GUI + Blackjack Score + Bet + Position
-- ==========================================

local BJ = {
    left = {score = 0, bet = 0},
    right = {score = 0, bet = 0},
    target = 21,
    visible = true,
    positions = {
        left = {bet = nil, hit = {}},
        right = {bet = nil, hit = {}}
    }
}

local GEM_VALUES = {
    yellow = 1,
    blue = 5,
    red = 10,
    green = 50,
    purple = 100
}

local function msg(text)
    LogToConsole("`6[BJ] `w" .. tostring(text))
end

local function trim(s)
    return tostring(s or ""):match("^%s*(.-)%s*$")
end

local function validSide(side)
    side = string.lower(tostring(side or ""))
    return side == "left" or side == "right"
end

local function getPosition()
    if type(GetLocal) ~= "function" then
        return nil
    end

    local ok, player = pcall(GetLocal)
    if not ok or not player or not player.pos then
        return nil
    end

    return {
        x = math.floor(player.pos.x / 32),
        y = math.floor(player.pos.y / 32)
    }
end

local function saveBetPosition(side)
    if not validSide(side) then return end

    local pos = getPosition()
    if not pos then
        msg("Tidak dapat membaca posisi player.")
        return
    end

    BJ.positions[side].bet = pos
    msg("Bet position " .. side .. ": " .. pos.x .. ", " .. pos.y)
end

local function saveHitPosition(side, slot)
    if not validSide(side) then return end

    slot = tonumber(slot)
    if not slot or slot < 1 or slot > 3 then return end

    local pos = getPosition()
    if not pos then
        msg("Tidak dapat membaca posisi player.")
        return
    end

    BJ.positions[side].hit[slot] = pos
    msg("Hit " .. slot .. " " .. side .. ": " .. pos.x .. ", " .. pos.y)
end

local function showPosition()
    for _, side in ipairs({"left", "right"}) do
        local bet = BJ.positions[side].bet

        if bet then
            msg(side .. " BET: " .. bet.x .. ", " .. bet.y)
        else
            msg(side .. " BET: belum diatur")
        end

        for i = 1, 3 do
            local hit = BJ.positions[side].hit[i]
            if hit then
                msg(side .. " HIT " .. i .. ": " .. hit.x .. ", " .. hit.y)
            else
                msg(side .. " HIT " .. i .. ": belum diatur")
            end
        end
    end
end

local function addScore(side, gem, amount)
    if not validSide(side) then
        msg("Side harus left atau right.")
        return
    end

    gem = string.lower(tostring(gem or ""))
    amount = tonumber(amount)

    if not GEM_VALUES[gem] then
        msg("Gem tidak dikenal.")
        return
    end

    if not amount or amount < 0 then
        msg("Jumlah tidak valid.")
        return
    end

    local value = GEM_VALUES[gem] * amount
    BJ[side].score = BJ[side].score + value

    msg(side .. " +" .. value .. " Gems | Score: " .. BJ[side].score)
end

local function clearBets()
    BJ.left.bet = 0
    BJ.right.bet = 0
    msg("Semua bet dibersihkan.")
end

local function getResult()
    local l = BJ.left.score
    local r = BJ.right.score

    if l > BJ.target and r > BJ.target then
        return "DRAW - KEDUANYA BUST"
    elseif l > BJ.target then
        return "RIGHT WIN"
    elseif r > BJ.target then
        return "LEFT WIN"
    elseif l == r then
        return "DRAW"
    elseif l > r then
        return "LEFT WIN"
    else
        return "RIGHT WIN"
    end
end

local function payout(side)
    if not validSide(side) then
        msg("Gunakan left atau right.")
        return
    end

    local total = BJ.left.bet + BJ.right.bet
    local tax = math.floor(total * 0.05)
    local net = total - tax

    msg("Total pot: " .. total)
    msg("Tax 5%: " .. tax)
    msg("Net payout: " .. net)
    msg("Pemenang: " .. side)
end

local function resetGame()
    BJ.left.score = 0
    BJ.right.score = 0
    BJ.left.bet = 0
    BJ.right.bet = 0
    msg("Game berhasil di-reset.")
end

local function resetPositions()
    BJ.positions.left.bet = nil
    BJ.positions.right.bet = nil
    BJ.positions.left.hit = {}
    BJ.positions.right.hit = {}
    msg("Semua posisi di-reset.")
end

local function menu()
    msg("===== BJ GEMS CHECKER =====")
    msg("/add left yellow 5")
    msg("/add right purple 2")
    msg("/bet left 100")
    msg("/bet right 100")
    msg("/betall 100")
    msg("/clearbet")
    msg("/score")
    msg("/result")
    msg("/payout left")
    msg("/payout right")
    msg("/setbetpos left")
    msg("/sethitpos left 1")
    msg("/showpos")
    msg("/resetpos")
    msg("/reset")
end

local function command(input)
    input = trim(input)
    local args = {}

    for word in input:gmatch("%S+") do
        table.insert(args, word)
    end

    local cmd = string.lower(args[1] or "")

    if cmd == "/menu" then
        menu()

    elseif cmd == "/add" then
        addScore(args[2], args[3], args[4])

    elseif cmd == "/bet" then
        local side = string.lower(args[2] or "")
        local amount = tonumber(args[3])

        if validSide(side) and amount and amount >= 0 then
            BJ[side].bet = amount
            msg("Bet " .. side .. " = " .. amount)
        else
            msg("Format: /bet left 100")
        end

    elseif cmd == "/betall" then
        local amount = tonumber(args[2])
        if amount and amount >= 0 then
            BJ.left.bet = amount
            BJ.right.bet = amount
            msg("Bet kedua sisi = " .. amount)
        else
            msg("Format: /betall 100")
        end

    elseif cmd == "/clearbet" then
        clearBets()

    elseif cmd == "/score" then
        msg("LEFT SCORE: " .. BJ.left.score)
        msg("RIGHT SCORE: " .. BJ.right.score)

    elseif cmd == "/result" then
        msg("RESULT: " .. getResult())

    elseif cmd == "/payout" then
        payout(args[2])

    elseif cmd == "/setbetpos" then
        saveBetPosition(args[2])

    elseif cmd == "/sethitpos" then
        saveHitPosition(args[2], args[3])

    elseif cmd == "/showpos" then
        showPosition()

    elseif cmd == "/resetpos" then
        resetPositions()

    elseif cmd == "/reset" then
        resetGame()

    else
        msg("Command tidak dikenal. Ketik /menu")
    end
end

-- ==========================================
-- GUI
-- ==========================================

AddHook("draw", "BJ_GEMS_CHECKER_GUI", function()
    if not BJ.visible then return end

    if ImGui.Begin("BJ GEMS CHECKER") then
        ImGui.Text("BLACKJACK GEMS TRACKER")
        ImGui.Separator()

        ImGui.Text("LEFT SCORE: " .. BJ.left.score)
        ImGui.Text("LEFT BET: " .. BJ.left.bet)

        if ImGui.Button("LEFT +1 YELLOW") then
            addScore("left", "yellow", 1)
        end

        if ImGui.Button("LEFT +1 BLUE") then
            addScore("left", "blue", 1)
        end

        if ImGui.Button("LEFT +1 RED") then
            addScore("left", "red", 1)
        end

        if ImGui.Button("LEFT +1 GREEN") then
            addScore("left", "green", 1)
        end

        if ImGui.Button("LEFT +1 PURPLE") then
            addScore("left", "purple", 1)
        end

        ImGui.Separator()

        ImGui.Text("RIGHT SCORE: " .. BJ.right.score)
        ImGui.Text("RIGHT BET: " .. BJ.right.bet)

        if ImGui.Button("RIGHT +1 YELLOW") then
            addScore("right", "yellow", 1)
        end

        if ImGui.Button("RIGHT +1 BLUE") then
            addScore("right", "blue", 1)
        end

        if ImGui.Button("RIGHT +1 RED") then
            addScore("right", "red", 1)
        end

        if ImGui.Button("RIGHT +1 GREEN") then
            addScore("right", "green", 1)
        end

        if ImGui.Button("RIGHT +1 PURPLE") then
            addScore("right", "purple", 1)
        end

        ImGui.Separator()
        ImGui.Text("TARGET: " .. BJ.target)
        ImGui.Text("RESULT: " .. getResult())

        if ImGui.Button("CHECK RESULT") then
            msg("RESULT: " .. getResult())
        end

        if ImGui.Button("SHOW SCORE") then
            msg("LEFT: " .. BJ.left.score .. " | RIGHT: " .. BJ.right.score)
        end

        if ImGui.Button("SHOW POSITIONS") then
            showPosition()
        end

        ImGui.Separator()
        ImGui.Text("POSITION SETUP")

        if ImGui.Button("SET BET LEFT") then
            saveBetPosition("left")
        end

        if ImGui.Button("SET BET RIGHT") then
            saveBetPosition("right")
        end

        if ImGui.Button("SET LEFT HIT 1") then
            saveHitPosition("left", 1)
        end

        if ImGui.Button("SET LEFT HIT 2") then
            saveHitPosition("left", 2)
        end

        if ImGui.Button("SET LEFT HIT 3") then
            saveHitPosition("left", 3)
        end

        if ImGui.Button("SET RIGHT HIT 1") then
            saveHitPosition("right", 1)
        end

        if ImGui.Button("SET RIGHT HIT 2") then
            saveHitPosition("right", 2)
        end

        if ImGui.Button("SET RIGHT HIT 3") then
            saveHitPosition("right", 3)
        end

        ImGui.Separator()

        if ImGui.Button("CLEAR BETS") then
            clearBets()
        end

        if ImGui.Button("RESET POSITIONS") then
            resetPositions()
        end

        if ImGui.Button("RESET GAME") then
            resetGame()
        end

        if ImGui.Button("HIDE UI (F1)") then
            BJ.visible = false
        end
    end

    ImGui.End()
end)

-- ==========================================
-- CHAT COMMAND HOOK
-- ==========================================

AddHook("OnSendPacket", "BJ_GEMS_COMMAND", function(packetType, packet)
    if type(packet) ~= "string" then
        return false
    end

    local text = packet:match("text|([^|\r\n]*)")

    if text then
        text = trim(text)

        if text:sub(1, 1) == "/" then
            command(text)
            return true
        end
    end

    return false
end)

-- ==========================================
-- KEYBOARD
-- ==========================================

AddHook("input", "BJ_GEMS_TOGGLE", function(key)
    if key == 112 then
        BJ.visible = not BJ.visible
        return true
    end
    return false
end)

msg("BJ GEMS CHECKER berhasil dimuat!")
msg("Tekan F1 untuk hide/show UI.")
msg("Ketik /menu untuk melihat command.")
