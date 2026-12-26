
-- BJ GEMS CHECKER LOADER
-- Bothax Creative PS

local url = "https://raw.githubusercontent.com/DeezCuyz/BJ-Gems-Checker/refs/heads/main/BJ_Gems_Checker.lua"

local success, response = pcall(function()
    return MakeRequest(url, "GET")
end)

if not success or not response or not response.content then
    LogToConsole("`4[BJ] Gagal mengambil script dari GitHub!")
    return
end

local source = response.content
local compiler = loadstring or load

if not compiler then
    LogToConsole("`4[BJ] Fungsi load tidak tersedia!")
    return
end

local chunk, err = compiler(source)

if not chunk then
    LogToConsole("`4[BJ] Error compile: " .. tostring(err))
    return
end

local ran, runtimeError = pcall(chunk)

if not ran then
    LogToConsole("`4[BJ] Error menjalankan script: " .. tostring(runtimeError))
end
