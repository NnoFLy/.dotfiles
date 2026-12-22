# Install

Base:

```bash
sudo pacman -Syu

sudo pacman -S --needed \
    waybar \
    swaybg \
    mako \
    swaylock \
    grim \
    slurp \
    satty \
    wlsunset \
    wl-clipboard \
    cliphist \
    wmenu \
    yazi \
    ghostty \
    wayland-utils \
    xdg-utils \
    xdg-desktop-portal \
    xdg-desktop-portal-gtk \
    xdg-desktop-portal-wlr
```

For Luciole:

```bash
sudo pacman -S --needed \
    luciole \
    gvfs-smb \
    ffmpeg \
    ffmpegthumbnailer \
    poppler \
    7zip
```

Wi-fi/bluetooth:

```bash
sudo pacman -S --needed \
    networkmanager \
    bluez \
    bluez-utils \
    blueman \
    polkit \
    polkit-gnome

sudo systemctl enable --now NetworkManager.service
sudo systemctl enable --now bluetooth.service
```

## Start up

Get file:

```bash
grep -R -n '^Exec=.*dwl' \
    /usr/share/wayland-sessions \
    /usr/local/share/wayland-sessions \
    ~/.local/share/wayland-sessions \
        2>/dev/null
```

```bash
sudoedit <file>
```

Put:

```
[Desktop Entry]
Name=dwl
Comment=dwm for Wayland
Exec=dwl -s 'sh "$HOME/.dotfiles/dwl/autostart"'
TryExec=dwl
Type=Application
Terminal=false
```

** Battery

```bash
sudo pacman -S tlp tlp-pd

sudo systemctl disable --now power-profiles-daemon.service
sudo systemctl enable --now tlp.service

sudo systemctl enable --now tlp.service
sudo systemctl enable --now tlp-pd.service
```
