{
  description = "tourney-upload — zip tournament Slippi replays off a USB stick and upload them to Google Drive";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        # Runtime deps the script reaches for. With these on PATH the script's
        # `have`/`with_tool` helper runs them directly and never shells out to nix-shell.
        runtimeDeps = with pkgs; [
          bash coreutils gnused gawk zip rclone elixir util-linux udisks2 findutils
        ];
        tourney-upload = pkgs.stdenv.mkDerivation {
          pname = "tourney-upload";
          version = "0.2.0";
          src = ./.;
          nativeBuildInputs = [ pkgs.makeWrapper ];
          installPhase = ''
            # keep the repo's bin/+lib/ layout so the script's HERE=../ resolves lib/
            mkdir -p $out/bin $out/libexec/tourney-upload/bin $out/libexec/tourney-upload/lib
            cp bin/tourney-upload $out/libexec/tourney-upload/bin/tourney-upload
            cp lib/series.sh lib/slp_probe.exs $out/libexec/tourney-upload/lib/
            cp config.example.sh $out/libexec/tourney-upload/
            chmod +x $out/libexec/tourney-upload/bin/tourney-upload
            makeWrapper $out/libexec/tourney-upload/bin/tourney-upload $out/bin/tourney-upload \
              --prefix PATH : ${pkgs.lib.makeBinPath runtimeDeps}
          '';
          meta = with pkgs.lib; {
            description = "Zip tournament Slippi replays off a USB stick and upload to Google Drive";
            license = licenses.mit;
            platforms = platforms.linux;
            mainProgram = "tourney-upload";
          };
        };
      in {
        packages.default = tourney-upload;
        packages.tourney-upload = tourney-upload;
        apps.default = flake-utils.lib.mkApp { drv = tourney-upload; };
        devShells.default = pkgs.mkShell {
          packages = runtimeDeps ++ [ pkgs.shellcheck ];
        };
      });
}
