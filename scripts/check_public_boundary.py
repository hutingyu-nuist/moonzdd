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
    # Each forbidden access has its own source line. A failing compiler
    # invocation alone is not proof that all three accesses were rejected.
    (probe / "main.mbt").write_text(
        'fn main {\n'
        '  try {\n'
        '    let f = @zdd.Family::unit(1)\n'
        '    f.nodes.clear()\n'
        '    println(f.root)\n'
        '    println(f.universe)\n'
        '  } catch { _ => abort("unexpected") }\n'
        '}\n',
        encoding="utf-8",
    )
    result = subprocess.run(
        ["moon", "check", "probe", "--target", "wasm-gc", "--no-render"],
        cwd=fixture, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120,
    )
    output = result.stdout.decode("utf-8", errors="replace")
    # An opaque Family has no external struct representation (E4028).
    rejected = {
        line for line in (4, 5, 6)
        if any(
            f"main.mbt:{line}:" in diagnostic
            and "[E4028]" in diagnostic and "moonzdd.Family" in diagnostic
            for diagnostic in output.splitlines()
        )
    }
    if result.returncode == 0 or rejected != {4, 5, 6}:
        raise SystemExit("FAIL: private storage is exposed or probe failed for another reason\n" + output)
    print("PASS: external node mutation and root/universe field access are compile-time rejected")
