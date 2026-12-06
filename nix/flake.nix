{
  description = "NixOS Hyprland live ISO";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Not in nixpkgs yet; the flake also carries compatible hyprtoolkit/hyprutils.
    hyprscreenshot = {
      url = "github:hyprwm/hyprscreenshot";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, hyprscreenshot, ... }: {
    nixosConfigurations.iso = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit hyprscreenshot; };
      modules = [ ./configuration.nix ];
    };
  };
}
