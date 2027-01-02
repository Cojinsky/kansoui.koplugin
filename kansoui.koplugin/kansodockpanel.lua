-- SPDX-License-Identifier: GPL-3.0-only
local M={}
function M.layout(panel)
    local footer=(panel.folder or panel.pager) and 48 or 0
    local row=math.min(60,math.floor((720-footer)/math.max(1,#panel.rows)))
    local h=78+row*#panel.rows+footer
    return {x=22,y=835-h,w=676,h=h,row=row}
end
return M
