{ self, ... }:
{
  flake.modules.nixos.packages =
    { pkgs, ... }:
    {

      imports = [
        self.modules.nixos.neovim
      ];

      environment.systemPackages = with pkgs; [
        vim
        git
        curl
        htop
        zip
        unzip
        stow
        tree
        fastfetch
        just
      ];

      nix.settings.experimental-features = [
        "nix-command"
        "flakes"
      ];

      nixpkgs.config.allowUnfree = true;

      programs.nix-ld.enable = true;
    };
}
