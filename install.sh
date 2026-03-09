#!/usr/bin/env bash
set -euo pipefail

REPO="naidis/release"
PLUGIN_ID="naidis"
FILES=("main.js" "manifest.json" "styles.css")

echo "🔍 Finding Obsidian vaults..."

# Detect OS and config path
if [[ "$OSTYPE" == "darwin"* ]]; then
  OBSIDIAN_CONFIG="$HOME/Library/Application Support/obsidian/obsidian.json"
elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
  OBSIDIAN_CONFIG="$HOME/.config/obsidian/obsidian.json"
elif [[ "$OSTYPE" == "msys"* || "$OSTYPE" == "cygwin"* ]]; then
  OBSIDIAN_CONFIG="${APPDATA}/obsidian/obsidian.json"
else
  echo "❌ Unsupported OS: $OSTYPE"
  exit 1
fi

if [[ ! -f "$OBSIDIAN_CONFIG" ]]; then
  echo "❌ Obsidian config not found. Is Obsidian installed?"
  echo "   You can specify vault path directly:"
  echo "   bash install.sh /path/to/vault"
  exit 1
fi

# Parse vault paths (pass config via stdin to avoid quoting issues)
VAULTS=()
while IFS= read -r vault_path; do
  if [[ -n "$vault_path" && -d "$vault_path" ]]; then
    VAULTS+=("$vault_path")
  fi
done < <(python3 -c "
import json, sys, os
config_path = sys.argv[1]
with open(config_path) as f:
    data = json.load(f)
for v in data.get('vaults', {}).values():
    p = v.get('path', '')
    if p and os.path.isdir(p):
        print(p)
" "$OBSIDIAN_CONFIG" 2>/dev/null || true)

if [[ $# -ge 1 ]]; then
  # Vault path passed as argument
  VAULT_PATH="$1"
elif [[ ${#VAULTS[@]} -eq 0 ]]; then
  echo "❌ No vaults found. Specify vault path:"
  echo "   bash install.sh /path/to/vault"
  exit 1
elif [[ ${#VAULTS[@]} -eq 1 ]]; then
  VAULT_PATH="${VAULTS[0]}"
  echo "   Found: $VAULT_PATH"
else
  echo "Multiple vaults found:"
  for i in "${!VAULTS[@]}"; do
    echo "  [$((i+1))] ${VAULTS[$i]}"
  done
  # Read from /dev/tty so it works even when piped via curl
  printf "Select vault [1]: "
  read -r choice < /dev/tty || choice=1
  choice=${choice:-1}
  VAULT_PATH="${VAULTS[$((choice-1))]}"
fi

if [[ ! -d "$VAULT_PATH/.obsidian" ]]; then
  echo "❌ Not an Obsidian vault (no .obsidian dir): $VAULT_PATH"
  exit 1
fi

PLUGIN_DIR="$VAULT_PATH/.obsidian/plugins/$PLUGIN_ID"

echo "📦 Installing Naidis to: $PLUGIN_DIR"

# Get latest release tag
RELEASE_URL="https://api.github.com/repos/$REPO/releases/latest"
VERSION=$(curl -fsSL "$RELEASE_URL" | python3 -c "import json,sys; print(json.load(sys.stdin)['tag_name'])")

echo "⬇️  Downloading v${VERSION}..."

mkdir -p "$PLUGIN_DIR"

for file in "${FILES[@]}"; do
  curl -fsSL -o "$PLUGIN_DIR/$file" \
    "https://github.com/$REPO/releases/download/$VERSION/$file"
  echo "   ✓ $file"
done

# Enable plugin in community-plugins.json
COMMUNITY_PLUGINS="$VAULT_PATH/.obsidian/community-plugins.json"
python3 -c "
import json, os, sys

path = sys.argv[1]
plugin_id = sys.argv[2]

if os.path.isfile(path):
    with open(path) as f:
        plugins = json.load(f)
else:
    plugins = []

if plugin_id not in plugins:
    plugins.append(plugin_id)
    with open(path, 'w') as f:
        json.dump(plugins, f, indent=2)
    print('   ✓ Plugin registered')
else:
    print('   ✓ Plugin already registered')
" "$COMMUNITY_PLUGINS" "$PLUGIN_ID"

echo ""
echo "✅ Naidis v${VERSION} installed!"
echo "   Restart Obsidian to activate the plugin."
