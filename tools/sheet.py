import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "CHEATSHEET.md"
SRC = ROOT / "src"

INSIDE = {
    "Hub": "Active Apply Call FireAll Later Listen LookLater Marked Pressed Record Register Release SaveLook SetLook Signal Touched Warn Sign Keyed Bind GiveKey DropKey Rival Pinned Pins Pin",
    "Tab": "Quick",
    "Section": "",
    "Item": "Assign AtDefault Drive Fallback Fire Load Mark Redraw Refresh Saved Visible Word Pausable Peek",
    "Job": "Holding Start Stop Stir Park Check Idle Watch",
    "Attach": "Aim Draw Fill Fit Place",
    "Badge": "",
    "Note": "",
    "Back": "Start",
    "Data": "Put Flush",
}
WORDS = {
    "toggle": "An on and off switch",
    "slider": "A number to drag",
    "pick": "A list to pick from",
    "choice": "A few buttons, one is picked",
    "number": "A box for a number",
    "text": "A box for text",
    "key": "A key to press",
    "color": "A color",
    "button": "Runs something once",
    "label": "One line of text",
    "paragraph": "A title with text under it",
    "code": "Text to copy",
    "divider": "A line between things",
    "progress": "A bar that fills up",
    "graph": "A line that moves over time",
    "stats": "Numbers side by side",
    "table": "Rows and columns",
    "list": "A log, newest on top",
    "image": "A picture",
    "viewport": "A 3D model",
    "players": "Everyone in the server",
    "custom": "Your own Frame",
}
MORE = {
    "Hub:Say": "Also takes a table: Title, Text, Kind, Time, Button, Pressed",
    "Hub:Ask": "Title, Text, Yes, No, Buttons, Input",
    "Hub:Key": "Title, Text, Check, Link, Remember",
    "Hub:Attach": "Find or To, Title, Width",
}


def read(name):
    return (SRC / f"{name}.lua").read_text(encoding="utf-8")


def block(text, start):
    found = re.search(rf"(?m)^local {start} = \{{\n(.*?)^\}}", text, re.S)
    if not found:
        sys.exit(f"Cannot find the {start} list")
    return found[1]


def controls():
    text = read("section")
    common = re.search(r'(?m)^local common = "([^"]*)"', text)
    allowed = {}
    for line in block(text, "allowed").splitlines():
        found = re.fullmatch(r'\s*(\w+) = "([^"]*)",', line)
        if not found:
            sys.exit(f"Cannot read this line of the allowed list: {line.strip()}")
        allowed[found[1]] = found[2].split()
    names = {kind: [] for kind in allowed}
    made = dict(re.findall(r'(?m)^maker\("(\w+)", "(\w+)"', text))
    for alias, name in re.findall(r"(?m)^makers\.(\w+) = makers\.(\w+)$", text):
        made[alias] = made[name]
    for name, kind in made.items():
        if kind not in names:
            sys.exit(f"{name} makes a {kind}, which has no allowed list")
        names[kind].append(name)
    if not common or not all(names.values()):
        sys.exit("A control has no name or the common options are gone")
    return common[1].split(), allowed, names


def calls(file, owner, shown):
    out = []
    for name, given in re.findall(rf"(?m)^function {owner}:(\w+)\(([^)]*)\)", read(file)):
        if name not in INSIDE.get(owner, "").split():
            more = MORE.get(f"{owner}:{name}")
            out.append(f"- `{shown}:{name}({given})`" + (f" {more}" if more else ""))
    if not out:
        sys.exit(f"Found no calls for {owner}")
    return out


def extras():
    text = read("shows")
    names = {local: kind for local, kind in re.findall(r'(?m)^local (\w+) = class\("(\w+)"\)', text)}
    out = {}
    for local, name, given in re.findall(r"(?m)^function (\w+):(\w+)\(([^)]*)\)", text):
        if local in names:
            out.setdefault(names[local], []).append(f"`:{name}({given})`")
    for local, line in re.findall(r"(?m)^(\w+\.\w+(?:, \w+\.\w+)*) = (\w+\.\w+)", text):
        for target in local.split(", "):
            owner, name = target.split(".")
            if owner in names and name != "__index" and not name.startswith("_"):
                out.setdefault(names[owner], []).append(f"`:{name}`")
    return out


def text():
    common, allowed, names = controls()
    known = re.findall(r'"(\w+)"', block(read("hub"), "known"))
    if not known:
        sys.exit("Cannot read the options of Emberpine.new")
    own = extras()
    lines = [
        "# Emberpine cheat sheet",
        "",
        "Every control, option and call on one page. New here? Start with the [guide](README.md).",
        "",
        "## The menu",
        "",
        "`Emberpine.new({ ... })` takes: " + ", ".join(f"`{name}`" for name in known),
        "",
        "## Controls",
        "",
        "Written as `Section:Name(\"Text\", { options })`. Every control also takes: " + ", ".join(f"`{name}`" for name in common),
        "",
        "| Control | What it is | Options | Its own calls |",
        "|---|---|---|---|",
    ]
    for kind, options in allowed.items():
        lines.append(
            "| "
            + ", ".join(f"`{name}`" for name in names[kind])
            + f" | {WORDS.get(kind, '')} | "
            + (", ".join(f"`{name}`" for name in options) or "none")
            + " | "
            + ", ".join(own.get(kind, []))
            + " |"
        )
    for title, file, owner, shown in (
        ("Every control", "item", "Item", "control"),
        ("The job inside Run", "jobs", "Job", "job"),
        ("The hub", "hub", "Hub", "Hub"),
        ("Tabs", "section", "Tab", "Tab"),
        ("Sections", "section", "Section", "Section"),
        ("What Hub:Run gives back", "back", "Back", "work"),
        ("What Hub:Data gives back", "data", "Data", "data"),
        ("What Hub:Say gives back", "toast", "Note", "note"),
        ("What Hub:Attach gives back", "attach", "Attach", "panel"),
        ("What Hub:Badge gives back", "attach", "Badge", "badge"),
    ):
        lines += ["", f"## {title}", ""] + calls(file, owner, shown)
    return "\n".join(lines) + "\n"


def problems():
    if not OUT.exists():
        return ["CHEATSHEET.md is missing"]
    there, wanted = OUT.read_text(encoding="utf-8").splitlines(), text().splitlines()
    lost = [f"CHEATSHEET.md is missing: {line}" for line in wanted if line and line not in there]
    old = [f"CHEATSHEET.md has an old line: {line}" for line in there if line and line not in wanted]
    return lost + old


if __name__ == "__main__":
    OUT.write_text(text(), encoding="utf-8", newline="\n")
    print(f"{OUT.name}: {len(OUT.read_text(encoding='utf-8').splitlines())} lines")
