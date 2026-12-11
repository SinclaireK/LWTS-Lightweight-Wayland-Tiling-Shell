#!/usr/bin/luajit
-- LWTS Plymouth splash: install (default) or roll back (--undo). Run as root:  pkexec /usr/bin/luajit install.lua [--undo]
-- Install: snapper snapshot -> pacman plymouth -> theme to /usr/share/plymouth/themes/lwts -> plymouthd.conf Theme=lwts ->
-- mkinitcpio HOOKS += plymouth (after kms) -> /etc/kernel/cmdline += quiet splash ... -> plymouth-quit drop-in (fade out, then
-- quit --retain-splash: black hand-off to niri) -> limine-mkinitcpio (initramfs + Limine entries) -> checks.
-- Every edited file gets <file>.before-plymouth once (kept on reruns). Undo puts them back, removes the theme, drop-in and package.
local undo = arg[1] == "--undo"
local src = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lwts"
local THEME = "/usr/share/plymouth/themes/lwts"
local DROPIN = "/etc/systemd/system/plymouth-quit.service.d/lwts-fade.conf"
local FILES = { "/etc/plymouth/plymouthd.conf", "/etc/mkinitcpio.conf", "/etc/kernel/cmdline" }
local CMDLINE_ADD = { "quiet", "splash", "loglevel=3", "rd.udev.log_level=3", "systemd.show_status=auto", "rd.systemd.show_status=auto" }

