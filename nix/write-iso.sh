#!/bin/bash
set -e
iso=$(echo result/iso/*.iso)
sudo dd if="$iso" of="$1" bs=4M status=progress conv=fdatasync
