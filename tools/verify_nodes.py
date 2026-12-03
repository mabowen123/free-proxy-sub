import concurrent.futures
import re
import socket
import sys
import urllib.request

SUB_URL = "https://gist.githubusercontent.com/mabowen123/cdeef896b0acf42f9436fbf9f31deec8/raw/clash.yaml"


def fetch() -> str:
    with urllib.request.urlopen(SUB_URL, timeout=30) as resp:
        return resp.read().decode("utf8")


def extract(content: str) -> list[tuple[str, int, str]]:
    nodes = []
    for line in content.splitlines():
        match = re.search(r"name:\s*(.+?),\s*server:\s*([^,\s]+),\s*port:\s*(\d+)", line)
        if match:
            nodes.append((match.group(1).strip(), match.group(2).strip(), int(match.group(3))))
    return nodes


def probe(node: tuple[str, str, int]) -> tuple[str, str, int, bool, float]:
    import time

    name, host, port = node
    start = time.time()
    try:
        with socket.create_connection((host, port), timeout=5):
            return name, host, port, True, round((time.time() - start) * 1000)
    except OSError:
        return name, host, port, False, 0


def main() -> None:
    nodes = extract(fetch())
    print(f"nodes: {len(nodes)}")
    with concurrent.futures.ThreadPoolExecutor(max_workers=32) as pool:
        results = list(pool.map(probe, nodes))

    for name, host, port, ok, ms in results:
        print(f"{'OK ' if ok else 'DEAD'} {name} -> {host}:{port} {ms}ms")

    alive = [r for r in results if r[3]]
    print(f"\nalive: {len(alive)}/{len(results)}")
    if not alive:
        sys.exit(1)


if __name__ == "__main__":
    main()
