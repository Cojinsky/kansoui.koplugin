-- SPDX-License-Identifier: GPL-3.0-only
local M={}
function M.describe(v)
    local r=tonumber(v.r)
    if r then r=math.max(0,math.min(1,r)) end
    local pages
    for _,line in ipairs({v.line1 or "",v.line2 or ""}) do
        if line:find("digitale",1,true) then
            local p,n=line:match("(%d+) di (%d+)")
            if p and n then pages=(line:find("≈",1,true) and "≈ " or "")..p.." / "..n end
        end
    end
    if v.completed or r==1 then return "Completato",pages,1 end
    if r then return math.floor(r*100).."%",pages,r end
    if pages then return "Iniziato",pages,nil end
    return "Da leggere",nil,nil
end
function M.inline(progress,pages)
    if not pages then return progress end
    return progress.." · "..pages:gsub("%s*/%s*","/")
end
return M
