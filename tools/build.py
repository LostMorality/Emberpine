import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
LUAU = shutil.which("luau-compile")
if not LUAU:
    sys.exit("Cannot find luau-compile. Install Luau and put it in your PATH.")
VERSION = (ROOT / "version.txt").read_text().strip()

parts = ["local Modules, Loaded = {}, {}\n",
         "local function use(name)\n    local found = Loaded[name]\n    if found == nil then\n        found = Modules[name]()\n        Loaded[name] = found\n    end\n    return found\nend\n"]
for path in sorted((ROOT / "src").glob("*.lua")):
    source = path.read_text(encoding="utf-8").strip()
    for number, line in enumerate(source.splitlines(), 1):
        if line.lstrip().startswith("--"):
            sys.exit(f"{path.name}:{number} has a comment")
    parts.append(f"Modules.{path.stem} = function()\n{source}\nend\n")
parts.append('return use("main")\n')
text = "\n".join(parts).replace("@@VERSION@@", VERSION)
out = ROOT / "dist" / "Emberpine.lua"
out.parent.mkdir(exist_ok=True)
out.write_text(text, encoding="utf-8", newline="\n")
subprocess.run(["stylua", "--indent-type", "Spaces", str(out)], check=True)
subprocess.run([LUAU, "--null", str(out)], check=True, stdout=subprocess.DEVNULL)
print(f"{out.name} {VERSION}: {out.stat().st_size // 1024} KB, {len(out.read_text(encoding='utf-8').splitlines())} lines")
