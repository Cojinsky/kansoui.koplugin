local M={}
local entries={
{"en","Oscar Wilde","life vita","To live is the rarest thing in the world. | Oscar Wilde"},
{"en","Oscar Wilde","art arte","All art is quite useless. | Oscar Wilde"},
{"it","Oscar Wilde","vita life","Vivere è la cosa più rara al mondo. | Oscar Wilde"},
{"it","Oscar Wilde","arte art","Tutta l’arte è completamente inutile. | Oscar Wilde"},
{"en","William Shakespeare","love amore","The course of true love never did run smooth. | William Shakespeare"},
{"it","William Shakespeare","amore love","Il corso del vero amore non è mai stato tranquillo. | William Shakespeare"},
}
function M.search(query,lang)
 local out={}
 for _,v in ipairs(entries) do
  if v[1]==lang and (v[2].." "..v[3].." "..v[4]):lower():find(query,1,true) then out[#out+1]=v[4] end
 end
 return out
end
return M
