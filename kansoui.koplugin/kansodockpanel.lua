-- SPDX-License-Identifier: GPL-3.0-only
local M={}
function M.hasPagination(panel)
    return (panel.folder or panel.pager) and type(panel.page)=="number"
        and type(panel.pages)=="number" and panel.page>=1
        and panel.pages>=panel.page and type(panel.turnPage)=="function"
end
function M.layout(panel)
    local footer=M.hasPagination(panel) and 48 or 0
    local row=math.min(60,math.floor((720-footer)/math.max(1,#panel.rows)))
    local h=78+row*#panel.rows+footer
    return {x=22,y=835-h,w=676,h=h,row=row}
end
return M
