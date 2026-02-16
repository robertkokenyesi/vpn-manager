#!/bin/bash
# VPN Manager - Toggle VPN connection on/off

LOCK_FILE="/tmp/vpn-toggle.lock"

if [ -f "$LOCK_FILE" ]; then
    exit 0
fi

touch "$LOCK_FILE"
trap "rm -f $LOCK_FILE" EXIT

sleep 0.3

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$(dirname "$SCRIPT_DIR")"

sudo resolvconf -u 2>/dev/null || true

# Source config and check if VPN_NAME is set
if [ ! -f "${CONFIG_DIR}/vpn.conf" ]; then
  notify-send "VPN Error" "Configuration file not found"
  exit 1
fi

source "${CONFIG_DIR}/vpn.conf"

if [ -z "${VPN_NAME}" ]; then
  notify-send "VPN Error" "VPN_NAME not set in configuration"
  exit 1
fi

if systemctl is-active --quiet wg-quick@"${VPN_NAME}".service; then
  sudo systemctl stop wg-quick@"${VPN_NAME}".service
  sleep 0.5
  sudo ip link delete "${VPN_NAME}" 2>/dev/null || true
  notify-send "VPN OFF" "${VPN_NAME}"
else
  sudo resolvconf -u 2>/dev/null || true
  sudo systemctl start wg-quick@"${VPN_NAME}".service
  sudo systemctl enable wg-quick@"${VPN_NAME}".service
  sleep 0.5
  notify-send "VPN ON" "${VPN_NAME}"
fi
