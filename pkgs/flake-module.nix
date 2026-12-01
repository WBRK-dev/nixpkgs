{ lib, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      packages =
        let
          wbrkPkgs = import ./default.nix { inherit pkgs; };
        in
        {
          inherit (wbrkPkgs) hello-wbrk;
          inherit (wbrkPkgs.wbrk) warden ab-download-manager phonebox-agent;
          wbrk-warden = wbrkPkgs.wbrk.warden;
          wbrk-ab-download-manager = wbrkPkgs.wbrk.ab-download-manager;
          wbrk-phonebox-agent = wbrkPkgs.wbrk.phonebox-agent;
          default = wbrkPkgs.hello-wbrk;
        };
    };
}
