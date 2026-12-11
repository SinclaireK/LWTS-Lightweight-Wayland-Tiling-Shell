// Settings -> Appearance -> Live wallpaper (used by MacSettings > Wallpaper)
import QtQuick
import qs.core

QtObject {
  property string section: "appearance"
  function choice(label, desc, options, get, set) { return { type: options.length > 3 || options.some(o => String(o[1]).length > 18) ? "cycle" : "choice", label, desc, options, get, set } }
  function header(label) { return { type: "header", label } }
  function tab(label) { return { type: "tab", label } }
  property var rows: [
    tab("Live wallpaper"),
    header("Video wallpaper"),
    choice("Fit", "How a video wallpaper fills the screen", [["crop", "Crop"], ["fit", "Fit"], ["stretch", "Stretch"]],
           () => Prefs.get("livewall_fit", "crop"), v => Prefs.set("livewall_fit", v)),
    choice("Pause in Lite mode", "Stops decoding while playing or in Lite", [["on", "On"], ["off", "Off"]],
           () => Prefs.get("livewall_pause_game", true) !== false ? "on" : "off", v => Prefs.set("livewall_pause_game", v === "on")),
    choice("Pause under fullscreen", "Stops decoding when a fullscreen window is focused", [["on", "On"], ["off", "Off"]],
           () => Prefs.get("livewall_pause_fs", true) !== false ? "on" : "off", v => Prefs.set("livewall_pause_fs", v === "on")),
    choice("Mute audio", "Keep video wallpapers silent", [["on", "On"], ["off", "Off"]],
           () => Prefs.get("livewall_muted", true) !== false ? "on" : "off", v => Prefs.set("livewall_muted", v === "on")),
  ]
}
