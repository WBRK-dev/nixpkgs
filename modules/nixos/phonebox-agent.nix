{
  config,
  lib,
  pkgs,
  ...
}:

# Runs the PhoneBox agent (desk panel on an Android phone) as a systemd user service for every graphical
# session. Settings stay in ~/.config/PhoneBox (config.json) and logs in ~/.local/share/PhoneBox, as with the
# upstream setup.sh. The agent cannot update itself from the Nix store; bump pkgs/by-name/phonebox-agent instead.
let
  cfg = config.services.phonebox-agent;
in
{
  options.services.phonebox-agent = {
    enable = lib.mkEnableOption "the PhoneBox desk-panel agent (systemd user service)";

    package = lib.mkPackageOption pkgs.wbrk "phonebox-agent" { };

    extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = with pkgs; [
        android-tools # adb: USB connection to the phone and app updates
        playerctl # Now Playing and media controls (MPRIS)
        iproute2 # ss: finds the adb server's port
        procps
        librsvg # rsvg-convert: app icons
        libnotify
        xdg-utils
      ];
      defaultText = lib.literalExpression "with pkgs; [ android-tools playerctl iproute2 procps librsvg libnotify xdg-utils ]";
      example = lib.literalExpression "with pkgs; [ android-tools playerctl xdotool ffmpeg ]";
      description = ''
        Tools put first on the agent's PATH. The user's own profile and the system profile follow, so tools
        that are already installed (wpctl, nvidia-smi, ...) are found as well.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      cfg.package
      pkgs.android-tools
    ];

    systemd.user.services.phonebox = {
      description = "PhoneBox agent (desk panel for an Android phone)";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];

      # %u is the user name; the user and system profiles let Control Deck shortcuts start installed apps.
      environment.PATH = lib.mkForce (
        lib.concatStringsSep ":" [
          (lib.makeBinPath cfg.extraPackages)
          "/run/wrappers/bin"
          "/etc/profiles/per-user/%u/bin"
          "%h/.nix-profile/bin"
          "/run/current-system/sw/bin"
        ]
      );

      serviceConfig = {
        ExecStart = lib.getExe cfg.package;
        Restart = "on-failure";
        RestartSec = 5;
      };
    };
  };
}
