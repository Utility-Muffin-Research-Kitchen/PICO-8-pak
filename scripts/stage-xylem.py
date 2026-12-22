#!/usr/bin/env python3
"""Stage a xylem PICO8.pak with platform metadata and xylem runtime fallbacks."""
import json
from pathlib import Path
import shutil
import subprocess
import sys

root = Path(__file__).resolve().parent.parent
platform, bin_dir, out_dir = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])
assert platform in ('mlp1-xylem', 'rgdsplus-xylem'), f'unsupported xylem platform: {platform}'

if out_dir.exists():
    shutil.rmtree(out_dir)
(out_dir / 'bin').mkdir(parents=True)
(out_dir / 'art').mkdir(parents=True)

for rel in ('pak/launch.sh', 'pak/launch-cart.sh', 'LICENSE', 'README.md'):
    shutil.copy2(root / rel, out_dir / Path(rel).name)
for rel in ('PICO8-photo.png', 'LICENSE-ASSETS.md',
            'PICO8-grid.png', 'GRID-ICON-SOURCE.md',
            'PICO8-wordmark.png', 'WORDMARK-SOURCE.md'):
    shutil.copy2(root / 'pak/art' / rel, out_dir / 'art' / rel)
for name in ('wget', 'pico8-message', 'pico8-import'):
    shutil.copy2(bin_dir / name, out_dir / 'bin' / name)
    (out_dir / 'bin' / name).chmod(0o755)

manifest = json.loads((root / 'pak/pak.json').read_text())
manifest['platform'] = platform
# Pak Rat refuses a content package without a floor, and with it the catalog.
manifest['min_leaf_version'] = '1.0.0'
(out_dir / 'pak.json').write_text(json.dumps(manifest, indent=2) + '\n')

stock_block = (
    'export SDL_VIDEODRIVER=wayland\n'
    'export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-0}"\n'
    'export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/var/run}"\n'
)
xylem_block = (
    'export SDL_VIDEODRIVER="${SDL_VIDEODRIVER:-wayland}"\n'
    'export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}"\n'
    'export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/xylem/xdg}"\n'
    'export SDL_AUDIODRIVER="${SDL_AUDIODRIVER:-alsa}"\n'
)
launcher = (root / 'pak/bin/pico8-launch').read_text()
assert stock_block in launcher, 'expected Wayland fallback block in pak/bin/pico8-launch'
staged_launcher = out_dir / 'bin/pico8-launch'
staged_launcher.write_text(launcher.replace(stock_block, xylem_block, 1))
staged_launcher.chmod(0o755)
subprocess.run(['sh', '-n', str(staged_launcher)], check=True)
