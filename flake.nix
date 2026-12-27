{
  description = "FullBleed — Markdown editor and viewer (Linux beta)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
  };

  outputs =
    { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];

      pkgsFor = system: import nixpkgs { inherit system; };

      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f (pkgsFor system));
    in
    {
      packages = forAllSystems (pkgs: rec {
        fullbleed = pkgs.callPackage ./package.nix { };
        default = fullbleed;
      });

      overlays.default = final: _prev: {
        fullbleed = final.callPackage ./package.nix { };
      };
    };
}
