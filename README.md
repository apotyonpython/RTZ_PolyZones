# RTZ PolyZones v0.1.3

Create interactive zones in GTA 6 Story Mode. **Shift + left-click** a supported object to build a box around its model, or **left-click** individual corners to draw a custom shape. You can look around while editing, test the result with RTZ Target and export the coordinates to Lua.

[Download PolyZones v0.1.3 for Windows x64](https://github.com/apotyonpython/RTZ_PolyZones/releases/tag/v0.1.3) · [Get RTZ Mod Manager HF3](https://github.com/apotyonpython/RTZ-Mod-Manager/releases/tag/v0.1.0.3)

## Create a zone around an object

For example, you can turn a shipping container into a target without marking each corner by hand.

1. Stand near the container and enter `/pzcreate container` in QuickCMD. Without QuickCMD, press **Ctrl + Shift + F6** to start a draft with an automatic name.
2. Point at the container and **hold Shift while you left-click**. The editor reads the model dimensions and rotation, then previews a four-corner box around the object, from its base to its top.
3. Move the camera to check the fit. **Page Up / Page Down** adjusts the top. Hold **Shift** with those keys to adjust the bottom.
4. Press **F8** to save. To try a different object, **Shift + left-click** it before saving. **F7** restores the draft you had before the preview. **F9** cancels the draft.
5. Hold **Left Alt** near the saved zone and select **Interact** in RTZ Target. Use `/pzhide` to hide the outlines while keeping the interaction active.

**The zone stays where you saved it.** Moving the object later leaves the zone at its original coordinates. Automatic boxes work on individual props with readable model dimensions. For roads, building surfaces, people, vehicles or an irregular footprint, draw the area manually.

While the editor is open, it blocks normal movement, combat and vehicle controls and leaves camera look available. Your VISE noclip setting stays unchanged.

## Draw a custom zone

Start a draft with `/pzcreate garage` or **Ctrl + Shift + F6**. Left-click each corner in order around the perimeter. The yellow line previews the next edge and cyan lines mark placed edges. For a rectangle, click four corners and press **F8** to close the last edge and save.

| Control | Action |
| --- | --- |
| Shift + left-click | Preview a box fitted to a prop, or try another object. |
| Left-click | Add one manual corner. Holding the button adds no extra points. |
| F7 | Restore the draft before the box preview, undo a corner or cancel a pending click. |
| F8 | Validate and save a box or polygon with 3 to 12 corners. |
| F9 | Discard the draft. Cancelling an edit preserves the saved zone. |
| Page Up / Page Down | Raise or lower the top by 0.25 m. |
| Shift + Page Up / Page Down | Raise or lower the bottom by 0.25 m. |
| Ctrl + Shift + F7 | Show or hide saved boundaries. |

F6 alone does not place points. If the pointer stays centered, check the launcher’s cursor lock.

A cyan crosshair indicates a recent surface hit. A yellow one means the editor is checking the surface or has no hit yet. Click a visible surface within 75 m and outside the panel. Leave at least 10 cm between manual corners. Avoid crossing or overlapping edges. The initial height for a hand-drawn zone runs from 0.1 m below the lowest hit to 2 m above the highest.

## Install on Windows x64

Use **VISE 1.0.1 with Luau** and keep **RTZ Target** enabled. QuickCMD v0.5.0 is optional. Close the game and launcher and stop any previous desktop export with **Ctrl+C** before updating.

### RTZ Mod Manager

1. Download [RTZ Mod Manager v0.1.0.3 (HF3)](https://github.com/apotyonpython/RTZ-Mod-Manager/releases/tag/v0.1.0.3). Choose the full Windows ZIP or the optional patch for an existing installation. If the footer reads **v0.1.0 HF3**, you already have it.
2. Click **Check for updates**. Install or update **RTZ Target v0.1.6** and keep it enabled. HF3 also supports v0.1.5. If you saw “File in use by polyzones”, leave both mods installed and retry in HF3.
3. Choose **Install** or **Update** on **RTZ PolyZones**. If you disabled it earlier, switch it back on. To use a local ZIP, open **Manage → Install from file**, select `RTZ-PolyZones-v0.1.3-Windows-x64.zip` and confirm `v0.1.3`.
4. For automatic Lua export, choose **Manage → Open export folder** and run `Start-Desktop-Export.cmd`. Leave its window open to refresh `Created PolyZones.lua` on your Desktop.

### Manual installation

The standalone v0.1.3 installer requires **RTZ Target v0.1.5**. For Target v0.1.6, use HF3 above. Download the **Windows x64 ZIP** from the [v0.1.3 release](https://github.com/apotyonpython/RTZ_PolyZones/releases/tag/v0.1.3) for the updated editor, installer, plugin source and tests.

Extract the entire ZIP to a separate folder. Run `Install-PolyZones.cmd`, check the active VISE release folder and type **YES**. The installer recognizes the v0.1.0 through v0.1.2 editors, backs up replaced files and stops if it encounters unrecognized edits. To export, run `Start-Desktop-Export.cmd` from the extracted folder. For a custom game location, pass `-Root "D:\path\to\release"` to the export launcher.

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

- If the HUD says “Waiting for rtz-pz-cursor.asi”, check that the plugin is in the active release\plugins directory and restart the game. Both “RTZ PZ Cursor 0.1.1 loaded” and “RTZ PZ Creator 0.1.3 loaded” should appear in vise.log.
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

Data lives at `release\scripts\.data\rtz_polyzones_runtime.json` using VISE's storage. **Keep PolyZones and Target enabled for interactions.** Use `/pzhide` to hide the outlines. Your zones survive restarting the game. Do not modify storage while the game is running.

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
