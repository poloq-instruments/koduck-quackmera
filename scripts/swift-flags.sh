# Sourced by the other scripts. Sets `flags` for swiftc and `work`, a temporary folder.
work="$(mktemp -d)"
trap 'rm -r "$work"' EXIT

# Some Command Line Tools updates leave a stale module.modulemap that breaks swiftc; hide it from the build
flags=(-swift-version 5)
clt=/Library/Developer/CommandLineTools/usr/include/swift
if [ -e "$clt/module.modulemap" ] && [ -e "$clt/bridging.modulemap" ]; then
  : > "$work/empty.modulemap"
  cat > "$work/overlay.yaml" <<YAML
{"version": 0, "roots": [{"type": "file", "name": "$clt/module.modulemap", "external-contents": "$work/empty.modulemap"}]}
YAML
  flags+=(-vfsoverlay "$work/overlay.yaml")
fi
