#!/usr/bin/luajit
-- Papirus -> Papirus-LWTS: every SVG colour becomes a step of the LWTS ramp (monochrome, like the shell glyphs).
-- luminance of each colour picks a point between the palette base (dark end) and text (light end); opacity kept.
-- usage: icons-mono.lua <src theme dir> <dst theme dir> '#base' '#text'
-- Output is written fresh on every palette switch (theme.py set_desktop_mode).
local src, dst, base_hex, text_hex = arg[1], arg[2], arg[3], arg[4]
if not (src and dst and base_hex and text_hex) then io.stderr:write("usage: icons-mono.lua src dst #base #text\n") os.exit(1) end
local function rgb(hex)
  return tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
end
local br, bg, bb = rgb(base_hex)
local tr, tg, tb = rgb(text_hex)

local function mono(hex)
  local h = hex:sub(2)
  local r, g, b
  if #h == 3 then
    r, g, b = tonumber(h:sub(1, 1), 16) * 17, tonumber(h:sub(2, 2), 16) * 17, tonumber(h:sub(3, 3), 16) * 17
  elseif #h == 6 then
    r, g, b = tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16)
  else
    return hex
  end
  local y = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255
  local function mix(a, c) return math.floor(a + (c - a) * y + 0.5) end
  return string.format("#%02x%02x%02x", mix(br, tr), mix(bg, tg), mix(bb, tb))
end

local function transform(s)
  -- references to element ids (url(#id), href="#id") are not colours: protect them, map colours, restore
  s = s:gsub("url%(#", "\1URL("):gsub('href="#', "\1HREF=\"")
  s = s:gsub("#(%x+)", function(h)
    if #h == 3 or #h == 6 then return mono("#" .. h) end
    return nil
  end)
  s = s:gsub("\1URL%(", "url(#"):gsub("\1HREF=\"", 'href="#')
  return s
end

os.execute("cd '" .. src .. "' && find -L . -mindepth 1 -type d -exec mkdir -p '" .. dst .. "'/{} \\;")
local list = io.popen("cd '" .. src .. "' && find -L . -type f -name '*.svg'")
local n, bad = 0, 0
for rel in list:lines() do
  local f = io.open(src .. "/" .. rel, "r")
  if f then
    local data = f:read("a")
    f:close()
    local out = io.open(dst .. "/" .. rel, "w")
    if out then
      out:write(transform(data))
      out:close()
      n = n + 1
    else
      bad = bad + 1
    end
  end
end
list:close()
print(("icons-mono: %d svg written, %d failed"):format(n, bad))
os.exit(bad == 0 and 0 or 1)
