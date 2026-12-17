#!/bin/sh
# ==============================================================================
# Luka v2.0 Universal Skin Installer for Enigma2
# OpenATV / EGAMI / OpenBH / OpenViX / OpenPLi (FHD & WQHD)
#
# Quick Install:
# wget -qO - https://raw.githubusercontent.com/popking159/luka/main/myinstaller.sh | /bin/sh
# ==============================================================================

PACKAGE_NAME="enigma2-plugin-skins-luka"
SKIN_DIR="/usr/share/enigma2/Luka"
PLUGIN_DIR="/usr/lib/enigma2/python/Plugins/Extensions/Luka"
UPDATE_JSON_URL="https://raw.githubusercontent.com/popking159/luka/main/update.json"
DEFAULT_IPK_URL="https://raw.githubusercontent.com/popking159/luka/main/enigma2-plugin-skins-luka_2.2.0_all.ipk"

TMP_DIR="/var/volatile/tmp"
[ -d "$TMP_DIR" ] || TMP_DIR="/tmp"
TMP_IPK="$TMP_DIR/enigma2-plugin-skins-luka.ipk"
TMP_JSON="$TMP_DIR/luka_update.json"
BACKUP_TMDB_KEY="$TMP_DIR/luka_tmdb_key.bak"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo ""
echo "========================================================================"
echo -e "${BLUE}                  Luka v2.0 Universal Online Installer                  ${NC}"
echo "========================================================================"
echo ""

# 1. Check / Install download tool (curl or wget)
DOWNLOADER=""
if command -v curl >/dev/null 2>&1; then
    DOWNLOADER="curl"
elif command -v wget >/dev/null 2>&1; then
    DOWNLOADER="wget"
else
    echo -e "${YELLOW}--> Installing curl package...${NC}"
    opkg update >/dev/null 2>&1
    opkg install curl >/dev/null 2>&1
    if command -v curl >/dev/null 2>&1; then
        DOWNLOADER="curl"
    elif command -v wget >/dev/null 2>&1; then
        DOWNLOADER="wget"
    else
        echo -e "${RED}[ERROR] Neither curl nor wget is available!${NC}"
        exit 1
    fi
fi

# 2. Fetch update.json to resolve dynamic IPK URL (fallback to DEFAULT_IPK_URL)
IPK_URL="$DEFAULT_IPK_URL"
rm -f "$TMP_JSON"
if [ "$DOWNLOADER" = "curl" ]; then
    curl -kfsSL "$UPDATE_JSON_URL" -o "$TMP_JSON" >/dev/null 2>&1
else
    wget --no-check-certificate -q "$UPDATE_JSON_URL" -O "$TMP_JSON" >/dev/null 2>&1
fi

if [ -s "$TMP_JSON" ]; then
    PARSED_URL=""
    if command -v python3 >/dev/null 2>&1; then
        PARSED_URL=$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d.get("ipk_url","").strip())' "$TMP_JSON" 2>/dev/null)
    elif command -v python >/dev/null 2>&1; then
        PARSED_URL=$(python -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d.get("ipk_url","").strip())' "$TMP_JSON" 2>/dev/null)
    else
        PARSED_URL=$(sed -n 's/.*"ipk_url"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$TMP_JSON" | head -n 1)
    fi
    if [ -n "$PARSED_URL" ]; then
        IPK_URL=$(echo "$PARSED_URL" | sed 's|https://github.com/|https://raw.githubusercontent.com/|g; s|/blob/|/|g')
    fi
fi
rm -f "$TMP_JSON"

# 3. Preserve user TMDB API key if present
rm -f "$BACKUP_TMDB_KEY"
if [ -s "$PLUGIN_DIR/tmdb_key" ]; then
    cp -f "$PLUGIN_DIR/tmdb_key" "$BACKUP_TMDB_KEY" >/dev/null 2>&1
fi

# 4. Download IPK package before touching existing files
rm -f "$TMP_IPK"
echo -e "${YELLOW}--> Downloading Luka IPK package...${NC}"
if [ "$DOWNLOADER" = "curl" ]; then
    curl -kfsSL "$IPK_URL" -o "$TMP_IPK"
else
    wget --no-check-certificate -q "$IPK_URL" -O "$TMP_IPK"
fi

if [ ! -f "$TMP_IPK" ]; then
    echo ""
    echo -e "${RED}[ERROR] Download failed! IPK file was not found in $TMP_DIR.${NC}"
    rm -f "$BACKUP_TMDB_KEY"
    exit 1
fi

FILE_SIZE=$(wc -c < "$TMP_IPK" 2>/dev/null || stat -c%s "$TMP_IPK" 2>/dev/null || echo 0)
if [ "$FILE_SIZE" -lt 100000 ]; then
    echo ""
    echo -e "${RED}[ERROR] Downloaded package is incomplete or corrupted ($FILE_SIZE bytes).${NC}"
    rm -f "$TMP_IPK" "$BACKUP_TMDB_KEY"
    exit 1
fi

echo -e "${GREEN}--> Package downloaded successfully ($FILE_SIZE bytes).${NC}"
echo ""

# 5. Clean previous installation to prevent obsolete file clashes (preserve /etc/enigma2/settings)
if [ -d "$SKIN_DIR" ] || [ -d "$PLUGIN_DIR" ]; then
    echo -e "${YELLOW}--> Removing previous version of Luka...${NC}"
    opkg remove "$PACKAGE_NAME" --force-depends >/dev/null 2>&1
    rm -rf "$SKIN_DIR" "$PLUGIN_DIR" >/dev/null 2>&1
    echo -e "${GREEN}--> Previous Luka files cleaned.${NC}"
else
    echo -e "${BLUE}--> Fresh installation detected.${NC}"
fi
echo ""

# 6. Install IPK (runs postinst -> compiler.py --cleanup-logos)
echo -e "${YELLOW}--> Installing Luka package...${NC}"
opkg install --force-overwrite --force-downgrade "$TMP_IPK"
INSTALL_STATUS=$?

# 7. Restore user TMDB API key if backed up
if [ -s "$BACKUP_TMDB_KEY" ] && [ -d "$PLUGIN_DIR" ]; then
    cp -f "$BACKUP_TMDB_KEY" "$PLUGIN_DIR/tmdb_key" >/dev/null 2>&1
fi
rm -f "$BACKUP_TMDB_KEY" "$TMP_IPK"
sync

if [ "$INSTALL_STATUS" -ne 0 ]; then
    echo ""
    echo -e "${RED}[ERROR] opkg installation encountered errors (code $INSTALL_STATUS).${NC}"
    exit 1
fi

echo ""
echo "========================================================================"
echo -e "${GREEN}                 CONGRATULATIONS - INSTALLATION COMPLETE                ${NC}"
echo -e "${GREEN}            Luka skin & plugin installed successfully!                  ${NC}"
echo -e "${YELLOW}         Please restart Enigma2 (GUI) to apply skin changes.            ${NC}"
echo "========================================================================"
echo ""

exit 0
