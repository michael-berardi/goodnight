#!/usr/bin/env bash
# Standalone macOS WebView + CoreGraphics integration. Never write a tinted LUT.
set -euo pipefail
cd "$(dirname "$0")/.."
bezel="$HOME/.local/bin/bezel"
[[ "$("$bezel" --version)" == 'bezel 0.7.13' ]]
bin=/tmp/goodnight-v061
if [[ -e "$bin" || -L "$bin" ]]; then
    echo "Refusing to overwrite $bin" >&2
    exit 1
fi
tmp=$(mktemp -d /tmp/goodnight-smoke.XXXXXX)
trap 'rm -f "$bin"; rm -rf "$tmp"' EXIT
python3 - "$bezel" "$bin" <<'PY'
import os, subprocess, sys, time
bezel, binary = sys.argv[1:]
start = time.perf_counter_ns()
subprocess.run([bezel, 'build', '--release', '-o', binary, '.'], check=True)
elapsed = time.perf_counter_ns() - start
print(f'{binary}: release build {elapsed / 1e9:.9f} s, {os.stat(binary).st_size} bytes')
PY
cd "$tmp"
"$bin" --manifest > manifest.json
expr=$(cat <<'JS'
const status = () => window.bezel.invoke('native.gamma_status');
const before = await status();
const warm = await window.bezel.invoke('native.gamma_apply', {brightness: 0.7, dry_run: true, kelvin: 3200});
const day = await window.bezel.invoke('native.gamma_apply', {kelvin: 6500, brightness: 1, dry_run: true});
const night = await window.bezel.invoke('native.gamma_apply', {kelvin: 1900, brightness: 0.2, dry_run: true});
const invalid = await window.bezel.invoke('native.gamma_apply', {kelvin: 1000, brightness: 1, dry_run: true}).then(() => false, () => true);
const after = await status();
const reset = await window.bezel.invoke('native.gamma_reset');
const final = await status();
const denied = await window.bezel.invoke('native.gamma').then(() => '', e => e.message);
const buttons = [...document.querySelectorAll('#presets button')];
return {before, warm, day, night, invalid, after, reset, final, denied,
  displays: document.getElementById('ipc').textContent,
  resetLabel: document.getElementById('gamma-reset').textContent,
  footerBottom: document.querySelector('footer').getBoundingClientRect().bottom,
  height: innerHeight, presets: buttons.map(b => b.title),
  min: document.getElementById('brightness').min,
  solar: [nightness(0, [420,1140]), nightness(720, [420,1140]), nightness(1150, [420,1140])]};
JS
)
"$bin" --headless --auto-exit-ms 15000 --eval "$expr" --screenshot goodnight.png >result.json
python3 - <<'PY'
import json, pathlib, struct, zlib
manifest = json.loads(pathlib.Path('manifest.json').read_bytes())
assert manifest['app']['version'] == '0.7.10' and manifest['app']['bezel'] == '0.7.13'
assert set(manifest['capabilities']) == {'native:gamma_status', 'native:gamma_apply', 'native:gamma_reset'}
r = json.loads(pathlib.Path('result.json').read_bytes())
n = r['before']['displays']
assert type(n) is int and n >= 0
print(f"{n} displays, 3200 K / 70% dry run: {r['warm']}")
assert r['before'] == r['after'] == r['final'] == dict(displays=n, active=False, kelvin=6500, brightness=1)
assert r['day'] == dict(ok=True, displays=n, r=1, g=1, b=1)
for key in ('warm', 'night'):
    gains = r[key]
    assert gains['ok'] is True and gains['displays'] == n
    assert 0 <= gains['b'] < gains['g'] < gains['r'] <= 1
assert r['warm']['r'] == .7 and r['night']['r'] == .2 and r['night']['b'] == 0
assert r['invalid'] and r['reset'] == {'ok': True} and 'capability denied' in r['denied']
assert r['displays'].startswith(f'{n} display') and r['resetLabel'] == 'Reset'
assert len(r['presets']) == 6 and r['presets'][0] == '6500 K' and r['presets'][-1] == '1900 K'
assert r['min'] == '20' and r['solar'] == [1, 0, .5]
assert r['footerBottom'] <= r['height'] + 1
print('PASS native status, dry runs, reset, policy, presets and schedule')
png = pathlib.Path('goodnight.png').read_bytes()
assert len(png) > 1024 and png.startswith(b'\x89PNG\r\n\x1a\n') and png[12:16] == b'IHDR'
w, h = struct.unpack_from('>II', png, 16)
assert w > 0 and h > 0
pos = 8
compressed = bytearray()
while pos < len(png):
    size, kind = struct.unpack_from('>I4s', png, pos)
    end = pos + 8 + size
    assert zlib.crc32(png[pos+4:end]) == struct.unpack_from('>I', png, end)[0]
    if kind == b'IDAT': compressed.extend(png[pos+8:end])
    pos = end + 4
assert pos == len(png) and kind == b'IEND' and zlib.decompress(compressed)
print(f'PASS PNG {w}x{h}, {len(png)} bytes')
PY