local function say(s) io.write(":: ", s, "\n"); io.flush() end
local function sh(cmd) say("$ " .. cmd); local r = os.execute(cmd); if r ~= 0 and r ~= true then say("FAILED (" .. tostring(r) .. "): " .. cmd); os.exit(1) end end
local function q(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
local function read(p) local f = io.open(p, "r"); if not f then return nil end local s = f:read("*a"); f:close(); return s end
local function write(p, s) local f = assert(io.open(p, "w")); f:write(s); f:close() end
local function exists(p) local f = io.open(p, "r"); if f then f:close() return true end return false end

-- Nullify hides /etc/machine-id; limine names /boot/<id>/ after it, so the rebuild must see the real id (same as its pacman hooks)
local NH = "/usr/local/libexec/nullify-hook"
local function rebuild()
  local guard = exists(NH)
  if guard then sh(NH .. " pre") end
  say("$ limine-mkinitcpio"); local r = os.execute("limine-mkinitcpio")
  if guard then sh(NH .. " post") end
  if r ~= 0 and r ~= true then say("FAILED: limine-mkinitcpio"); os.exit(1) end
end

if os.getenv("USER") ~= "root" and io.popen("id -u"):read("*l") ~= "0" then say("run as root: pkexec /usr/bin/luajit " .. arg[0]); os.exit(1) end

if undo then
  sh("snapper -c root create --type single --cleanup-algorithm number --print-number -d 'before LWTS plymouth undo'")
  for _, p in ipairs(FILES) do
    if exists(p .. ".before-plymouth") then sh("cp -a " .. q(p .. ".before-plymouth") .. " " .. q(p)) end
  end
  if not exists("/etc/plymouth/plymouthd.conf.before-plymouth") then os.remove("/etc/plymouth/plymouthd.conf") end
  os.remove(DROPIN)
  sh("rm -rf -- " .. q(THEME))
  sh("systemctl daemon-reload")
  sh("pacman -Rns --noconfirm plymouth || true")
  rebuild()
  say("undone: theme, drop-in, package removed; files restored from *.before-plymouth")
  os.exit(0)
end

-- 1. snapshot (rollback point: limine Snapshots menu or `limine-snapper-restore`)
sh("snapper -c root create --type single --cleanup-algorithm number --print-number -d 'before LWTS plymouth'")
-- 2. package
sh("pacman -S --needed --noconfirm plymouth")
-- 3. theme
for _, f in ipairs({ "lwts.plymouth", "lwts.script", "logo.png", "dot-dim.png", "dot-lit.png", "dot-red.png", "label-pass.png" }) do
  if not exists(src .. "/" .. f) then say("missing " .. src .. "/" .. f); os.exit(1) end
end
sh("install -d -m 755 " .. THEME)
sh("install -m 644 " .. q(src) .. "/lwts.plymouth " .. q(src) .. "/lwts.script " .. q(src) .. "/*.png " .. THEME .. "/")
-- backups (once)
for _, p in ipairs(FILES) do
  if exists(p) and not exists(p .. ".before-plymouth") then sh("cp -a " .. q(p) .. " " .. q(p .. ".before-plymouth")) end
end
-- 4. daemon config
sh("install -d -m 755 /etc/plymouth")
write("/etc/plymouth/plymouthd.conf", "# LWTS (install.lua): theme + no show delay, so the splash fades in from the first frame\n[Daemon]\nTheme=lwts\nShowDelay=0\nDeviceTimeout=8\n")
-- 5. initramfs hook
local mk = read("/etc/mkinitcpio.conf")
local hooks = mk:match("\nHOOKS=%(([^)]*)%)")
if not hooks then say("no HOOKS=() line in /etc/mkinitcpio.conf"); os.exit(1) end
if not (" " .. hooks .. " "):find(" plymouth ", 1, true) then
  local nh = (" " .. hooks .. " "):gsub(" kms ", " kms plymouth ", 1)
  if not nh:find(" plymouth ", 1, true) then nh = (" " .. hooks .. " "):gsub(" systemd ", " systemd plymouth ", 1) end
  nh = nh:gsub("^ ", ""):gsub(" $", "")
  mk = mk:gsub("\nHOOKS=%([^)]*%)", function() return "\nHOOKS=(" .. nh .. ")" end, 1)
  write("/etc/mkinitcpio.conf", mk)
end
say("HOOKS=(" .. read("/etc/mkinitcpio.conf"):match("\nHOOKS=%(([^)]*)%)") .. ")")
-- 6. kernel command line
local cl = (read("/etc/kernel/cmdline") or ""):gsub("%s+$", "")
for _, tok in ipairs(CMDLINE_ADD) do
  if not (" " .. cl .. " "):find(" " .. tok .. " ", 1, true) then cl = cl .. " " .. tok end
end
write("/etc/kernel/cmdline", cl .. "\n")
say("cmdline: " .. cl)
-- 7. fade out before quitting, keep the (black) last frame for niri
sh("install -d -m 755 " .. q(DROPIN:match("^(.*)/")))
write(DROPIN, "# LWTS: fade the splash out (lwts.script listens for this message), then quit leaving the black frame for niri\n[Service]\nExecStart=\nExecStart=-/bin/sh -c '/usr/bin/plymouth --ping || exit 0; /usr/bin/plymouth display-message --text=lwts-fade; sleep 0.5; exec /usr/bin/plymouth quit --retain-splash'\n")
sh("systemctl daemon-reload")
-- 8. initramfs + Limine entries
rebuild()
-- 9. checks
sh("plymouth-set-default-theme | grep -qx lwts")
sh("grep -q 'splash' /boot/limine.conf")
sh("n=0; for f in $(find /boot -path '*/linux-*/initramfs*' ! -name '*fallback*' -type f); do n=$((n+1)); lsinitcpio \"$f\" | grep -q 'themes/lwts/lwts.script' && echo \"ok: $f\" || { echo \"no theme in $f\"; exit 1; }; done; [ $n -gt 0 ] || { echo 'no initramfs found under /boot'; exit 1; }")
sh("echo '-- /boot dirs:'; ls -d /boot/*/; echo '-- machine-id now:'; cat /etc/machine-id; echo '-- limine.conf:'; cat /boot/limine.conf")
say("DONE. Reboot to see it. Undo: pkexec /usr/bin/luajit " .. arg[0] .. " --undo")
