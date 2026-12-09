export PACKAGES=(
  # System
  mesa
  vulkan-radeon
  vulkan-headers
  vulkan-tools
  lib32-mesa
  lib32-vulkan-radeon
  libva-mesa-driver
  libva-utils
  linux-headers

  pipewire
  pipewire-audio
  pipewire-jack
  pipewire-pulse
  wireplumber

  bluez
  bluez-utils

  cpupower
  tlp
  brightnessctl
  cava
  ddcutil
  networkmanager
  playerctl

  # Essentials
  git
  curl
  less
  wget
  zsh
  base-devel

  # Hyprland
  hyprland
  noctalia
  qt5-wayland
  qt6-wayland
  wl-clipboard
  cliphist
  xdg-desktop-portal-hyprland
  xdg-desktop-portal-gtk
  adw-gtk-theme
  grim
  nemo
  slurp
  uwsm

  # Fonts
  noto-fonts-emoji

  # Ghostty
  ghostty
  ttf-jetbrains-mono-nerd

  # Shell
  starship
  stow

  # Neovim
  neovim
  fd
  fzf
  ripgrep
  tree-sitter
  tree-sitter-cli

  # Tools
  aws-cli
  btop
  difftastic
  docker
  docker-buildx
  docker-compose
  dotnet-runtime
  dotnet-sdk
  github-cli
  helm
  httpie
  jq
  kubectl
  mise
  tealdeer
  yq
  zoxide

  # Claude Code
  bubblewrap
  socat

  # Fun
  discord
  gamemode
  gamescope
  lib32-gamemode
  mangohud
  lib32-mangohud
  steam
)

export AUR_PACKAGES=(
  1password
  1password-cli
  duckdb-bin
  game-devices-udev
  google-chrome
  granted-bin
  matugen-bin
  # TODO: Use mise once V2 goes GA
  opencode-beta
  protonplus
  unity-cli-bin
  vicinae-bin
  xpadneo-dkms
  zenergy-dkms-git
)
