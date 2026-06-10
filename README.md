# resynthesizer for GIMP 3.x on macOS

Installs the [resynthesizer](https://github.com/bootchk/resynthesizer) plugin suite on macOS for GIMP 3.x, without MacPorts.

Builds against GIMP.app's own bundled libraries, so nothing extra is needed at runtime.

## Requirements

- macOS with GIMP 3.x installed (`brew install --cask gimp`)
- [Homebrew](https://brew.sh)
- Xcode Command Line Tools (`xcode-select --install`)

## Install

```sh
bash install-resynthesizer-gimp3-macos.sh
```

Restart GIMP. The plugins appear under:
- **Filters > Enhance > Heal Selection** — remove objects/blemishes using surrounding texture
- **Filters > Enhance > Heal Transparency** — fill transparent areas (layer needs alpha channel)
- **Filters > Map > Resynth Controls** — direct engine access
- **Filters > Map > Map Style**, **Render Texture**, **Uncrop**, etc.

> **Heal Selection** requires an active selection. Draw around what you want to remove, then run the filter.
>
> **Heal Transparency** requires a layer with transparency. Add one via **Layer > Transparency > Add Alpha Channel**.

## Uninstall

```sh
bash install-resynthesizer-gimp3-macos.sh uninstall
```

Removes all installed plugins. Build deps installed by this script are cleaned up automatically at the end of install, so there's nothing extra to remove.

## How it works

GIMP.app bundles all its runtime libraries but ships no header files. This script:

1. Downloads the GIMP source tarball for the matching version (headers only — GIMP is never compiled)
2. Clones the `resynthesizer3` branch of bootchk/resynthesizer
3. Builds with Meson, linking against GIMP.app's bundled `.dylib` files via `@rpath`

Tested on macOS with GIMP 3.2.4 (Intel/x86_64).
