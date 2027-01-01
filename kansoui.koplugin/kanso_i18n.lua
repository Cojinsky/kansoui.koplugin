local en=require("kanso_en")
local M={}
function M.t(s)
    if type(s)~="string" or G_reader_settings:readSetting("kanso_language","it")~="en" then return s end
    return en[s] or s
end
function M.row(s)
    if type(s)~="string" then return s end
    local a,b=s:match("^(.-) · (.*)$")
    if a then return M.t(a).." · "..M.t(b) end
    return M.t(s)
end
return M
