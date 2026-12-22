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

-- ==================================================
-- UTILITIES
-- ==================================================

local function msg(text)
    LogToConsole("`6[BJ] `w" .. tostring(text))
end

local function getPosition()
    local p = GetLocal()

    if not p or not p.pos then return nil end

    return {
        x = math.floor(p.pos.x / 32),
        y = math.floor(p.pos.y / 32)
    }
end

local function inArea(x, center)
    if center == nil then return false end
    return x >= center - 1 and x <= center + 1
end
