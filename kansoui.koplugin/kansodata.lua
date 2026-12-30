-- SPDX-License-Identifier: GPL-3.0-only
local D={}
function D.valid(n)
    n=tonumber(n)
    if n and n>=1 and n<100000000 then return math.floor(n) end
end
function D.lines(p,n,q,m,approx)
    p,n,q,m=D.valid(p),D.valid(n),D.valid(q),D.valid(m)
    local a,b
    if q and m and q<=m then a="Pagina fisica "..(approx and "≈ " or "")..q.." di "..m end
    if p and n and p<=n and (not a or p~=q or n~=m) then b="Pagina digitale "..p.." di "..n end
    return a or b or "Da iniziare",a and b or nil
end
function D.read(s)
    local n=D.valid(s:readSetting("doc_pages"))
    local r=tonumber(s:readSetting("percent_finished"))
    if r then r=math.max(0,math.min(1,r)) end
    local snap=s:readSetting("kanso_position_v1") or {}
    local p=D.valid(s:readSetting("last_page")) or D.valid(snap.p)
    if not n then n=D.valid(snap.n) end
    if n and p and p>n then p=nil end
    if not r and p and n then r=p/n end
    local inferred=false
    if r and n and not p then p=math.max(1,math.floor(r*n+0.5)); inferred=true end
    local q,m=D.valid(snap.q),D.valid(snap.m)
    local estimate=snap.approx==true
    if not (q and m) and s:readSetting("yanllsama_sync_enabled")~=false then
        m=D.valid(s:readSetting("yanllsama_physical_pages"))
        if m and r then
            local offset=tonumber(s:readSetting("yanllsama_page_offset")) or 0
            q=math.min(m,math.max(1,math.ceil((p and n and p/n or r)*m-1e-8)+offset))
            estimate=true
        end
    end
    local a,b=D.lines(p,n,q,m,estimate)
    if inferred then
        a=a:gsub("digitale ","digitale ≈ ")
        if b then b=b:gsub("digitale ","digitale ≈ ") end
    end
    return r,a,b,m
end
-- Read live position without editing or approximating KOReader's own fields.
function D.live(ui)
    local t={}
    local ok,p=pcall(function() return ui:getCurrentPage() end)
    if ok then t.p=D.valid(p) end
    local ready,n=pcall(function() return ui.document:getPageCount() end)
    if ready then t.n=D.valid(n) end
    if t.p and t.n and t.p>t.n then t.p=nil end
    -- Physical page API varies by reader and optional Page Sync version.
    -- Failure here must not lose the native digital position.
    pcall(function()
        local pm=ui.pagemap
        if pm and pm.has_pagemap_document_provided and not pm.chars_per_synthetic_page
            and ui.document.getSyntheticPageMapCharsPerPage and ui.document:getSyntheticPageMapCharsPerPage()==0 then
            local cur=pm:getCurrentPageLabel(true)
            local last=pm:getLastPageLabel(true)
            t.q,t.m=D.valid(cur),D.valid(last)
        elseif pm and pm.has_pagemap and pm.use_page_labels and ui.doc_settings:readSetting("yanllsama_sync_enabled")~=false then
            local total=D.valid(ui.doc_settings:readSetting("yanllsama_physical_pages"))
            if total then
                local cur,idx=pm:getCurrentPageLabel(true)
                local number=D.valid(cur) or D.valid(idx)
                if number then t.q,t.m,t.approx=math.min(total,number),total,true end
            end
        end
    end)
    if t.q and t.m and t.q>t.m then t.q,t.m=nil,nil end
    return t
end
function D.snapshot(ui)
    local t=D.live(ui)
    if t.p and t.n then ui.doc_settings:saveSetting("kanso_position_v1",t) end
end
function D.list(lfs,root,folders)
    local out={}
    local ok=pcall(function()
        for name in lfs.dir(root) do
            if not name:match("^%.") and not name:match("%.sdr$") and name~="System Volume Information" then
                local path=root:gsub("/+$","").."/"..name
                local mode=lfs.attributes(path,"mode")
                local ext=name:lower():match("%.([%w]+)$")
                if mode=="directory" or (not folders and mode=="file" and ext and
                  (" epub cbz cbr pdf fb2 mobi azw azw3 djvu txt html htm md rtf doc docx chm zip cb7 "):find(" "..ext.." ",1,true)) then
                    out[#out+1]={path=path,name=name,dir=mode=="directory"}
                end
            end
        end
    end)
    table.sort(out,function(a,b)
        local x,y=a.name:lower(),b.name:lower()
        if x==y then return a.name<b.name end
        return x<y
    end)
    return out,ok
end
return D
