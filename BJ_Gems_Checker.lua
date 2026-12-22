
-- BJ GEMS CHECKER + UI
-- Bothax Creative PS
-- Position Setup: 1 Bet + 3 Hit Chand per player

local BJ = {
    left = {score = 0, bet = 0},
    right = {score = 0, bet = 0},
    target = 21,

    positions = {
        left = {bet = nil, hit = {}},
        right = {bet = nil, hit = {}}
    }
}

local visible = true

-- =================================
-- BASIC FUNCTIONS
-- =================================

local function msg(text)
    LogToConsole("`6[BJ] `w" .. tostring(text))
end

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function validSide(side)
    return side == "left" or side == "right"
end

local function validXY(x, y)
    x = tonumber(x)
    y = tonumber(y)

    if not x or not y or x < 0 or y < 0 then
        return nil, nil
    end

    if x % 1 ~= 0 or y % 1 ~= 0 then
        return nil, nil
    end

    return x, y
end

local function showPosition(side, label, pos)
    if pos then
        msg(side .. " " .. label ..
            ": X=" .. pos.x .. " Y=" .. pos.y)
    else
        msg(side .. " " .. label .. ": Belum diatur")
    end
end

-- =================================
-- GET CURRENT PLAYER TILE POSITION
-- =================================

local function getCurrentPosition()
    local ok, player = pcall(function()
        return GetLocal()
    end)

    if not ok or not player or not player.pos then
        msg("Tidak bisa membaca posisi karakter!")
        return nil
    end

    local px = tonumber(player.pos.x)
    local py = tonumber(player.pos.y)

    if not px or not py then
        msg("Koordinat karakter tidak tersedia!")
        return nil
    end

    -- Convert pixel position to tile position
    return {
        x = math.floor(px / 32),
        y = math.floor(py / 32)
    }
end

local function saveBetPosition(side)
    if not validSide(side) then return end

    local pos = getCurrentPosition()
    if not pos then return end

    BJ.positions[side].bet = pos

    msg("BET " .. side ..
        " tersimpan: X=" .. pos.x .. " Y=" .. pos.y)
end

local function saveHitPosition(side, slot)
    if not validSide(side) or slot < 1 or slot > 3 then
        return
    end

    local pos = getCurrentPosition()
    if not pos then return end

    BJ.positions[side].hit[slot] = pos

    msg("HIT " .. side .. " #" .. slot ..
        " tersimpan: X=" .. pos.x .. " Y=" .. pos.y)
end

-- =================================
-- COMMAND HANDLER
-- =================================

local function command(input)
    local args = {}

    for word in input:gmatch("%S+") do
        table.insert(args, word)
    end

    local cmd = args[1]
    local side = args[2]

    if cmd == "/menu" then
        msg("=== BJ GEMS CHECKER ===")
        msg("/add left/right yellow blue red green purple")
        msg("/bet left/right amount")
        msg("/betall amount")
        msg("/score | /result")
        msg("/payout left/right")
        msg("/reset | /clearbet")
        msg("/setbetpos side x y")
        msg("/sethitpos side slot x y")
        msg("/showpos | /resetpos")

    elseif cmd == "/add" then
        if not validSide(side) then
            msg("Gunakan left atau right.")
            return
        end

        local values = {1, 5, 10, 50, 100}
        local total = 0

        for i = 1, 5 do
            local n = tonumber(args[i + 2]) or 0
            if n < 0 then n = 0 end
            total = total + n * values[i]
        end

        BJ[side].score = BJ[side].score + total
        msg(side .. " mendapat " .. total ..
            " poin. Total: " .. BJ[side].score)

    elseif cmd == "/bet" then
        local amount = tonumber(args[3])

        if not validSide(side) or not amount or amount < 0 then
            msg("Format: /bet left/right jumlah_DL")
            return
        end

        BJ[side].bet = amount
        msg("Bet " .. side .. ": " .. amount .. " DL")

    elseif cmd == "/betall" then
        local amount = tonumber(args[2])

        if not amount or amount < 0 then
            msg("Format: /betall jumlah_DL")
            return
        end

        BJ.left.bet = amount
        BJ.right.bet = amount
        msg("Bet kedua pemain: " .. amount .. " DL")

    elseif cmd == "/clearbet" then
        BJ.left.bet = 0
        BJ.right.bet = 0
        msg("Semua bet dihapus.")

    elseif cmd == "/setbetpos" then
        if not validSide(side) then
            msg("Format: /setbetpos left/right x y")
            return
        end

        local x, y = validXY(args[3], args[4])

        if not x then
            msg("Koordinat tidak valid.")
            return
        end

        BJ.positions[side].bet = {x = x, y = y}
        msg("Bet " .. side .. " disimpan: X=" .. x .. " Y=" .. y)

    elseif cmd == "/sethitpos" then
        if not validSide(side) then
            msg("Gunakan left atau right.")
            return
        end

        local slot = tonumber(args[3])

        if not slot or slot < 1 or slot > 3 or slot % 1 ~= 0 then
            msg("Slot hit hanya 1, 2, atau 3.")
            return
        end

        local x, y = validXY(args[4], args[5])

        if not x then
            msg("Koordinat tidak valid.")
            return
        end

        BJ.positions[side].hit[slot] = {x = x, y = y}
        msg("Hit " .. side .. " #" .. slot ..
            " disimpan: X=" .. x .. " Y=" .. y)

    elseif cmd == "/showpos" then
        msg("=== PLAYER LEFT ===")
        showPosition("LEFT", "BET", BJ.positions.left.bet)

        for i = 1, 3 do
            showPosition("LEFT", "HIT " .. i, BJ.positions.left.hit[i])
        end

        msg("=== PLAYER RIGHT ===")
        showPosition("RIGHT", "BET", BJ.positions.right.bet)

        for i = 1, 3 do
            showPosition("RIGHT", "HIT " .. i, BJ.positions.right.hit[i])
        end

    elseif cmd == "/resetpos" then
        BJ.positions.left = {bet = nil, hit = {}}
        BJ.positions.right = {bet = nil, hit = {}}
        msg("Semua posisi berhasil dihapus.")

    elseif cmd == "/score" then
        msg("LEFT: " .. BJ.left.score ..
            " | RIGHT: " .. BJ.right.score)

    elseif cmd == "/result" then
        local l = BJ.left.score
        local r = BJ.right.score

        if l == 21 and r == 21 then
            msg("Hasil: TIE!")
        elseif l == 21 then
            msg("Pemenang: LEFT!")
        elseif r == 21 then
            msg("Pemenang: RIGHT!")
        elseif l > 21 and r > 21 then
            msg("Keduanya BUST!")
        elseif l > 21 then
            msg("Pemenang: RIGHT!")
        elseif r > 21 then
            msg("Pemenang: LEFT!")
        elseif l > r then
            msg("Pemenang sementara: LEFT")
        elseif r > l then
            msg("Pemenang sementara: RIGHT")
        else
            msg("Skor seri!")
        end

    elseif cmd == "/payout" then
        if not validSide(side) then
            msg("Format: /payout left atau /payout right")
            return
        end

        local pot = BJ.left.bet + BJ.right.bet
        local tax = pot * 0.05
        local net = pot - tax

        msg("Total pot: " .. pot .. " DL")
        msg("Pajak 5%: " .. tax .. " DL")
        msg("Hadiah bersih: " .. net .. " DL")
        msg("Pemenang: " .. side)
        msg("Perhitungan saja, tidak ada transfer otomatis.")

    elseif cmd == "/reset" then
        BJ.left.score = 0
        BJ.right.score = 0
        BJ.left.bet = 0
        BJ.right.bet = 0
        msg("Data permainan berhasil di-reset!")
    end
