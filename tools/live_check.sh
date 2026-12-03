#!/usr/bin/env bash
set -euo pipefail

WORK="$(mktemp -d)"
cd "$WORK"

ASSET=$(curl -sS https://api.github.com/repos/MetaCubeX/mihomo/releases/latest \
  | grep -o '"browser_download_url": *"[^"]*mihomo-linux-amd64-v[0-9.]*\.gz"' \
  | head -1 | sed 's/.*"\(https[^"]*\)"/\1/')

echo "asset: $ASSET"
curl -sSL -o mihomo.gz "$ASSET"
gunzip -f mihomo.gz
chmod +x mihomo
./mihomo -v

curl -sS -o clash.yaml \
  https://gist.githubusercontent.com/mabowen123/cdeef896b0acf42f9436fbf9f31deec8/raw/clash.yaml

./mihomo -d "$WORK" -f clash.yaml > mihomo.log 2>&1 &
PID=$!
sleep 12

python3 - <<'PY'
import json, os, time, urllib.parse, urllib.request

api = "http://127.0.0.1:9090"
proxies = json.load(urllib.request.urlopen(f"{api}/proxies", timeout=10))["proxies"]
names = [n for n, v in proxies.items() if v.get("type") not in ("Selector", "URLTest", "Fallback", "Direct", "Reject", "Compatible", "Pass")]

alive = []
for name in names:
    q = urllib.parse.urlencode({"timeout": 8000, "url": "https://www.gstatic.com/generate_204"})
    url = f"{api}/proxies/{urllib.parse.quote(name, safe='')}/delay?{q}"
    try:
        data = json.load(urllib.request.urlopen(url, timeout=15))
        ms = data.get("delay", 0)
        print(f"OK   {name} {ms}ms")
        alive.append(name)
    except Exception as exc:
        print(f"DEAD {name} {type(exc).__name__}")

print(f"\nusable: {len(alive)}/{len(names)}")
open(os.path.join(os.environ.get("GITHUB_WORKSPACE", "."), "alive.txt"), "w").write("\n".join(alive))
PY

kill $PID 2>/dev/null || true
grep -iE 'error|fatal' mihomo.log | head -20 || true
