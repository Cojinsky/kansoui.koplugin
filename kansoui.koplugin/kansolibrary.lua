-- SPDX-License-Identifier: GPL-3.0-only
local M={}
function M.seriesTitle(title)
    if title:lower():match("^aomanju%s") then return "Aomanju" end
    return title
end
function M.collect(D,lfs,root)
    local out,seen={},{}
    local function walk(path,depth)
        if depth>32 or seen[path] then return end
        seen[path]=true
        for _,v in ipairs(D.list(lfs,path,false)) do
            if v.dir then
                local mode=lfs.symlinkattributes and lfs.symlinkattributes(v.path,"mode")
                if mode~="link" then walk(v.path,depth+1) end
            else out[#out+1]=v end
        end
    end
    walk(root,0)
    table.sort(out,function(a,b) return a.name:lower()<b.name:lower() end)
    return out
end
function M.dock()
    local names={"Home","Libreria","RSS","Trasferisci","Statistiche","Opzioni"}
    local order=G_reader_settings:readSetting("kanso_dock_order",{1,2,3,4,5,6})
    local out,seen={{id=1,name=names[1]}},{[1]=true}
    for _,id in ipairs(order) do
        if names[id] and not seen[id] then out[#out+1]={id=id,name=names[id]};seen[id]=true end
    end
    for id,name in ipairs(names) do if not seen[id] then out[#out+1]={id=id,name=name} end end
    return out
end
return M
