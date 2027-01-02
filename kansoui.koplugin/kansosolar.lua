local M={}
local lfs=require("libs/libkoreader-lfs")
local DS=require("datastorage")
local Icon=require("ui/widget/iconwidget")
local roots={DS:getDataDir().."/plugins/solariconpack.koplugin","plugins/solariconpack.koplugin","/mnt/us/koreader/plugins/solariconpack.koplugin"}
local dirs={"Base Icons (Mono)","KOReader Icons (Mono)"}
local paths={}
function M.path(name)
    if paths[name] then return paths[name] end
    for _,root in ipairs(roots) do
        for _,dir in ipairs(dirs) do
            local p=root.."/Solar Mono/"..dir.."/"..name..".svg"
            if lfs.attributes(p,"mode")=="file" then paths[name]=p;return p end
        end
    end
end
function M.draw(bb,x,y,size,name,reverse)
    local p=M.path(name)
    if not p then return false end
    if reverse then
        local dir=DS:getDataDir().."/cache"
        lfs.mkdir(dir)
        local target=dir.."/kanso-solar-white-"..name..".svg"
        local f=io.open(p,"rb")
        if not f then return false end
        local s=f:read("*a");f:close()
        s=s:gsub("#000000","#ffffff"):gsub("#000%f[^%x]","#fff"):gsub('"black"','"white"')
        local out=io.open(target,"wb")
        if not out then return false end
        out:write(s);out:close();p=target
    end
    local ok=pcall(function()
        local w=Icon:new{file=p,width=math.max(1,math.floor(size+.5)),height=math.max(1,math.floor(size+.5)),alpha=true}
        local d=w:getSize()
        w:paintTo(bb,math.floor(x-d.w/2),math.floor(y-d.h/2));w:free()
    end)
    return ok
end
M.dock={"home","library","rss","download","statistics","toggles","history"}
M.quick={"wifi","bookmark","lightbulb","night","power","toggles","exit","history"}
return M
