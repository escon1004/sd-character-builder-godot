#!/bin/sh
# Takes the check pictures. Usage: GODOT=<godot console exe> sh tools/check.sh
cd "$(dirname "$0")/.." && timeout 100 "$GODOT" --path . -- "--shots=shots" 2>&1
