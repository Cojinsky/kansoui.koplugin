-- SPDX-License-Identifier: GPL-3.0-only
local M={}
local series={
 {"martin mystère","Martin Mystère"},{"martin mystere","Martin Mystère"},
 {"dylan dog","Dylan Dog"},{"il mondo di andy capp","Il Mondo di Andy Capp"},
 {"nathan never","Nathan Never"},{"nick raider","Nick Raider"},
 {"aomanju la foresta degli spiriti","Aomanju – La foresta degli spiriti",true},
 {"aomanju","Aomanju",true},
}
local function valid(s) return type(s)=="string" and s:match("%S") end
function M.normalize(title)
    title=require("kansolibrary").cleanTitle(title or ""):gsub("_"," "):gsub("%s+"," "):gsub("^%s+",""):gsub("%s+$","")
    for _,s in ipairs(series) do
        if title:lower():sub(1,#s[1])==s[1] then
            local rest=title:sub(#s[1]+1)
            if rest=="" or rest:match("^[%s#%-]") then
                rest=rest:gsub("^%s*",""):gsub("^–%s*",""):gsub("^[-#%s]+",""):gsub("^[Vv][Oo][Ll]%.?%s*","")
                local n,tail=rest:match("^(%d+)(.*)$")
                if n and #n<=3 and (tail=="" or tail:match("^[%s|:%-]") or tail:sub(1,3)=="–") then
                    tail=tail:gsub("^[%s|:%-]+",""):gsub("^–%s*",""):gsub("^[Gg]iu'","Giù")
                    return s[2]..(s[3] and " – Vol. " or " #")..tonumber(n)..(tail~="" and " – "..tail or "")
                end
                if rest=="" then return s[2] end
            end
        end
    end
    -- Explicit issue/volume markers are safe for other series; do not infer bare numbers in book titles.
    title=title:gsub("%s*#%s*(%d+)",function(n) return " #"..tonumber(n) end)
    title=title:gsub("%s+[Vv][Oo][Ll]%.?%s*(%d+)",function(n) return " – Vol. "..tonumber(n) end)
    return title
end
function M.resolve(name,metadata,bit,path)
    local S=G_reader_settings
    local fallback=(name or ""):gsub("%.[^%.]+$",""):gsub("_"," ")
    local title=valid(metadata) and metadata or fallback
    local author
    if S:readSetting("kanso_smart_titles",true)==false then return title end
    if S:readSetting("kanso_title_bookinfo",true)~=false and bit and bit.getCached then
        local ok,r=pcall(bit.getCached,bit,path)
        if ok and type(r)=="table" and not r.online_only then
            if valid(r.display_title) and (r.comic_identity_url or r.anthology_identity_url or (r.author_source and not tostring(r.author_source):find("altro volume",1,true))) then
                title=r.display_title
            end
            if valid(r.author) and r.author_source and not tostring(r.author_source):find("altro volume",1,true) then author=r.author end
        end
    end
    return M.normalize(title),author
end
return M
