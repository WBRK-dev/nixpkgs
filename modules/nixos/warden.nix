{ config, lib, pkgs, ... }:

let
  cfg = config.services.warden;
  wardenPackage = cfg.package.override { inherit (cfg) dnsmasqPort dnsmasqExtraConfig; };
  docker = config.virtualisation.docker;
  # Only rootless Docker: warden then talks to the user's daemon.
  rootless = (docker.rootless.enable or false) && !(docker.enable or false);
in
{
  options.services.warden = {
    enable = lib.mkEnableOption "Warden Docker environment manager";

    package = lib.mkPackageOption pkgs.wbrk "warden" { };

    dnsmasqPort = lib.mkOption {
      type = lib.types.port;
      default = 53;
      description = "Host port bound to warden dnsmasq (127.0.0.1:<port> -> 53/udp). Baked into the wrapped warden package at build time; a switch rebuilds the (cheap, non-compiling) wrapper -- no shell env var is involved.";
    };

    dnsmasqExtraConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
      example = "address=/.minikube.test/192.168.49.2";
      description = "Extra dnsmasq.conf lines (e.g. address=/.minikube.test/<ip>) inserted right before warden's address=/.test/127.0.0.1 rule in docker-compose.dnsmasq.yml. Baked into the wrapped warden package at build time; run `warden svc up` afterwards to apply.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = (docker.enable or false) || (docker.rootless.enable or false);
        message = "services.warden requires virtualisation.docker.enable or virtualisation.docker.rootless.enable.";
      }
    ];

    # Rootless Docker: warden mounts the user's socket into traefik and
    # portainer instead of /var/run/docker.sock (WARDEN_DOCKER_SOCK in
    # ~/.warden/.env still wins).
    environment.extraInit = lib.mkIf rootless ''
      if [ -z "$WARDEN_DOCKER_SOCK" ] && [ -n "$XDG_RUNTIME_DIR" ]; then
        export WARDEN_DOCKER_SOCK="$XDG_RUNTIME_DIR/docker.sock"
      fi
    '';

    # Rootless Docker publishes ports as the user; traefik needs 80 and 443.
    boot.kernel.sysctl."net.ipv4.ip_unprivileged_port_start" = lib.mkIf rootless (lib.mkDefault 80);

    environment.systemPackages = [ wardenPackage ];

    programs.ssh.extraConfig = ''
      ## WARDEN START ##
      Host tunnel.warden.test
        HostName 127.0.0.1
        User user
        Port 2222
        IdentityFile ~/.warden/tunnel/ssh_key
      ## WARDEN END ##
    '';

    services.resolved = {
      enable = true;
      settings.Resolve = {
        DNS = "127.0.0.1:${toString cfg.dnsmasqPort}";
        Domains = "~test";
      };
    };
  };
}
