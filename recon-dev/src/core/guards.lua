--@export guard
-- ---------------------------------------------------------------------------
-- Function guards / wrappers (installed once the game has loaded)
-- ---------------------------------------------------------------------------
function guard(name, when, replacement)
  local native = rawget(_G, name)
  if type(native) ~= 'function' then return end
  _G[name] = function(...)
    if when() then
      if replacement then return replacement(...) end
      return
    end
    return native(...)
  end
end

