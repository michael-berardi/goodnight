#!/usr/bin/env bash
# macOS: exercise the shipped, stripped executable in a real WKWebView.
set -euo pipefail
cd "$(dirname "$0")/../.."
export PATH="$HOME/.local/bin:$PATH" BEZEL_HOME="${BEZEL_HOME:-$HOME/dev/bezel}"
bin=/tmp/goodnight-bezel
png=/tmp/goodnight-bezel.png
for path in "$bin" "$png"; do
  if [[ -e "$path" || -L "$path" ]]; then
    echo "Refusing to overwrite $path" >&2
    exit 1
  fi
done
trap 'rm -f "$bin" "$png"' EXIT
trap 'exit 1' INT TERM HUP

python3 - "$HOME/.local/bin/bezel" "$bin" <<'PY'
import subprocess, sys, time
start = time.monotonic_ns()
subprocess.run([sys.argv[1], 'build', '--release', '-o', sys.argv[2], 'bezel'], check=True)
print(f'Build time: {time.monotonic_ns() - start:,} ns')
PY
strip "$bin"
# Stripping changes the Mach-O signature. Re-sign before launching on arm64.
codesign --force --sign - "$bin"
printf 'Stripped binary: %s bytes (ad hoc signed)\n' "$(stat -f%z "$bin")"
cd /tmp
checks=$(cat <<'JS'
const check = (ok, what) => { if (!ok) throw new Error(what); };
check(document.title === 'Good Night' && location.protocol === 'bezel:', 'embedded page');
check(innerWidth === 560 && innerHeight === 680 && document.body.scrollWidth === innerWidth &&
  document.body.scrollHeight === innerHeight, 'window fit');
check($('presets').children.length === 6 && $('line').getTotalLength() >= 500, 'preset and SVG DOM');
check(presets.map(p => label(p[1])).join() === '6500,4250,3050,2050,1550,1200', 'preset Kelvin labels');
check(kelvin(0) === 6500 && kelvin(1) === 1200 && Math.abs(kelvin(.5) - Math.sqrt(6500*1200)) < 1e-8, 'Kelvin curve');
check(Math.abs(tint(1)[2] - .087) < 1e-9 && tint(0).every(c => c === 1), 'white point and blue floor');
const ny = solarTimes(1718992800, -14400, cities['America/New_York']);
check(Math.abs(ny[0]*60 - 19503.3523) < .001 && Math.abs(ny[1]*60 - 73841.3572) < .001, 'NY solstice');
check(solarTimes(1718992800, 0, [89, 0]).join() === '420,1140', 'polar fallback');
const sun = [420, 1140];
check([390, 401.25, 412.5, 435, 1120, 1135, 1150, 1180].map(m => nightness(m, sun)).join() ===
  '1,0.84375,0.5,0,0,0.15625,0.5,1', '45 and 60 minute smoothstep ramps');
check(targetKey({follow:true}, .49) === 'day' && targetKey({follow:true}, .5) === 'night', 'edit threshold');
const prior = localStorage.getItem(key);
const original = {...settings};
try {
  Object.assign(settings, {follow:true, manual:.45, day:0, night:.68, brightness:1, times:null});
  refresh(true);
  $('sunrise').value = '07:00';
  $('sunset').value = '19:00';
  $('sunrise').dispatchEvent(new Event('change'));
  check(times.join() === sun.join() && $('line').getTotalLength() > 580 && sample(412.5) === .34, 'scheduled SVG');
  $('curve').dispatchEvent(new KeyboardEvent('keydown', {key:'Home'}));
  check($('value').textContent === '2,050' && $('clock').textContent.includes('00:00'), 'preview');
  $('curve').dispatchEvent(new KeyboardEvent('keydown', {key:'Escape'}));
  $('follow').click();
  check(!settings.follow && level === .45 && $('line').getTotalLength() === 500, 'manual override');
  $('warmth').value = '1';
  $('warmth').dispatchEvent(new Event('input'));
  check(settings.manual === 1 && $('value').textContent === '1,200', 'warmth slider');
  $('presets').children[3].click();
  check(settings.manual === .68 && $('warmth').value === '0.68', 'Candle button');
  $('brightness').value = '0';
  $('brightness').dispatchEvent(new Event('input'));
  check($('percent').textContent === '0%' && settings.brightness === 0, 'brightness');
  $('follow').click();
  check(settings.follow && settings.day === 0 && settings.night === .68 && level === sample(now), 'schedule restored');
} finally {
  if (prior === null) localStorage.removeItem(key); else localStorage.setItem(key, prior);
  Object.assign(settings, original);
  refresh(true);
}
await ping();
const reply = await window.bezel.invoke('ping', {name:document.title});
check(reply.pong && reply.echo.name === document.title && $('ipc').dataset.online === 'true', 'native IPC');
return {status:'ok', title:document.title, ipc:$('ipc').textContent, curve:$('line').getTotalLength()};
JS
)
result=$("$bin" --headless --eval "$checks" --screenshot "$png" --auto-exit-ms 15000)
printf '%s\n' "$result"
python3 - "$result" "$png" <<'PY'
import json, struct, sys, zlib
assert json.loads(sys.argv[1])['status'] == 'ok', 'WKWebView evaluation failed'
with open(sys.argv[2], 'rb') as f:
    assert f.read(8) == b'\x89PNG\r\n\x1a\n', 'bad PNG signature'
    pixels = bytearray()
    while True:
        n, kind = struct.unpack('>I4s', f.read(8))
        data = f.read(n)
        assert zlib.crc32(kind + data) == int.from_bytes(f.read(4), 'big'), 'PNG CRC'
        if kind == b'IHDR':
            width, height = struct.unpack('>II', data[:8])
            assert width >= 560 and width * 680 == height * 560, 'screenshot size'
        if kind == b'IDAT':
            pixels.extend(data)
        if kind == b'IEND':
            break
    raw = zlib.decompress(pixels)
    assert len(raw) >= width * height and len(set(raw)) > 64, 'blank or incomplete screenshot'
    print(f'PASS: WKWebView DOM, curve math, controls, IPC, PNG {width}x{height}')
PY
