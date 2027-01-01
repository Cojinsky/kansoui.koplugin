local M={}
function M.child(parent,panel) panel.parent=parent;return panel end
function M.parent(panel) return panel and panel.parent or nil end
return M
