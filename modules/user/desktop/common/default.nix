{
    osConfig,
    lib,
    pkgs,
    inputs,
    ...
}: let
    lookingGlassClient = pkgs.callPackage ./looking-glass-client.nix {
        src = inputs.looking-glass;
    };
in {
    imports = [
        ./rofi.nix
        ./waybar.nix
        ./wattage.nix
        ./yazi.nix
        ./broot.nix
    ];

    config = lib.mkIf osConfig.hostSettings.desktop.enable {
        home.packages = with pkgs; [
            wl-clipboard
            grimblast
            satty
            linux-wallpaperengine
            virt-viewer
            lookingGlassClient
        ];

        # Keep the guest at 1080p instead of following the client window size.
        xdg.configFile."looking-glass/client.ini".text = ''
            [win]
            fullScreen=yes
            setGuestRes=no
        '';

        programs.yazi = {
            enable = true;
            shellWrapperName = "y";
        };

        # my notification daemon of choice
        services = {
            mako = {
                enable = true;
                settings = {
                    default-timeout = 5 * 1000;
                    anchor = "bottom-right";
                    outer-margin = "10,0";
                };
            };
        };
    };
}
