"""Compile-negative API guard. No writes to the real project or shared caches."""
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="moonzdd-public-boundary-") as directory:
    fixture = Path(directory)
    for source in root.glob("*.mbt"):
        if not source.name.endswith(("_test.mbt", "_wbtest.mbt")):
            shutil.copyfile(source, fixture / source.name)
    for name in ("moon.mod", "moon.pkg"):
        shutil.copyfile(root / name, fixture / name)
    probe = fixture / "probe"
    probe.mkdir()
    (probe / "moon.pkg").write_text(
        'import { "hutingyu-nuist/moonzdd" @zdd, }\npkgtype(kind: "executable")\n',
        encoding="utf-8",
    )
    (probe / "main.mbt").write_text(
        'fn main { try { let f = @zdd.Family::unit(1); f.nodes.clear(); '
        'println(f.root); println(f.universe) } catch { _ => abort("unexpected") } }\n',
        encoding="utf-8",
    )
    result = subprocess.run(
        ["moon", "check", "probe", "--target", "wasm-gc", "--no-render"],
        cwd=fixture, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120,
    )
    output = result.stdout.decode("utf-8", errors="replace")
    if result.returncode == 0 or any(
        "has no field " + field not in output for field in ("nodes", "root", "universe")
    ):
        raise SystemExit("FAIL: private storage is exposed or probe failed for another reason\n" + output)
    print("PASS: external node mutation and root/universe field access are compile-time rejected")
