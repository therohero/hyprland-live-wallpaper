# Wallpaper project

The desktop background is a live scene drawn by Quickshell (Hyprland, 1920x1080).
`hyprpaper` is no longer used.

Style: strictly solid colour fills in the scene. No gradients, no transparency.

## Files

- `wallpaper.py` makes `wallpaper.svg` / `wallpaper.png`, the source of the landscape shapes
- `make_sounds.py` synthesises the rain and thunder sounds (wind is silent on purpose)
- `export_scene.py` copies those shapes to `~/.config/quickshell/SceneData.js`
- `~/.config/quickshell/`
  - `Desktop.qml` background window: scene, desktop icons, music star
  - `Scene.qml` sky, sun/moon, weather, seasons, water
  - `SceneState.qml` clock, season, CPU choppiness, pause when covered
  - `MusicStar.qml`, `Notifications.qml` (bird delivery)
  - `Ambience.qml` weather sounds, only while no window is on screen and no music plays
  - `LyricsTree.qml` hover the fourth pine from the left: lyrics from lrclib.net
  - `Bar.qml`, `HoverPopup.qml`, `BarStyle.qml` bar, hover cards, colours from the scene
  - `ThemedCard.qml` card style of `Launcher.qml` and `CityPicker.qml`
  - `RainState.qml` Open-Meteo weather (rain, snow, lightning are drawn in `Scene.qml`,
    behind windows)

Sun and moon follow the sunrise and sunset of the saved city (`Scene.qml`).

Colour palettes are in `SceneState.qml` (shared by scene and bar). Sun position and
animation live in the QML files, not in `wallpaper.py`.

The snow on the left mountain shows RAM use. Two other peaks get snow only in winter.

## After every change, always update Quickshell

Do this without waiting to be asked.

1. Only if `wallpaper.py` changed:

       python3 wallpaper.py && rsvg-convert wallpaper.svg -o wallpaper.png && python3 export_scene.py

2. Restart Quickshell and check the log for errors:

       pkill -x quickshell; sleep 2; hyprctl dispatch 'hl.dsp.exec_cmd("quickshell")'; sleep 5; qs log | grep -E 'ERROR|caused'

   Then check `pgrep -x quickshell` shows one process. Do not use `qs kill`: Quickshell can
   crash while shutting down that way and relaunch itself, leaving two.

3. Look at the result with `grim` on an empty workspace, then switch the user back.

## Testing

    qs ipc call scene time 23          # hour of day
    qs ipc call scene weather snow     # clear | cloudy | rain | snow | thunder
    qs ipc call scene season winter    # spring | summer | autumn | winter
    qs ipc call scene wind 0.8         # wind strength 0..1
    qs ipc call scene cpu 1            # water choppiness 0..1
    qs ipc call scene ram 80           # snow line on the left mountain, percent
    qs ipc call scene auto             # back to live values (always do this afterwards)
    qs ipc call scene status
    notify-send "Test" "bird delivery"
