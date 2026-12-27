{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  wrapGAppsHook3,
  glib,
  gdk-pixbuf,
  at-spi2-core,
  wayland,
  libxkbcommon,
  libxcb,
  harfbuzz,
  fontconfig,
  freetype,
  xz,
  curl,
  vulkan-loader,
  gtk4,
  librsvg,
  webp-pixbuf-loader,
  gsettings-desktop-schemas,
  hicolor-icon-theme,
  zenity,
  python3Packages,
}:

let
  version = "0.5.0-beta.1";
  tag = "v${version}";
  # Commit the annotated release tag points at. Release assets are addressed
  # by tag, so the URL below uses `tag` rather than `rev`.
  rev = "dccb5de4637b6a43721bd06d48ab329f6012bef2";

  asset = "FullBleed-${version}-linux-x86_64.tar.gz";

  src = fetchurl {
    name = asset;
    url = "https://github.com/afomera/fullbleed/releases/download/${tag}/${asset}";
    # SRI of the release archive itself: fetchurl hashes the tarball, not its
    # extracted contents.
    hash = "sha256-heMpjm/RZo02dXgGued57gjEAFFzDT+7SRHInGXAtL4=";
  };

  runtimeLibs = [
    # wgpu-native dlopen()s the Vulkan loader instead of linking it, so it is
    # invisible to autoPatchelfHook and must be on LD_LIBRARY_PATH.
    vulkan-loader
    # linux/print.c dlopen()s libgtk-4.so.1 for the native print dialog.
    gtk4
  ];

  runtimeTools = [
    # File dialogs invoke zenity outside KDE (or kdialog when present on PATH).
    zenity
    # PDF export and printing run the `weasyprint` CLI. nixpkgs exposes it as
    # the Python package, whose output ships the executable at bin/weasyprint.
    python3Packages.weasyprint
    # GIO is used for desktop links and file associations.
    glib
  ];
in
stdenv.mkDerivation {
  pname = "fullbleed";
  inherit version src;

  # The release archive extracts to a versioned top-level directory.
  sourceRoot = "FullBleed-${version}-linux-x86_64";

  strictDeps = true;

  nativeBuildInputs = [
    autoPatchelfHook
    wrapGAppsHook3
  ];

  buildInputs = [
    # DT_NEEDED libraries of bin/fullbleed.
    glib
    gdk-pixbuf
    at-spi2-core
    wayland
    libxkbcommon
    libxcb
    harfbuzz
    fontconfig
    freetype
    xz
    curl
    stdenv.cc.cc.lib

    # GdkPixbuf loaders. Adding these lets the setup hook see their caches;
    # the wrapper below overrides it with a merged SVG + WebP cache.
    librsvg
    webp-pixbuf-loader

    # Also listed here so autoPatchelfHook patches their ELF dependencies and
    # wrapGAppsHook3 can collect their schemas/data.
    vulkan-loader
    gtk4
    gsettings-desktop-schemas
    hicolor-icon-theme
  ];

  installPhase = ''
    runHook preInstall

    install -Dm755 bin/fullbleed $out/bin/fullbleed
    install -Dm755 lib/fullbleed/libwgpu_native.so $out/lib/fullbleed/libwgpu_native.so

    install -Dm644 share/applications/fullbleed.desktop \
      $out/share/applications/fullbleed.desktop
    install -Dm644 share/applications/fullbleed-themes.desktop \
      $out/share/applications/fullbleed-themes.desktop
    install -Dm644 share/icons/hicolor/64x64/apps/fullbleed.png \
      $out/share/icons/hicolor/64x64/apps/fullbleed.png
    install -Dm644 share/doc/fullbleed/README.md \
      $out/share/doc/fullbleed/README.md
    install -Dm644 share/doc/fullbleed/copyright \
      $out/share/doc/fullbleed/copyright
    install -Dm644 README.txt $out/share/doc/fullbleed/README.txt

    # GdkPixbuf reads loaders from one cache file. Merge librsvg's cache
    # (built-in loaders plus SVG) with the WebP loader cache so diagrams,
    # equations and WebP images load without an ambient GDK_PIXBUF_MODULE_FILE.
    install -d $out/lib/gdk-pixbuf-2.0/2.10.0
    cat \
      ${lib.getLib librsvg}/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache \
      ${lib.getLib webp-pixbuf-loader}/lib/gdk-pixbuf-2.0/2.10.0/webp-loaders.cache \
      > $out/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache

    runHook postInstall
  '';

  preFixup = ''
    # wrapGAppsHook3 builds the wrapper from gappsWrapperArgs. LD_LIBRARY_PATH
    # covers libraries FullBleed dlopen()s, which are not DT_NEEDED entries;
    # PATH supplies the helpers called for dialogs and PDF export.
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
      --prefix PATH : ${lib.makeBinPath runtimeTools}
      # Override the cache chosen by gdk-pixbuf's setup hook with the merged
      # SVG + WebP cache installed above.
      --set GDK_PIXBUF_MODULE_FILE "$out/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache"
      # FullBleed renders through wgpu-native's Vulkan backend. Keep this
      # overridable for users who need to select another backend.
      --set-default WGPU_BACKEND vulkan
    )
  '';

  passthru = { inherit rev tag; };

  meta = {
    description = "Markdown editor and viewer with visual editing and preview modes";
    longDescription = ''
      FullBleed is a Markdown editor and viewer with source, visual and
      preview views, tabs, themes, Mermaid/math rendering, HTML/PDF export and
      optional MCP integration. This package repackages the upstream Linux
      x86_64 release archive, a prebuilt binary built with Blood.
    '';
    homepage = "https://github.com/afomera/fullbleed";
    downloadPage = "https://github.com/afomera/fullbleed/releases/tag/${tag}";
    changelog = "https://github.com/afomera/fullbleed/releases/tag/${tag}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "fullbleed";
  };
}
