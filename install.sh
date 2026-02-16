#!/bin/bash

# VPN Manager - Automated Installer (VM Test Version - No Suspend/Restore)
# This script installs VPN toggle, status, and select functionality

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== VPN Manager Installer (VM Test) ===${NC}\n"

# Check if running as root
if [ "$EUID" -eq 0 ]; then 
   echo -e "${RED}Error: Please do NOT run this script as root or with sudo${NC}"
   echo "The script will ask for sudo password when needed."
   exit 1
fi

# Check prerequisites
echo -e "${YELLOW}Checking prerequisites...${NC}"

missing_packages=()

if ! command -v wg >/dev/null 2>&1; then
    missing_packages+=("wireguard-tools")
fi

if ! command -v wg-quick >/dev/null 2>&1; then
    if [[ ! " ${missing_packages[@]} " =~ " wireguard-tools " ]]; then
        missing_packages+=("wireguard-tools")
    fi
fi

if ! command -v resolvconf >/dev/null 2>&1; then
    missing_packages+=("systemd-resolvconf")
fi

if ! command -v jq >/dev/null 2>&1; then
    missing_packages+=("jq")
fi

if [ ${#missing_packages[@]} -gt 0 ]; then
    echo -e "${YELLOW}⚠ Missing packages: ${missing_packages[*]}${NC}"
    echo ""
    read -p "Install missing packages now? (Y/n): " install_deps
    
    if [[ ! "${install_deps}" =~ ^[Nn]$ ]]; then
        echo ""
        echo -e "${YELLOW}Installing packages...${NC}"
        sudo pacman -S --noconfirm "${missing_packages[@]}"
        echo -e "${GREEN}✓ Packages installed${NC}"
    else
        echo -e "${RED}Error: Required packages not installed${NC}"
        echo "Install manually: sudo pacman -S ${missing_packages[*]}"
        exit 1
    fi
fi

echo -e "${GREEN}✓ All prerequisites met${NC}\n"

# Check for WireGuard configurations early
echo -e "${YELLOW}Checking for WireGuard configurations...${NC}"

if [ ! -d "/etc/wireguard" ]; then
    echo -e "${RED}✗ /etc/wireguard directory not found${NC}"
    echo "Please install WireGuard and add configuration files first."
    echo ""
    echo "For ProtonVPN: https://protonvpn.com/support/wireguard-linux"
    exit 1
fi

CONFIGS_COUNT=$(sudo find /etc/wireguard -maxdepth 1 -name "*.conf" 2>/dev/null | wc -l)

if [ "$CONFIGS_COUNT" -eq 0 ]; then
    echo -e "${RED}✗ No WireGuard configurations found in /etc/wireguard/${NC}"
    echo "Please add at least one .conf file before running this installer."
    echo ""
    echo "For ProtonVPN: https://protonvpn.com/support/wireguard-linux"
    exit 1
fi

echo -e "${GREEN}✓ Found $CONFIGS_COUNT WireGuard configuration(s)${NC}\n"

# Get current username
USERNAME=$(whoami)
VPN_MANAGER_DIR="$HOME/.config/vpn-manager"
SCRIPTS_DIR="$VPN_MANAGER_DIR/scripts"

# Create VPN manager directory
echo -e "${YELLOW}Creating VPN manager directory...${NC}"
mkdir -p "$SCRIPTS_DIR"
echo -e "${GREEN}✓ Directory created: $VPN_MANAGER_DIR${NC}\n"

# Copy scripts
echo -e "${YELLOW}Copying VPN scripts...${NC}"

if [ ! -f "vpn-toggle.sh" ] || [ ! -f "vpn-status.sh" ] || [ ! -f "vpn-select.sh" ]; then
    echo -e "${RED}Error: Script files not found in current directory${NC}"
    echo "Please run this installer from the directory containing the VPN scripts."
    exit 1
fi

cp vpn-toggle.sh "$SCRIPTS_DIR/"
cp vpn-status.sh "$SCRIPTS_DIR/"
cp vpn-select.sh "$SCRIPTS_DIR/"

chmod +x "$SCRIPTS_DIR"/*.sh
echo -e "${GREEN}✓ Scripts copied and made executable${NC}\n"

# Create vpn.conf if it doesn't exist
if [ ! -f "$VPN_MANAGER_DIR/vpn.conf" ]; then
    echo -e "${YELLOW}Setting up VPN configuration...${NC}"
    
    # List available WireGuard configs
    if [ -d "/etc/wireguard" ]; then
        echo -e "\nAvailable WireGuard configurations:"
        CONFIGS=($(ls /etc/wireguard/*.conf 2>/dev/null | xargs -n 1 basename | sed 's/.conf//'))
        
        if [ ${#CONFIGS[@]} -eq 0 ]; then
            echo -e "${RED}No WireGuard configurations found in /etc/wireguard/${NC}"
            echo "Please create a WireGuard config first, then run this installer again."
            exit 1
        fi
        
        for i in "${!CONFIGS[@]}"; do
            echo "$((i+1)). ${CONFIGS[$i]}"
        done
        
        echo ""
        read -p "Select default VPN (enter number): " selection
        
        if [ "$selection" -ge 1 ] && [ "$selection" -le "${#CONFIGS[@]}" ]; then
            VPN_NAME="${CONFIGS[$((selection-1))]}"
            echo "VPN_NAME=\"$VPN_NAME\"" > "$VPN_MANAGER_DIR/vpn.conf"
            echo -e "${GREEN}✓ VPN configuration created with: $VPN_NAME${NC}\n"
        else
            echo -e "${RED}Invalid selection${NC}"
            exit 1
        fi
    else
        echo -e "${RED}/etc/wireguard directory not found${NC}"
        exit 1
    fi
else
    echo -e "${GREEN}✓ VPN configuration already exists${NC}\n"
fi

# Configure WireGuard services to wait for network
echo -e "${YELLOW}Configuring WireGuard services to wait for network...${NC}"

for config in /etc/wireguard/*.conf; do
    if [ -f "$config" ]; then
        vpn_name=$(basename "$config" .conf)
        
        # Create systemd drop-in directory
        sudo mkdir -p "/etc/systemd/system/wg-quick@${vpn_name}.service.d"
        
        # Create override configuration
        sudo tee "/etc/systemd/system/wg-quick@${vpn_name}.service.d/override.conf" > /dev/null << EOF
[Unit]
After=network-online.target NetworkManager.service
Wants=network-online.target

[Service]
# Wait for network to be ready before starting
EOF
        
        echo -e "${GREEN}✓ Configured wg-quick@${vpn_name}.service${NC}"
    fi
done

sudo systemctl daemon-reload
echo ""

# Configure sudoers
echo -e "${YELLOW}Configuring sudoers...${NC}"
echo -e "${YELLOW}NOTE: This will add passwordless sudo rules for VPN management${NC}"
read -p "Continue? (y/n): " confirm

if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
    SUDOERS_FILE="/etc/sudoers.d/vpn-manager"
    
    sudo tee "$SUDOERS_FILE" > /dev/null << EOF
# VPN Manager - Passwordless sudo rules
%wheel ALL=(ALL) NOPASSWD: /usr/bin/wg-quick, /usr/bin/resolvconf
$USERNAME ALL=(ALL) NOPASSWD: /usr/bin/systemctl start wg-quick@*.service
$USERNAME ALL=(ALL) NOPASSWD: /usr/bin/systemctl stop wg-quick@*.service
$USERNAME ALL=(ALL) NOPASSWD: /usr/bin/systemctl enable wg-quick@*.service
$USERNAME ALL=(ALL) NOPASSWD: /usr/bin/systemctl disable wg-quick@*.service
$USERNAME ALL=(ALL) NOPASSWD: /usr/bin/systemctl restart wg-quick@*.service
$USERNAME ALL=(ALL) NOPASSWD: /usr/bin/systemctl is-active wg-quick@*.service
$USERNAME ALL=(ALL) NOPASSWD: /usr/bin/systemctl is-enabled wg-quick@*.service
$USERNAME ALL=(ALL) NOPASSWD: /usr/bin/ip link delete *
$USERNAME ALL=(ALL) NOPASSWD: /usr/bin/find /etc/wireguard -maxdepth 1 -name *.conf
EOF
    
    sudo chmod 0440 "$SUDOERS_FILE"
    
    # Validate sudoers file
    if sudo visudo -c -f "$SUDOERS_FILE" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ Sudoers configuration added${NC}\n"
    else
        echo -e "${RED}Error: Invalid sudoers configuration${NC}"
        sudo rm "$SUDOERS_FILE"
        exit 1
    fi
else
    echo -e "${YELLOW}⚠ Skipped sudoers configuration${NC}"
    echo "You will need to enter password for VPN operations."
    echo ""
fi

# Check if user is in wheel group
if ! groups "$USERNAME" | grep -q '\bwheel\b'; then
    echo -e "${YELLOW}⚠ Warning: User '$USERNAME' is not in the 'wheel' group${NC}"
    echo "Some sudo operations may require password."
    read -p "Add user to wheel group? (y/n): " add_wheel
    
    if [ "$add_wheel" = "y" ] || [ "$add_wheel" = "Y" ]; then
        sudo usermod -aG wheel "$USERNAME"
        echo -e "${GREEN}✓ Added to wheel group (requires re-login to take effect)${NC}\n"
    fi
fi

# Install suspend/restore functionality
echo ""
echo -e "${YELLOW}Setting up VPN auto-restore after suspend...${NC}"

# Create vpn-restore.sh if not already copied
if [ ! -f "$SCRIPTS_DIR/vpn-restore.sh" ]; then
    cat > "$SCRIPTS_DIR/vpn-restore.sh" << 'RESTORE_SCRIPT_EOF'
#!/bin/bash
# VPN Manager - Restore VPN connection after suspend/wake

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$(dirname "$SCRIPT_DIR")"

# Source the VPN configuration
if [ ! -f "${CONFIG_DIR}/vpn.conf" ]; then
  exit 0
fi

source "${CONFIG_DIR}/vpn.conf"

# If VPN was enabled, restart it unconditionally after wake
if systemctl is-enabled --quiet wg-quick@"${VPN_NAME}".service 2>/dev/null; then
  sudo resolvconf -u 2>/dev/null || true
  sleep 2
  sudo systemctl restart wg-quick@"${VPN_NAME}".service
  
  # Update Waybar indicator
  pkill -RTMIN+8 waybar 2>/dev/null || true
fi
RESTORE_SCRIPT_EOF
    chmod +x "$SCRIPTS_DIR/vpn-restore.sh"
    echo -e "${GREEN}✓ Created vpn-restore.sh${NC}"
fi

# Create system wrapper
sudo tee /usr/local/bin/vpn-restore-wrapper > /dev/null << 'WRAPPER_EOF'
#!/bin/bash
# VPN Manager - System wrapper for auto-restore after suspend

# Find the actual user (not root)
REAL_USER=$(loginctl list-sessions --no-legend 2>/dev/null | awk '{print $3}' | grep -v root | head -n1)

# Fallback to 'who' if loginctl fails
if [ -z "$REAL_USER" ]; then
  REAL_USER=$(who | awk '{print $1}' | grep -v root | head -n1)
fi

# Exit if no user found
if [ -z "$REAL_USER" ]; then
  exit 0
fi

REAL_HOME=$(eval echo ~$REAL_USER)

# Execute the restore script if it exists
if [ -f "$REAL_HOME/.config/vpn-manager/scripts/vpn-restore.sh" ]; then
  sudo -u $REAL_USER bash "$REAL_HOME/.config/vpn-manager/scripts/vpn-restore.sh"
fi
WRAPPER_EOF

sudo chmod +x /usr/local/bin/vpn-restore-wrapper
echo -e "${GREEN}✓ Created restore wrapper in /usr/local/bin/${NC}"

# Create systemd service
sudo tee /etc/systemd/system/vpn-restore.service > /dev/null << 'SERVICE_EOF'
[Unit]
Description=VPN Manager - Auto-restore VPN after suspend
After=suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/vpn-restore-wrapper

[Install]
WantedBy=suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target
SERVICE_EOF

sudo systemctl daemon-reload
sudo systemctl enable vpn-restore.service
echo -e "${GREEN}✓ Enabled VPN auto-restore service${NC}"

# Configure Waybar
echo ""
echo -e "${YELLOW}Configuring Waybar...${NC}"

config_file="$HOME/.config/waybar/config.jsonc"
if [[ ! -f "${config_file}" ]]; then
  config_file="$HOME/.config/waybar/config"
fi

if [[ ! -f "${config_file}" ]]; then
  echo -e "${YELLOW}⚠ Waybar config not found${NC}"
  echo "Please add VPN module manually to your Waybar config."
else
  # Check if jq is available
  if ! command -v jq &>/dev/null; then
    echo -e "${YELLOW}⚠ jq not installed - cannot auto-configure Waybar${NC}"
    echo "Install jq with: sudo pacman -S jq"
    echo "Or add VPN module manually to ~/.config/waybar/config.jsonc"
  else
    read -p "Update Waybar config automatically? (Y/n): " update_config
    
    if [[ ! "${update_config}" =~ ^[Nn]$ ]]; then
      # Create backup
      backup_file="${config_file}.backup.$(date +%Y%m%d-%H%M%S)"
      cp "${config_file}" "${backup_file}"
      echo -e "${GREEN}✓ Backed up config to ${backup_file}${NC}"

      # Check if custom/vpn already exists
      if jq -e '.["custom/vpn"]' "${config_file}" &>/dev/null; then
        echo -e "${YELLOW}⚠ custom/vpn already exists in Waybar config${NC}"
      else
        # Add custom/vpn to modules-right
        if jq -e '.["modules-right"]' "${config_file}" &>/dev/null; then
          jq '.["modules-right"] = .["modules-right"] + ["custom/vpn"]' "${config_file}" > "${config_file}.tmp"
          mv "${config_file}.tmp" "${config_file}"
          echo -e "${GREEN}✓ Added custom/vpn to modules-right${NC}"
        fi

        # Add custom/vpn module definition
        jq '. += {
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
        }' "${config_file}" > "${config_file}.tmp"
        mv "${config_file}.tmp" "${config_file}"
        echo -e "${GREEN}✓ Added custom/vpn module definition${NC}"
      fi

      echo ""
      read -p "Restart Waybar now? (Y/n): " restart_bar
      if [[ ! "${restart_bar}" =~ ^[Nn]$ ]]; then
        killall waybar 2>/dev/null || true
        sleep 0.5
        waybar &>/dev/null &
        echo -e "${GREEN}✓ Waybar restarted${NC}"
      else
        echo -e "${YELLOW}⚠ Remember to restart Waybar: killall waybar && waybar &${NC}"
      fi
    fi
  fi
fi

echo -e "\n${GREEN}=== Installation Complete! ===${NC}\n"
echo -e "${YELLOW}Test VPN manually:${NC}"
echo "  sudo systemctl start wg-quick@YOUR_VPN_NAME.service"
echo "  ip route show table XXXXX  # (table number varies per VPN)"
echo "  curl -s ifconfig.me"
echo ""
echo -e "${YELLOW}VPN scripts installed in:${NC}"
echo "  $VPN_MANAGER_DIR/scripts/"
echo ""
echo -e "${GREEN}Ready for testing!${NC}"
