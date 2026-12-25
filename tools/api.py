import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
USED = ROOT / "work" / "used.txt"
BUILT = ROOT / "dist" / "Emberpine.lua"
EXTRA = """
BasePart.Position
BasePart.Size
Model.GetPivot
Model.PrimaryPart
InputObject.KeyCode
InputObject.Position
InputObject.UserInputState
InputObject.UserInputType
Player.Character
Player.DisplayName
Player.Name
Player.OnTeleport
Player.UserId
TextChatService.FindFirstChildOfClass
ChatInputBarConfiguration.IsFocused
Workspace.CurrentCamera
Workspace.GetPropertyChangedSignal
DataModel.JobId
DataModel.PlaceId
TeleportService.Teleport
TeleportService.TeleportToPlaceInstance
TweenBase.Cancel
TweenBase.Play
UITextSizeConstraint.MaxTextSize=
GuiService.PreferredTextSize
GuiService.ReducedMotionEnabled
""".split()
OPEN = {"None"}
SPARE = {"TextBox.Font=", "TextButton.Font=", "TextLabel.Font="}


class Dump:
    def __init__(self, data):
        self.classes = {entry["Name"]: entry for entry in data["Classes"]}
        self.enums = {entry["Name"]: entry for entry in data["Enums"]}
        if len(self.classes) < 20 or not self.enums:
            raise ValueError("the dump is too small to be real")

    def member(self, name, member):
        seen = set()
        while name in self.classes and name not in seen:
            seen.add(name)
            for entry in self.classes[name]["Members"]:
                if entry["Name"] == member:
                    return entry
            name = self.classes[name].get("Superclass")
        return None


def tags(entry):
    return {tag for tag in entry.get("Tags") or [] if isinstance(tag, str)}


def security(entry, write):
    level = entry.get("Security", "None")
    if isinstance(level, dict):
        level = level["Write" if write else "Read"]
    if not isinstance(level, str):
        raise ValueError(f"odd security {level!r}")
    return level


def look(dump, name):
    if name.startswith("Enum."):
        _, group, item = name.split(".", 2)
        if group not in dump.enums:
            return ["removed"]
        found = [entry for entry in dump.enums[group]["Items"] if entry["Name"] == item]
        if not found:
            return ["removed"]
        return ["deprecated"] if "Deprecated" in tags(found[0]) | tags(dump.enums[group]) else []
    kind, _, rest = name.partition(" ")
    if kind in ("class", "service"):
        entry = dump.classes.get(rest)
        if not entry:
            return ["removed"]
        bad = ["deprecated"] if "Deprecated" in tags(entry) else []
        if kind == "class" and "NotCreatable" in tags(entry):
            bad.append("cannot be made")
        return bad
    if rest or name.count(".") != 1:
        raise ValueError("unknown kind of name")
    write = name.endswith("=")
    owner, member = name.rstrip("=").split(".")
    if owner not in dump.classes:
        return ["removed"]
    entry = dump.member(owner, member)
    if not entry:
        return ["removed"]
    if entry["MemberType"] not in ("Property", "Function", "Event", "Callback"):
        raise ValueError(f"unknown member type {entry['MemberType']}")
    bad = []
    if "Deprecated" in tags(entry) and name not in SPARE:
        bad.append("deprecated")
    if "NotScriptable" in tags(entry):
        bad.append("not for scripts")
    if write and "ReadOnly" in tags(entry):
        bad.append("read-only")
    level = security(entry, write)
    if level not in OPEN:
        bad.append(f"needs {level}")
    return bad


def compare(data, used):
    dump = Dump(data)
    lines = []
    for name in sorted(set(used)):
        try:
            bad = look(dump, name)
        except (KeyError, TypeError, ValueError, AttributeError) as problem:
            bad = [f"could not check ({problem})"]
        if bad:
            lines.append(f"{name.rstrip('=')}: {', '.join(bad)}")
    return sorted(set(lines))


def main(path):
    try:
        data = json.loads(pathlib.Path(path).read_text(encoding="utf-8-sig"))
        used = [line for line in USED.read_text(encoding="utf-8").splitlines() if line]
        if len(used) < 100:
            raise ValueError("the list of used names is too short, run tests/run.py first")
        if USED.stat().st_mtime < BUILT.stat().st_mtime:
            raise ValueError("the list of used names is older than the build, run tests/run.py first")
        lines = compare(data, used + EXTRA)
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as problem:
        print(f"Could not check: {type(problem).__name__} {problem}")
        return 1
    print("\n".join(lines) if lines else f"All {len(set(used + EXTRA))} names are fine.")
    return 1 if lines else 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("Usage: python tools/api.py <API-Dump.json>")
    sys.exit(main(sys.argv[1]))
