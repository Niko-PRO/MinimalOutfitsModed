# Minimal Outfits Moded — Native Tequila Mod

**English** | [Русский](README.ru.md)

A native Tequila mod for GTA VI (`1.0.2.1`) that toggles Jason and Lucia between dressed and undressed with a single key. The mod is packaged as a native `.dll` for Tequila's `mods` folder and carries its own VISE Luau runtime inside the mod folder.

> Unofficial fan-made mod for offline single-player. Not affiliated with Rockstar Games or Take-Two Interactive. No game files are included.

## Features

- **F12 toggles the protagonists** — Jason and Lucia (player and partner) are stripped or restored together.
- **NPC stripping is disabled** — only the two protagonists are affected.
- **Accessories stay on** — holsters, glasses/shades/goggles, hats/caps/helmets/bandanas, masks, headphones, body armor/vests, watches, bracelets, necklaces, rings, and jewellery are never removed.
- **Complete strip** — socks, shoes, shirts, pants, underwear, etc. are removed; no fallback garment is kept.
- **Game re-dress is handled** — if GTA re-adds default shirt/pants (for example when equipping glasses or headphones on a bare character), the watchdog removes those clothes again without touching protected accessories.
- **Save-safe restore** — restoring rebuilds the stripped look, syncs the persistent character (`PERSCHAR`), and keeps a guard snapshot. If the game is closed before the restored outfit is saved, the next launch repairs the missing clothes automatically.
- **Swap-safe** — F12 and the watchdog ignore frames while Jason/Lucia are swapping, and each restore is checked against the real character identity.
- **Native Tequila entry** — `MinimalOutfits.dll` is loaded by Tequila's native mod loader and starts its bundled VISE runtime from `mods\MinimalOutfits\`.

## Controls

| Key | Action |
| --- | --- |
| **F12** | If dressed: strip Jason and Lucia. If undressed: restore their clothes and disable the mode. |

Only plain **F12** is active. `Shift+F12`, `Ctrl+F12`, `Alt+F12`, and `F11` do nothing. F12 is ignored while the game is switching between Jason and Lucia.

## Requirements

- Windows 10/11 x64.
- GTA VI PC build **1.0.2.1**.
- **Tequila 0.8.0 or newer** (verified with Tequila 0.8.0; classic engine).
- A legal copy of the game. Offline story mode only.

## Installation

1. Download the latest release ZIP or build the package from source (see below).
2. Copy **both** of these into Tequila's `mods` folder (for example `X:\Games\tequila\mods\`):

   ```text
   MinimalOutfits.dll
   MinimalOutfits\
   ```

   The `MinimalOutfits` folder is required runtime data. The DLL alone will not work.
3. Open **Tequila Launcher → Mods**, press **Refresh**, and make sure `MinimalOutfits.dll` is enabled.
4. Start the game through Tequila and press **F12** in free roam.

If F12 is used by ReShade or another overlay for screenshots, rebind that overlay first.

## Build from source

Requirements:

- Windows PowerShell 5.1+
- Visual Studio 2022 Build Tools with the **MSVC v143 x64** toolchain
- Internet access for the first build (downloads the official VISE 1.1.0 runner bundle)

Run from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

or double-click `build.cmd`.

The script:

1. Downloads `VISE-Runner-Bundle-1.1.0-windows-x64.zip` from the official VISE release and verifies its SHA-256.
2. Compiles `src\MinimalOutfits.cpp` into `dist\MinimalOutfits.dll` with MSVC.
3. Assembles the ready-to-install package:

   ```text
   dist\
     MinimalOutfits.dll
     MinimalOutfits\
       vise_core.dll
       ViceHook.dll
       vise-bundle.json
       vise.ini
       profiles\
       plugins\vise-luau.asi
       scripts\minimal_outfits.luau
       scripts\lib\npc_director.luau
       scripts\lib\world_nav.luau
   ```

Options: `-Clean` rebuilds from scratch, `-SkipDownload` uses an already cached VISE bundle in `.cache\`.

## Repository layout

```text
.
├── src\MinimalOutfits.cpp          Native Tequila loader DLL source
├── scripts\
│   ├── minimal_outfits.luau        Mod logic (VISE Luau)
│   └── lib\
│       ├── npc_director.luau       VISE Luau library
│       └── world_nav.luau          VISE Luau library
├── runtime\
│   └── vise.ini                    VISE runtime configuration
├── build.ps1 / build.cmd           Reproducible build script
├── README.md / README.ru.md
├── NOTICE.md                       Third-party notices
└── LICENSE                         MIT
```

## How it works

`MinimalOutfits.dll` is a small native DLL. When Tequila loads it from `mods\`, it starts a worker thread, loads `vise_core.dll` from `mods\MinimalOutfits\`, and calls `vise_core_bootstrap`. VISE then loads `plugins\vise-luau.asi` and runs `scripts\minimal_outfits.luau`.

The Luau script:

- reads the protagonist's current outfit and equipped category data;
- strips only unprotected clothing directly via `PED::_REMOVE_OUTFIT_KIT_FROM_PED`;
- never rebuilds the outfit collection while stripping, avoiding the original outfit-reapply loop and facial-hair artifacts;
- restores clothing by copying the current look, adding the saved removed kits and applying the loaded collection once;
- syncs `PERSCHAR` from the restored ped with `PERSCHAR::_UPDATE_PERSCHAR_FROM_PED`;
- stores removed kits in a guard snapshot (`scripts\.data\minimal_outfits.json`) so the next launch can repair missing clothes if the game was closed before saving.

## Logs and troubleshooting

After launching through Tequila, check:

- `mods\MinimalOutfits\loader.log` — DLL bootstrap status. Expected:
  ```text
  loader: vise_core.dll loaded
  loader: vise_core_bootstrap returned 1
  ```
- `mods\MinimalOutfits\vise.log` — VISE runtime log. Expected markers:
  ```text
  vise_core bootstrap started; version=1.1.0
  matched target image: build='1.0.2.1'
  loaded plugin 'vise-luau.asi'
  minimal_outfits v3.7 protag-only-r13 cargado OK
  ```

If `vise.log` stays at "waiting for a game image" or `loader.log` reports an error, Tequila may be running its **Experimental Native PC renderer** instead of the classic engine. Send both logs when opening an issue.

### Save reminder

F12 restores the character live. If you close the game before the next autosave or manual save, the disk save can still contain the stripped state. The guard snapshot repairs missing clothes automatically on the next launch; after restoring, wait for an autosave or save manually. The in-game toast reminds you of this.

## Known limitations

- Equipping an accessory on a fully bare character can make GTA re-add a default shirt/pants for a moment; the watchdog removes them within about half a second.
- NPC stripping, preview spawning and NPC reactions are not included in this build.
- The mod is intended for offline single-player only. Do not use it in online modes.
- The native loader targets Tequila's classic engine. Native PC renderer compatibility is not guaranteed.

## Credits

- **ProBaishok** — original [Minimal Outfits](https://gitlab.com/probaishok/gta6-minimal-outfits) Luau mod (MIT).
- **letilav0 / VISE contributors** — [VISE](https://github.com/letilav0/VISE) runtime and Luau standard library (MIT).
- **recompdev / Tequila contributors** — [Tequila](https://github.com/recompdev/tequila) launcher and native mod loader.

See [NOTICE.md](NOTICE.md) for license details.

## License

MIT. See [LICENSE](LICENSE).