end

-- =================================
-- UI BUTTON ACTIONS
-- =================================

local function uiAction(cmd)
    command(cmd)
end

local function uiSaveBet(side)
    saveBetPosition(side)
end

local function uiSaveHit(side, slot)
    saveHitPosition(side, slot)
end

-- =================================
-- GRAPHICAL UI
-- =================================

AddHook("draw", "BJ_GEMS_UI", function()
    if not visible then return end

    if ImGui.Begin("BJ GEMS CHECKER") then

        ImGui.Text("AUTO JACKPOT CONTROL")
        ImGui.Separator()

        ImGui.Text("LEFT SCORE: " .. BJ.left.score)
        ImGui.Text("RIGHT SCORE: " .. BJ.right.score)

        ImGui.Text("LEFT BET: " .. BJ.left.bet .. " DL")
        ImGui.Text("RIGHT BET: " .. BJ.right.bet .. " DL")

        ImGui.Separator()
        ImGui.Text("BET POSITION")

        if ImGui.Button("SET BET LEFT") then
            uiSaveBet("left")
        end

        if ImGui.Button("SET BET RIGHT") then
            uiSaveBet("right")
        end

        ImGui.Separator()
        ImGui.Text("LEFT HIT POSITION")

        if ImGui.Button("SET LEFT HIT 1") then
            uiSaveHit("left", 1)
        end

        if ImGui.Button("SET LEFT HIT 2") then
            uiSaveHit("left", 2)
        end

        if ImGui.Button("SET LEFT HIT 3") then
            uiSaveHit("left", 3)
        end

        ImGui.Separator()
        ImGui.Text("RIGHT HIT POSITION")

        if ImGui.Button("SET RIGHT HIT 1") then
            uiSaveHit("right", 1)
        end

        if ImGui.Button("SET RIGHT HIT 2") then
            uiSaveHit("right", 2)
        end

        if ImGui.Button("SET RIGHT HIT 3") then
            uiSaveHit("right", 3)
        end

        ImGui.Separator()
        ImGui.Text("GAME CONTROL")

        if ImGui.Button("CHECK GEMS") then
            uiAction("/score")
        end

        if ImGui.Button("CHECK WINNER") then
            uiAction("/result")
        end

        if ImGui.Button("SHOW POSITION") then
            uiAction("/showpos")
        end

        if ImGui.Button("RESET POSITION") then
            uiAction("/resetpos")
        end

        if ImGui.Button("RESET GAME") then
            uiAction("/reset")
        end

    end

    ImGui.End()
end)

-- =================================
-- KEYBOARD TOGGLE
-- =================================

AddHook("input", "BJ_UI_TOGGLE", function(key)
    if key == 112 then
        visible = not visible
    end
end)

-- =================================
-- CHAT COMMAND HOOK
-- =================================

AddHook("OnSendPacket", "BJ_GEMS_CHECKER", function(packetType, packet)
    if type(packet) ~= "string" then
        return false
    end

    local text = packet:match("text|([^|\r\n]*)")

    if not text then
        return false
    end

    text = trim(text)

    if text:match("^/") then
        command(text)
        return true
    end

    return false
end)

msg("BJ Gems Checker + UI aktif!")
msg("Tekan F1 untuk hide/show UI.")
msg("Ketik /menu untuk melihat command.")
