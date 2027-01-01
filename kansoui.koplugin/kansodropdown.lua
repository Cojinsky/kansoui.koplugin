-- SPDX-License-Identifier: GPL-3.0-only
local M={}
function M.layout(panel,index,count)
    local row=46
    local h=row*count
    local y=panel.y+68+index*panel.row
    if y+h>panel.y+panel.h then y=panel.y+68+(index-1)*panel.row-h end
    y=math.max(panel.y+68,math.min(y,panel.y+panel.h-h))
    return {x=panel.x+panel.w-184,y=y,w=172,h=h,row=row}
end
return M
