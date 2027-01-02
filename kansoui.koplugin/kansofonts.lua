local M={}
local Font=require("ui/font")
local S=G_reader_settings
local function engine() return require("document/credocument"):engineInit() end
function M.list()
    local ok,faces=pcall(function() return engine().getFontFaces() end)
    local out={"Predefinito"}
    if ok and type(faces)=="table" then
        table.sort(faces)
        for _,name in ipairs(faces) do out[#out+1]=name end
    end
    return out
end
local cached={}
function M.face(original,size)
    local name=S:readSetting("kanso_ui_font")
    if name then
        if cached[name]==nil then
            local ok,path,index=pcall(function() return engine().getFontFaceFilenameAndFaceIndex(name) end)
            cached[name]=ok and path and {path,index} or false
        end
        local v=cached[name]
        if v then local ok,face=pcall(Font.getFace,Font,v[1],size,v[2]);if ok and face then return face end end
    end
    return Font:getFace(original,size)
end
function M.select(kind,name)
    local key=kind=="ui" and "kanso_ui_font" or "kanso_read_font"
    if kind=="read" then
        if name=="Predefinito" then
            if S:readSetting("kanso_read_font") then
                local old=S:readSetting("kanso_previous_cre_font")
                if old then S:saveSetting("cre_font",old) else S:delSetting("cre_font") end
                S:delSetting("kanso_previous_cre_font")
            end
        else
            if not S:readSetting("kanso_read_font") then S:saveSetting("kanso_previous_cre_font",S:readSetting("cre_font")) end
            S:saveSetting("cre_font",name)
        end
    end
    if name=="Predefinito" then S:delSetting(key) else S:saveSetting(key,name) end
    S:flush()
end
function M.apply(reader)
    local name=S:readSetting("kanso_read_font")
    if not name or not reader or not reader.document or reader.document.info.has_pages then return end
    reader:handleEvent(require("ui/event"):new("SetFont",name))
end
return M
