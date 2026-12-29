"""Bootstrap the vendored Raven CLI and prepare the checkout's build output."""

import os
from pathlib import Path
import subprocess
import tempfile

from odin_paths import build_dir


def main():
    with tempfile.TemporaryDirectory(dir=build_dir(Path.cwd()), prefix="run.") as scratch:
        raven = Path(scratch) / "raven"
        env = dict(os.environ, TMPDIR=scratch + os.sep, TMP=scratch, TEMP=scratch)
        build = subprocess.run(["odin", "build", "vendor/raven/cli", f"-out:{raven}"], env=env)
        if build.returncode:
            return build.returncode
        return subprocess.run([raven, "install", ".raven"], env=env).returncode


if __name__ == "__main__":
    raise SystemExit(main())
