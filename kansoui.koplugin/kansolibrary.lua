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
-- Strip decorative prefixes only; preserve accented letters and numeric titles.
function M.cleanTitle(title)
    local original=title or ""
    local s=original
    while #s>0 do
        local c=s:sub(1,1)
        if c:match("[%s%p]") then s=s:sub(2)
        else
            local prefix
            for _,p in ipairs({"ø","Ø","★","☆","•","·","–","—","«","»","“","”","✓","✔","✖","🔖","📚","📖"}) do
                if s:sub(1,#p)==p then prefix=p;break end
            end
            if not prefix then break end
            s=s:sub(#prefix+1)
        end
    end
    return s~="" and s or original
end
function M.initial(title)
    local s=M.cleanTitle(title)
    local accents={["À"]="A",["Á"]="A",["à"]="A",["á"]="A",["È"]="E",["É"]="E",["è"]="E",["é"]="E",["Ì"]="I",["ì"]="I",["Ò"]="O",["ò"]="O",["Ù"]="U",["ù"]="U"}
    return accents[s:sub(1,2)] or s:sub(1,1):upper():match("[A-Z]") or "#"
end
function M.index(items)
    local function key(v) return M.initial(v.title or v.name) end
    table.sort(items,function(a,b)
        local x,y=key(a),key(b)
        if x~=y then return x<y end
        local t,u=M.cleanTitle(a.title or a.name):lower(),M.cleanTitle(b.title or b.name):lower()
        if t==u then return a.path<b.path end
        return t<u
    end)
    local first={}
    for i,v in ipairs(items) do local k=key(v);if not first[k] then first[k]=i end end
    return first
end
function M.dockLimit()
    return math.max(3,math.min(7,math.floor(tonumber(G_reader_settings:readSetting("kanso_dock_limit",6)) or 6)))
end
function M.dock(all)
    local names={"Home","Libreria","RSS","Trasferisci","Statistiche","Opzioni","Cronologia"}
    local order=G_reader_settings:readSetting("kanso_dock_order",{1,2,3,4,5,6})
    local out,seen={{id=1,name=names[1]}},{[1]=true}
    for _,id in ipairs(order) do
        if names[id] and not seen[id] then out[#out+1]={id=id,name=names[id]};seen[id]=true end
    end
    for id,name in ipairs(names) do if not seen[id] then out[#out+1]={id=id,name=name} end end
    if not all then while #out>M.dockLimit() do table.remove(out) end end
    return out
end
return M
