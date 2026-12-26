# RTZ PolyZones v0.1.2

Draw interactive zones in Story Mode with the mouse. **Left-click** each corner, follow the live guide and press **F8** to close and save. F6 no longer places points. Hide outlines without disabling RTZ Target interactions.

The included Windows PowerShell fix lets Desktop Export refresh an existing `Created PolyZones.lua` after you change a zone. It resolves the “path is not of a legal form” error.

[Download the latest release](https://github.com/apotyonpython/RTZ_PolyZones/releases/latest) including the installer, plugin source and tests.

## Install on Windows x64

Use **VISE 1.0.1** with Luau and **RTZ Target v0.1.5** enabled. QuickCMD v0.5.0 is optional. Close the game and launcher and stop any previous export watcher with **Ctrl+C** before updating.

### RTZ Mod Manager

1. For the original v0.1.0 manager or HF1, close the app and apply the **HF2** patch once. It adds support for all seven PolyZones files and keeps the QuickCMD fix.
2. Open the manager and confirm RTZ Target v0.1.5 is enabled. Go to **Updates → Check for updates** and choose **Update** for RTZ PolyZones. For a first install, choose **Install** from the mod library.
3. For a local package, use **Mod library → RTZ PolyZones → Manage → Install from file**, select `RTZ-PolyZones-v0.1.2-Windows-x64.zip` and confirm the tag `v0.1.2`.
4. Review any existing files before applying. The manager installs four Luau files, the cursor plugin and two export tools. Keep your saved zones and settings.
5. For automatic Lua export, open **Manage → Open export folder** and run `Start-Desktop-Export.cmd`. Leave its window open. It reads saved zones immediately and updates the file on your Desktop.

### Manual installation

Extract the entire release ZIP to a separate folder. Run `Install-PolyZones.cmd`, check the active VISE release folder and type **YES**. The installer recognizes the v0.1.0 and v0.1.1 editors, backs up replaced files and stops if it encounters unrecognized edits. To export, run `Start-Desktop-Export.cmd` from the extracted folder. For a custom game location, pass `-Root "D:\path\to\release"` to the export launcher.

## Start drawing

In Story Mode, use `/pzcreate garage` in QuickCMD or toggle the editor with **Ctrl+Shift+F6**. The shortcut works without QuickCMD.

## Draw a square

1. Move the crosshair to the first corner and **left-click**. A numbered dot marks the hit.
2. Move left. The yellow guide follows your cursor. Click a second time to fix that edge in cyan.
3. Click the third and fourth corners in order around the perimeter. The faint outline previews the closing edge and height.
4. Press **F8** to connect the last corner to the first and save. You only need four clicks. A square depends on where you put the corners.

| Control | Action |
| --- | --- |
| Left mouse button | Add one corner per click. Holding the button does not draw extra points. |
| F7 | Undo the last corner or pending click. |
| F8 | Validate and save a polygon with 3 to 12 corners. |
| F9 | Discard the draft. Cancelling an edit leaves the saved zone intact. |
| Page Up / Page Down | Raise or lower the top by 0.25 m. |
| Shift + Page Up / Page Down | Raise or lower the bottom by 0.25 m. |
| Ctrl+Shift+F7 | Show or hide saved zones. |

F6 and Shift+F6 no longer place points. The launcher may still use F6 for its own mouse lock. If the pointer stays centered or the camera turns as you move, toggle the launcher's cursor lock. The editor requests camera-look and attack suppression only while drawing and keeps attack suppressed until you release a held click.

A cyan crosshair indicates a recent surface hit. A yellow one means the editor is checking the surface or has no hit yet. Each click checks its own ray up to 75 m away. The panel ignores clicks. Leave at least 10 cm between corners. Use a simple perimeter without crossed edges, redundant points or overlapping segments. Initial height runs from 0.1 m below the lowest hit to 2 m above the highest.

## Screenshots

| QuickCMD commands | First saved zone |
| --- | --- |
| ![QuickCMD suggests the PolyZones commands](quickcmd.jpg) | ![The cyan boundaries of zone_001 in the parking lot](zone-001.jpg) |
| **Zone around a shipping container** | **Cursor outside the target** |
| ![An angled view of zone_002 with its interaction prompt](zone-002.jpg) | ![The cursor is outside the zone and no prompt appears](outline.jpg) |
| **Boundaries visible** | **Boundaries hidden** |
| ![RTZ Target shows Interact for zone_002 with the outline visible](target.jpg) | ![The same interaction stays active after pzhide](hidden.jpg) |

### Desktop Lua export

`Created PolyZones.lua` contains the points, height limits, dimensions and center of each saved zone.

![Two saved zones in the generated Lua file, open in VS Code](desktop-export.png)

## Troubleshooting

- If the HUD says “Waiting for rtz-pz-cursor.asi”, check that the plugin is in the active release\plugins directory and restart the game. Both “RTZ PZ Cursor 0.1.1 loaded” and “RTZ PZ Creator 0.1.2 loaded” should appear in vise.log.
- If the cursor disappears, focus the game and close the VISE menu or QuickCMD console. Release the mouse button before clicking again.
- If no point appears, click a visible surface within range. If the latest corner is still pending, wait for its marker before saving.

## Interaction

After saving, aim at the zone with **Left Alt** and select **Interact** using Enter or a click. By default the ray needs to reach the zone within 4.5 m of the player, inside its height limits, with no nearer obstruction. Home remains entity-only. The default action emits an event. A separate script supplies the actual shop, garage or door behavior.

## Commands (with QuickCMD extension)

| Command | Behavior |
| --- | --- |
| `/pzcreate [name]` | Start a new draft. If you omit the name, the editor assigns zone_001, zone_002 and so on. |
| `/pzdelete [name]` | Remove last-created saved zone, or specify a name. Removes interaction and updates export. |
| `/pzshow` | Show saved polygon prisms. |
| `/pzhide` | Hide the visual debugging outlines. Saved zones remain active. |
| `/pzedit <name>` | Reopen a saved zone. Undo corners from the end, add new ones, or adjust Z bounds. Save replaces the original. Cancel preserves it. |
| `/pzlist` | List saved names in the creator HUD and vise.log. |
| `/pzexport` | Request another desktop export (companion must be running). |

Names are case-sensitive: 1–32 letters, digits, dots, underscores, hyphens. The default hidden state is restored every time the editor loads. Debug visibility has no effect on targeting.

## Persistent data and generated export

Data lives at `release\scripts\.data\rtz_polyzones_runtime.json` using VISE's storage. **Keep the runtime + patched target installed for existing zones to work. The visual editor can be removed/disabled.** Your zones survive restarting the game. Do not modify storage while the game is running.

Start-Desktop-Export writes to the actual Windows Desktop folder (including redirected Desktop) as **Created PolyZones.lua**. It checks saved zone data every 750 ms. If you close the companion, gameplay and saving still work. Restarting it catches up with the latest saved state. The file contains every zone's ordered XYZ points, name, label, event, minZ/maxZ, range, bounding-box center, X/Y width and length, height, footprint area and perimeter. All measurements use the game's world units (metres). Width and length follow the world X and Y axes. Center is the axis-aligned bounding-box center, which may lie outside a concave polygon.

The Lua module returns a data table. See desktop/example-created-polyzones.lua. Only the generated file is updated. An unrelated same-named Desktop file is never overwritten. Use the output as a reference or copy it to a separate file before editing. No exporter network access is needed.

### Connect a custom action

In a separate VISE .luau script, listen for default selections.

```lua
vise.events.on("rtz.polyzone.selected", function(data)
    if data.name == "garage" then
        vise.log("Garage target selected")
        -- Queue your garage script's real action here.
    end
end)
```

For custom label/event/range, load the runtime via `vise.exports.has("rtz_polyzones.save")` and use `vise.exports.call("rtz_polyzones.save", zone, true)` to update a zone returned by `rtz_polyzones.get`. Pass false to register a new zone. This example defines a garage entrance.

```lua
{
    name = "garage",
    points = { {x=50,y=100,z=10}, {x=56,y=100,z=10}, {x=56,y=104,z=10}, {x=50,y=104,z=10} },
    minZ=10, maxZ=13, range=4.5,
    label="Open garage", event="mygarage.open"
}
```

Provide your own event listener. Do not call game natives in arbitrary callbacks. Queue work for vise.on_tick. The save export validates and persists immediately. `rtz_polyzones.delete(name)` removes a zone. `list`, `get`, and `revision` return data. The target uses the runtime's `ray` and `activate` exports automatically. No per-zone target registration call is needed.

## Build and tests

The Windows x64 cursor plugin is prebuilt. To rebuild it from source, use an x64 Native Tools Command Prompt and run the following commands from the package root. Substitute the path to your VISE 1.0.1 SDK headers.

```bat
set "SDK=C:\path\to\VISE-1.0.1\sdk\include"
call source\build.cmd "%SDK%"
cl /nologo /std:c++20 /EHsc /MT /I"%SDK%" tests\cursor_host.cpp user32.lib
cursor_host.exe
cl /nologo /std:c++20 /EHsc /MT /I"%SDK%" tests\cursor_sample.cpp user32.lib
cursor_sample.exe
lua tests/target_regression.lua
```

The script tests use Lua 5.3 or 5.4 with a mock VISE environment. They cover projection, line previews, click ordering, targeting, geometry, editing and storage. The native tests check plugin registration, mouse coordinates and focus handling. Windows installation was tested in temporary folders. 

The runtime retains its 0.1.0 data format and limits of 16 zones, 12 points per zone, 250 m width and length, and 0.1–100 m height.
