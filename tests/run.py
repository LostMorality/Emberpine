import pathlib
import re
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
LUAU = shutil.which("luau")
if not LUAU:
    sys.exit("Cannot find luau. Install Luau and put it in your PATH.")


def chunk(path):
    text = path.read_text(encoding="utf-8")
    return "[=====[\n" + text + "]=====]"


library = (ROOT / "dist" / "Emberpine.lua").read_text(encoding="utf-8")
library = library.replace('return use("main")', 'local main = use("main")\nmain.Test = use\nreturn main')
guide = re.findall(r"```lua\n(.*?)```", (ROOT / "README.md").read_text(encoding="utf-8"), re.S)
for old in sorted((ROOT / "tests" / "old").glob("*")):
    text = old.read_text(encoding="utf-8")
    guide += re.findall(r"```lua\n(.*?)```", text, re.S) if old.suffix == ".md" else [text]
guide = "{" + ",".join("[=====[\n" + text + "]=====]" for text in guide) + "}"
spec, finish = (ROOT / "tests" / "spec.lua").read_text(encoding="utf-8").split("\nprint((", 1)
for name in ("bugs", "obsidian", "random", "play", "alive", "missing", "author", "player"):
    more = ROOT / "tests" / f"{name}.lua"
    if more.exists():
        spec += "\ndo\n" + more.read_text(encoding="utf-8") + "\nend\n"
spec = "[=====[\n" + spec + "\nprint((" + finish + "]=====]"
demo = ROOT / "Demo.lua"
demo = chunk(demo if demo.exists() else ROOT / "design" / "example.lua")
bundle = ROOT / "work" / "bundle.lua"
bundle.parent.mkdir(exist_ok=True)
bundle.write_text(f"""
local Api = loadstring({chunk(ROOT / "tests" / "api.lua")}, "api")()
local Enums = loadstring({chunk(ROOT / "tests" / "enums.lua")}, "enums")()
local fakeSource = {chunk(ROOT / "tests" / "fake.lua")}
local librarySource = [=====[
{library}]=====]
local Used = {{}}
local function newFake()
    return loadstring(fakeSource, "fake")(Api, Enums, Used)
end
local function load(fake)
    local run = assert(loadstring(librarySource, "Emberpine"))
    setfenv(run, fake.Env)
    return run()
end
local ok, problem = pcall(loadstring({spec}, "spec"), newFake, load, {guide}, {demo})
for name in Used do
    print("USED " .. name)
end
if not ok then
    error(problem, 0)
end
""", encoding="utf-8", newline="\n")
done = subprocess.run([LUAU, str(bundle)], timeout=240, stdout=subprocess.PIPE, text=True, encoding="utf-8", errors="replace")
lines = done.stdout.splitlines()
sys.stdout.reconfigure(errors="replace")
(ROOT / "work" / "used.txt").write_text("\n".join(sorted(line[5:] for line in lines if line.startswith("USED "))) + "\n", encoding="utf-8")
print("\n".join(line for line in lines if not line.startswith("USED ")))
sys.path.insert(0, str(ROOT / "tests"))
sys.dont_write_bytecode = True
import tools

problems = tools.run()
for problem in problems:
    print(f"  FAIL  tools: {problem}")
sys.exit(done.returncode or len(problems) > 0)
