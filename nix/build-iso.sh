#!/bin/bash
set -e
cd "$(dirname "$0")"
nix build \
  --extra-experimental-features 'nix-command flakes' \
  .#nixosConfigurations.iso.config.system.build.isoImage \
  --out-link result
