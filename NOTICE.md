# Third-party notices

This project builds on and includes work from the following open-source projects.

## VISE (VI Script Extender)

- Project: https://github.com/letilav0/VISE
- License: MIT
- Used as an external runtime dependency. The build script downloads
  `VISE-Runner-Bundle-1.1.0-windows-x64.zip` from the official GitHub release and
  assembles its runtime files (`vise_core.dll`, `ViceHook.dll`, `vise-luau.asi`,
  `profiles/`, and metadata) into the ready-to-use Tequila package. VISE binaries
  are not committed to this repository.
- `scripts/lib/npc_director.luau` and `scripts/lib/world_nav.luau` are part of the
  VISE Luau standard library and are included under VISE's MIT license.

## Minimal Outfits (original Luau mod)

- Author: ProBaishok
- Source: https://gitlab.com/probaishok/gta6-minimal-outfits
- Version: 3.7.0
- License: MIT
- `scripts/minimal_outfits.luau` is a modified version of the original script.
  Modifications include protagonist-only F12 toggling, direct per-item stripping,
  protection for holsters/jewellery/armor/glasses/hats/masks/headphones, safer
  restore, PERSCHAR synchronization, and persistent guard recovery.

## Tequila

- Project: https://github.com/recompdev/tequila
- License: GPL-3.0-or-later
- Tequila itself is not included in this repository. `src/MinimalOutfits.cpp` is
  an independent native loader that follows Tequila's documented `mods\*.dll`
  mod format.

## GTA VI

This is an unofficial fan-made modification. It is not affiliated with,
endorsed by, or sponsored by Rockstar Games or Take-Two Interactive. Grand Theft
Auto and GTA are trademarks of their respective owners. No game files are
included in this repository.
