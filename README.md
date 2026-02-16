# VPN Manager for Waybar

A complete WireGuard VPN management solution for Waybar on Linux with single-click toggle, server selection, and automatic reconnection after suspend/wake.

## Overview

This project provides a seamless VPN experience integrated into your Waybar status bar. It was inspired by the [omarchy-wireguard-vpn-toggle](https://github.com/JacobusXIII/omarchy-wireguard-vpn-toggle) project, but modified to work more universally and reliably across different Linux configurations.

## Features

- 🔒 **Single-click VPN toggle** - Left-click to connect/disconnect
- 🎨 **Visual status indicator** - Real-time connection status with icons
- 🔄 **Server switching** - Right-click to select different VPN configurations
- 💤 **Auto-restore after suspend** - VPN automatically reconnects after laptop wake
- 🚀 **Network-wait configuration** - Ensures VPN starts after network is ready on boot
- 🔓 **Passwordless operation** - Optional sudoers configuration for seamless experience
- 📦 **Automated installation** - Single script installs everything
- 🛡️ **Debounced toggle** - Prevents accidental double-clicks

## Prerequisites

- **Linux** with systemd (tested on Omarchy Linux)
- **Waybar** - Status bar
- **WireGuard** (`wireguard-tools`)
- **systemd-resolvconf** - DNS management
- **jq** - JSON processor (optional but recommended for automatic Waybar config)
- **WireGuard configuration files** in `/etc/wireguard/`

### Quick Install Dependencies

```bash
sudo pacman -S wireguard-tools systemd-resolvconf jq waybar
```

The installer will also offer to install missing packages automatically.

## Installation

### Quick Install

1. **Download the repository:**
   ```bash
   git clone https://github.com/robertkokenyesi/vpn-manager.git
   cd vpn-manager
   ```

2. **Ensure you have WireGuard configurations:**
   Place your WireGuard `.conf` files in `/etc/wireguard/`
   
   For ProtonVPN: [https://protonvpn.com/support/wireguard-linux](https://protonvpn.com/support/wireguard-linux)

3. **Run the installer:**
   ```bash
   chmod +x install.sh
   ./install.sh
   ```

The installer will:
- ✅ Check and install missing dependencies
- ✅ Verify WireGuard configurations exist
- ✅ Install VPN management scripts to `~/.config/vpn-manager/scripts/`
- ✅ Configure WireGuard services to wait for network on boot
- ✅ Set up passwordless sudo for VPN operations
- ✅ Create suspend/restore functionality
- ✅ Automatically configure Waybar (with backup)
- ✅ Restart Waybar

## Usage

### Toggle VPN Connection
- **Left-click** the VPN icon in Waybar to connect/disconnect
- Icon changes: 󰦞 (disconnected) ↔ 󰦝 (connected)
- Desktop notification shows connection status

### Switch VPN Server
- **Right-click** the VPN icon to open terminal with server selection
- Choose from available WireGuard configurations
- VPN switches automatically if currently connected

### Auto-Restore After Suspend
- VPN automatically reconnects when laptop wakes from suspend
- Only restores if VPN was enabled before suspend
- Waybar indicator updates automatically

## Project Structure

```
vpn-manager-waybar/
├── install.sh           # Main installer (creates everything)
├── vpn-toggle.sh        # Toggle VPN on/off
├── vpn-status.sh        # Check VPN status for Waybar
├── vpn-select.sh        # Select different VPN server
└── README.md            # This file

Installed Files:
~/.config/vpn-manager/
├── vpn.conf                    # Your selected VPN configuration
└── scripts/
    ├── vpn-toggle.sh           # Toggle script
    ├── vpn-status.sh           # Status script
    ├── vpn-select.sh           # Selection script
    └── vpn-restore.sh          # Restore script (auto-generated)

/usr/local/bin/
└── vpn-restore-wrapper         # System wrapper (auto-generated)

/etc/systemd/system/
├── vpn-restore.service         # Suspend/restore service (auto-generated)
└── wg-quick@*.service.d/
    └── override.conf           # Network-wait config (per VPN)
```

## Configuration

### Change Default VPN
Edit `~/.config/vpn-manager/vpn.conf`:
```bash
VPN_NAME="your-vpn-name"
```

Or right-click the Waybar icon to select from available VPNs.

### Customize Waybar Icons
Edit `~/.config/waybar/config.jsonc` and modify the `format-icons`:
```json
"format-icons": {
  "default": "",
  "none": "󰻌",
  "connected": "󰦝",
  "disconnected": "󰦞"
}
```

### Manual Waybar Configuration
If you skipped automatic configuration or want to modify it:

Add to `modules-right` in `~/.config/waybar/config.jsonc`:
```json
"modules-right": ["custom/vpn", /* other modules */]
```

Add this configuration block:
```json
"custom/vpn": {
  "format": "{icon}",
  "format-icons": {
    "default": "",
    "none": "󰻌",
    "connected": "󰦝",
    "disconnected": "󰦞"
  },
  "interval": 3,
  "return-type": "json",
  "exec": "$HOME/.config/vpn-manager/scripts/vpn-status.sh",
  "on-click": "$HOME/.config/vpn-manager/scripts/vpn-toggle.sh",
  "on-click-right": "omarchy-launch-floating-terminal-with-presentation $HOME/.config/vpn-manager/scripts/vpn-select.sh",
  "signal": 8
}
```

**Note:** For non-Omarchy systems, replace the `on-click-right` with:
```json
"on-click-right": "xdg-terminal-exec $HOME/.config/vpn-manager/scripts/vpn-select.sh"
```

## Troubleshooting

### VPN won't connect
Check if WireGuard service starts manually:
```bash
sudo systemctl start wg-quick@YOUR_VPN_NAME.service
systemctl status wg-quick@YOUR_VPN_NAME.service
```

Check logs for errors:
```bash
sudo journalctl -u wg-quick@YOUR_VPN_NAME.service -n 20
```

### Passwordless sudo not working
Verify sudoers configuration:
```bash
sudo cat /etc/sudoers.d/vpn-manager
```

Ensure you're in the `wheel` group:
```bash
groups | grep wheel
```

### VPN doesn't reconnect after suspend
Check if restore service is enabled:
```bash
systemctl status vpn-restore.service
```

Check suspend/wake logs:
```bash
journalctl -u vpn-restore.service -n 20
```

Test restore manually:
```bash
sudo systemctl start vpn-restore.service
```

### Waybar icon not updating
Force Waybar to refresh:
```bash
pkill -RTMIN+8 waybar
```

Or restart Waybar:
```bash
killall waybar && waybar &
```

### VPN not starting on boot
Check network-wait configuration exists:
```bash
ls /etc/systemd/system/wg-quick@*.service.d/
```

View the override:
```bash
cat /etc/systemd/system/wg-quick@YOUR_VPN_NAME.service.d/override.conf
```

## Uninstallation

```bash
# Stop and disable all VPN services
sudo systemctl stop wg-quick@*.service
sudo systemctl disable wg-quick@*.service

# Remove systemd overrides
sudo rm -rf /etc/systemd/system/wg-quick@*.service.d/

# Remove VPN manager
rm -rf ~/.config/vpn-manager

# Remove suspend/restore service
sudo systemctl disable vpn-restore.service
sudo rm /etc/systemd/system/vpn-restore.service
sudo rm /usr/local/bin/vpn-restore-wrapper

# Remove sudoers
sudo rm /etc/sudoers.d/vpn-manager

# Restore Waybar config from backup (optional)
# ls ~/.config/waybar/config.jsonc.backup.*
# cp ~/.config/waybar/config.jsonc.backup.TIMESTAMP ~/.config/waybar/config.jsonc

# Reload systemd
sudo systemctl daemon-reload

# Restart Waybar
killall waybar && waybar &
```

## Credits & Acknowledgments

This project was inspired by and based on the excellent work from:
- **Original project:** [omarchy-wireguard-vpn-toggle](https://github.com/JacobusXIII/omarchy-wireguard-vpn-toggle) by [@JacobusXIII](https://github.com/JacobusXIII)
- **Omarchy discussion:** [Issue #1366](https://github.com/basecamp/omarchy/discussions/1366) by [@rulonder](https://github.com/rulonder)

### Why This Fork?

While the original project works great for Omarchy setups, I needed:
- More universal compatibility across different Linux distributions
- Better handling of suspend/wake cycles
- Automatic network-wait configuration for boot reliability
- More robust error handling and validation

### Development

This project was developed with assistance from AI (Claude by Anthropic) for:
- Code structure and best practices
- Error handling improvements
- Documentation
- Troubleshooting edge cases

## Contributing

Contributions, suggestions, and improvements are welcome! If something doesn't feel right or could be improved:

1. **Open an issue** to discuss the change
2. **Submit a pull request** with your improvements
3. **Share your feedback** - I'm open to recommendations

### Areas for Improvement

If you have ideas for:
- Better error handling
- Additional features
- Compatibility improvements
- Documentation clarity
- Code optimization

Please feel free to contribute!

## License

MIT License

Copyright (c) 2026 [Your Name]

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Support

- **Issues:** [GitHub Issues](https://github.com/YOUR_USERNAME/vpn-manager-waybar/issues)
- **Discussions:** [GitHub Discussions](https://github.com/YOUR_USERNAME/vpn-manager-waybar/discussions)

## Related Projects

- [Omarchy](https://github.com/basecamp/omarchy) - Linux distribution this was originally designed for
- [Waybar](https://github.com/Alexays/Waybar) - Customizable Wayland bar
- [WireGuard](https://www.wireguard.com/) - Fast, modern VPN protocol
- [ProtonVPN](https://protonvpn.com/) - Privacy-focused VPN service

---

**Made with ❤️ for the Linux community**
