local L=require("kanso_i18n")
local T=L.t
-- Shared single-choice rows for Kanso menus. No navigation on selection.
local M={}
function M.row(title,current,options,set)
    return {title.." · "..tostring(current),function() end,
        choice={title=title,current=current,options=options,set=set}}
end
function M.show(UI,Dialog,choice,onSelect)
    local dialog,rows
    rows={}
    for _,option in ipairs(choice.options) do
        local value,label=option[1],option[2]
        rows[#rows+1]={{text=(value==choice.current and "●  " or "○  ")..T(label),callback=function()
            UI:close(dialog)
            onSelect(value)
        end}}
    end
    rows[#rows+1]={{text=T("Annulla"),callback=function() UI:close(dialog) end}}
    dialog=Dialog:new{title=T(choice.title),buttons=rows}
    UI:show(dialog)
end
return M
