"""Run the Chinese quick start against the exact local release candidate."""
from pathlib import Path
import re
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
readme = (root / "README.md").read_text(encoding="utf-8")
manifest = (root / "moon.mod").read_text(encoding="utf-8")
name = re.search(r'^name = "([^"]+)"$', manifest, re.M)[1]
version = re.search(r'^version = "([^"]+)"$', manifest, re.M)[1]
dependency = f"{name}@{version}"
if f"moon add {dependency}" not in readme.splitlines():
    raise SystemExit("README must install the exact module version")
pkg, main = re.findall(r"```moonbit\n(.*?)\n```", readme, re.S)[:2]
with tempfile.TemporaryDirectory(prefix="moonzdd-readme-") as directory:
    consumer = Path(directory)
    files = {
        "moon.work": f'members = [".", "{root.as_posix()}"]',
        "moon.mod": 'name = "local/quickstart"\nversion = "0.0.0"\n'
        f'import {{ "{dependency}", }}',
        "moon.pkg": pkg,
        "main.mbt": main,
    }
    for name, text in files.items():
        (consumer / name).write_text(text + "\n", encoding="utf-8")
    flags = ["--target", "wasm-gc", "--deny-warn"]
    subprocess.run(["moon", "check", *flags], cwd=consumer, check=True, timeout=120)
    result = subprocess.run(
        ["moon", "run", ".", *flags], cwd=consumer, check=True, timeout=120,
        stdout=subprocess.PIPE, encoding="utf-8",
    )
    if result.stdout.strip() != "minimal suites=3, cheapest=[1,3], cost=3":
        raise SystemExit("README example returned an unexpected execution plan")
    print(result.stdout.strip())
