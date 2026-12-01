{
    config,
    lib,
    pkgs,
    inputs,
    ...
}: let
    cfg = config.hostSettings.virtualization;

    # Give the pinned flake source a derivation name.
    # Nixpkgs KVMFR uses looking-glass-client.src.name to locate module/.
    lookingGlassSource = pkgs.runCommand "source" {} ''
        mkdir -p "$out"
        cp -a ${inputs.looking-glass}/. "$out/"
    '';

    # Build KVMFR from the same pinned B8-rc1 source as the client.
    lookingGlassClient = pkgs.callPackage ../user/desktop/common/looking-glass-client.nix {
        src = lookingGlassSource;
    };

    kvmfr = config.boot.kernelPackages.kvmfr.override {
        looking-glass-client = lookingGlassClient;
    };
in {
    options = {
        hostSettings = {
            virtualization = {
                libvirt.enable = lib.mkEnableOption "libvirt support";
                docker.enable = lib.mkEnableOption "Docker support";
                lookingGlass.enable = lib.mkEnableOption "Looking Glass KVMFR support";
            };
        };
    };

    config = lib.mkMerge [
        {
            assertions = lib.optionals cfg.lookingGlass.enable [
                {
                    assertion = cfg.libvirt.enable;
                    message = "Looking Glass requires hostSettings.virtualization.libvirt.enable.";
                }
            ];
        }

        (lib.mkIf cfg.libvirt.enable {
            virtualisation.libvirtd = {
                enable = true;

                qemu = {
                    package = pkgs.qemu_kvm;
                    vhostUserPackages = [pkgs.virtiofsd];
                };
            };

            virtualisation.spiceUSBRedirection.enable = true;

            programs.virt-manager.enable = true;
        })

        (lib.mkIf (cfg.libvirt.enable && cfg.lookingGlass.enable) {
            # 32 MiB is the documented requirement for 1920x1080 SDR.
            boot.extraModulePackages = [kvmfr];
            boot.initrd.kernelModules = ["kvmfr"];
            boot.kernelParams = ["kvmfr.static_size_mb=32"];

            users.groups.kvm = {};

            services.udev.packages = lib.singleton (
                pkgs.writeTextFile {
                    name = "looking-glass-kvmfr-udev";
                    destination = "/etc/udev/rules.d/70-kvmfr.rules";
                    text = ''
                        SUBSYSTEM=="kvmfr", GROUP="kvm", MODE="0660", TAG+="uaccess"
                    '';
                }
            );

            # NixOS already supplies namespaces = [] in qemu.conf.
            # Extend its device ACL without replacing the existing defaults.
            virtualisation.libvirtd.qemu.verbatimConfig = lib.mkAfter ''
                cgroup_device_acl = [
                    "/dev/null",
                    "/dev/full",
                    "/dev/zero",
                    "/dev/random",
                    "/dev/urandom",
                    "/dev/ptmx",
                    "/dev/kvm",
                    "/dev/kqemu",
                    "/dev/rtc",
                    "/dev/hpet",
                    "/dev/vfio/vfio",
                    "/dev/kvmfr0"
                ]
            '';
        })

        (lib.mkIf cfg.docker.enable {
            virtualisation.docker.enable = true;
        })
    ];
}
