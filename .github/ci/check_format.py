"""Check tracked Swift files without reformatting the source."""
import subprocess
from pathlib import Path

paths = subprocess.check_output(["git", "ls-files", "-z", "ios/*.swift"]).decode().split("\0")
errors = []
for path in filter(None, paths):
    data = Path(path).read_bytes()
    if not data.endswith(b"\n"):
        errors.append(f"{path} needs a final newline")
    for number, line in enumerate(data.split(b"\n"), 1):
        if line.rstrip() != line or b"\t" in line[:len(line) - len(line.lstrip())]:
            errors.append(f"{path}:{number} remove trailing whitespace or indentation tabs")
if errors:
    raise SystemExit("\n".join(errors))
