# fullbleed-nix

Nix packaging for [`afomera/fullbleed`](https://github.com/afomera/fullbleed),
the FullBleed Markdown editor and viewer (Linux beta). This pin follows
`v0.5.0-beta.1` as requested. This is an unofficial packaging repository and is
not affiliated with upstream.

## How the derivation works

Upstream distributes Linux as a prebuilt x86_64 `.tar.gz` built with Blood
0.0.23 and `wgpu-native`; Blood is not in nixpkgs, so the derivation repackages
the signed release archive rather than rebuilding from source.

- `fetchurl` pins the release tarball and verifies its SRI hash.
- The archive's `bin/fullbleed` and `lib/fullbleed/libwgpu_native.so` are
  installed side by side. The binary's upstream `RUNPATH`
  (`$ORIGIN/../lib/fullbleed`) continues to find the bundled wgpu library.
- `autoPatchelfHook` and `buildInputs` provide the binary's `DT_NEEDED`
  libraries (GLib/GIO, GdkPixbuf, ATK/AT-SPI, Wayland, XKB, XCB, HarfBuzz,
  Fontconfig, FreeType, liblzma, libcurl, libgcc).
- `wgpu-native` dlopen()s the Vulkan loader at runtime, and the native print
  dialog dlopen()s `libgtk-4.so.1`; both `vulkan-loader` and `gtk4` are placed
  on `LD_LIBRARY_PATH` by the wrapper. The host still supplies the actual GPU
  Vulkan driver (Mesa/NVIDIA through NixOS `hardware.graphics`).
- GdkPixbuf loaders are supplied for SVG (`librsvg`) and WebP
  (`webp-pixbuf-loader`). Their caches are merged into
  `$out/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache`, and the wrapper sets
  `GDK_PIXBUF_MODULE_FILE` to it.
- `wrapGAppsHook3` supplies XDG data directories, GIO modules and GSettings
  schemas. The wrapper also puts `zenity` (file dialogs), the WeasyPrint CLI
  from `python3Packages.weasyprint` (PDF export/print) and GLib's GIO tools on
  `PATH`. `WGPU_BACKEND=vulkan` is set as an overridable default.
- Upstream desktop entries, icon, README and third-party copyright notices are
  installed under `$out/share`.

## Usage

```sh
nix-build default.nix --no-out-link   # classic entry point
nix build .#                          # flake
nix run . -- --help                   # run the CLI
nix profile install .#fullbleed       # install into the user profile
```

Run `fullbleed` to start the GUI. Files can be opened with
`fullbleed open README.md`, or through the installed Markdown/desktop entries.

## Flake input and overlay

```nix
{
  inputs.fullbleed = {
    url = "path:/path/to/fullbleed-nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  # NixOS configuration
  nixpkgs.overlays = [ inputs.fullbleed.overlays.default ];
  # then add `pkgs.fullbleed` to environment.systemPackages or home.packages
}
```

The overlay exposes `pkgs.fullbleed`. The flake's own packages are built from
`nixos-26.05`; an overlay used from a NixOS configuration follows the host's
nixpkgs instance.

## Requirements

- NixOS/Linux `x86_64` with Wayland or X11 (Wayland uses `text-input-v3`).
- A working Vulkan driver for the GPU. Without one the app exits with
  `FullBleed could not open a window. Check the display and Vulkan driver.`
- A desktop session. `zenity` is bundled for file dialogs; KDE users with
  `kdialog` on `PATH` get KDE's dialog automatically. Set
  `FULLBLEED_FILE_DIALOG=path` to skip the helper.
- Optional: CJK fonts (`noto-fonts-cjk-sans`/`fonts-noto-cjk`) for Chinese,
  Japanese and Korean glyphs. System fonts are discovered through Fontconfig.

PDF export and printing call the bundled WeasyPrint CLI; the native print
dialog needs GTK 4.14+ (nixos-26.05 provides GTK 4.22). Keyboard shortcuts,
MCP setup and configuration details are in
`$out/share/doc/fullbleed/README.md`.

## Updating

```sh
./update.sh                       # latest non-draft release (includes prereleases)
TAG=v0.5.0-beta.1 ./update.sh     # resolve a specific tag
./update.sh --build               # update and build
```

`update.sh` needs `curl`, `git`, `jq` and `nix`. It picks the Linux x86_64
release tarball, dereferences annotated tags, computes the archive's SRI hash
with `nix store prefetch-file --json` and rewrites `version`, `rev` and `hash`
in `package.nix`. It is idempotent when run against the pinned tag.

## Files

| File | Purpose |
| --- | --- |
| `package.nix` | callPackage derivation (binary repackaging, patching, wrapper, meta) |
| `default.nix` | `nix-build` entry point |
| `flake.nix` | `packages.<system>.{fullbleed,default}` and `overlays.default` |
| `flake.lock` | pinned `nixos-26.05` input |
| `update.sh` | bump version, rev and source hash |
| `README.md` | this file |

## Licence

The packaging expression is distributed under the MIT licence, matching
upstream. Upstream FullBleed is MIT (`lib.licenses.mit`); bundled third-party
notices (icons, `wgpu-native`, etc.) are installed at
`$out/share/doc/fullbleed/copyright`.
