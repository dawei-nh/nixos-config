{ inputs, lib, config, pkgs, ... }:

let
  cfg = config.my.home;
  xivlauncher-rb = inputs.xivlauncher-rb.packages.${pkgs.stdenv.hostPlatform.system}.xivlauncher-rb or null;
  # Use the host package set so CurseForge inherits its unfree license policy.
  curseforge =
    if pkgs.stdenv.hostPlatform.system == "x86_64-linux" then
      (pkgs.extend inputs.curseforge.overlays.default).curseforge
    else
      null;
  lightforge = inputs.lightforge.packages.${pkgs.stdenv.hostPlatform.system}.default or null;
  # Lightforge detects this command on PATH. Plasma provides the power profiles service.
  game-performance = pkgs.writeShellApplication {
    name = "game-performance";
    runtimeInputs = with pkgs; [ gnugrep power-profiles-daemon systemd ];
    text = ''
      if ! powerprofilesctl list | grep 'performance:' >/dev/null; then
        exec "$@"
      fi

      if [[ -n "''${GAME_PERFORMANCE_SCREENSAVER_ON:-}" ]]; then
        exec powerprofilesctl launch -p performance -r "Game performance" -- "$@"
      fi

      exec systemd-inhibit --what=idle:sleep --why "Game performance is active" -- \
        powerprofilesctl launch -p performance -r "Game performance" -- "$@"
    '';
  };
  # Keep the prebuilt native Codex CLI available as a fallback to omp.
  codex = inputs.codex-cli-nix.packages.${pkgs.stdenv.hostPlatform.system}.codex;

  basePackageTiers = [
    "core"
    "archives"
    "cli"
    "networking"
    "unix"
    "fonts"
    "dev"
  ];

  tierPackages = {
    core = with pkgs; [
      hyfetch
      nnn
      file
      which
      tree
      vim
    ];

    archives = with pkgs; [
      zip
      xz
      unzip
      p7zip
      zstd
    ];

    cli = with pkgs; [
      ripgrep
      jq
      yq-go
      eza
      fzf
      gnupg
      gh
      codex
      nix-output-monitor
      btop
      lsof
    ];

    networking = with pkgs; [
      mtr
      iperf3
      dnsutils
      ldns
      socat
      nmap
      ipcalc
      iftop
    ];

    unix = with pkgs; [
      gnused
      gnutar
      gawk
    ];

    fonts = with pkgs; [
      dejavu_fonts
      powerline-fonts
      font-awesome
      nerd-fonts.jetbrains-mono
      nerd-fonts.fira-code
    ];

    dev = with pkgs; [
      pre-commit
    ];

    devops = with pkgs; [
      kubectl
      kubelogin
      kubernetes-helm
      k9s
      (azure-cli.withExtensions [
        azure-cli.extensions.aks-preview
        azure-cli.extensions.azure-devops
        azure-cli.extensions.fleet
        azure-cli.extensions.quota
        azure-cli.extensions.terraform
      ])
      azure-functions-core-tools
      awscli2
      # checkov
      tfswitch
      terraform
      terragrunt
      terraform-docs
      tflint
      opentofu
    ];

    linuxDesktop = with pkgs; [
      iotop
      strace
      ltrace
      sysstat
      lm_sensors
      ethtool
      pciutils
      usbutils
      cura-appimage
      orca-slicer
      (callPackage ../../pkgs/snapmaker-orca.nix { })
      runelite
      bolt-launcher
    ];

    gaming = with pkgs; [
      gamemode
      lutris
      protonup-qt
      umu-launcher
      wowup-cf
    ] ++ lib.optional (xivlauncher-rb != null) xivlauncher-rb
    ++ lib.optional (curseforge != null) curseforge
    ++ lib.optionals (lightforge != null) [ lightforge game-performance ];

    mac = with pkgs; [
      bat
      git
      htop
      python3
      nodejs
      screen
      wget
      claude-code
      colima
      docker
    ];

    crypto = with pkgs; [
      ledger-live-desktop
    ];
  };
in
{
  options.my.home.packageTiers = lib.mkOption {
    type = lib.types.listOf (lib.types.enum (builtins.attrNames tierPackages));
    default = basePackageTiers;
  };

  config.home.packages = lib.unique (lib.concatLists (map (tier: tierPackages.${tier}) cfg.packageTiers));
}
