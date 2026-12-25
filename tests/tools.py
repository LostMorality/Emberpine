import copy
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
sys.dont_write_bytecode = True

import api
import sheet


def dump(used):
    classes, enums = {}, {}

    def add(owner):
        return classes.setdefault(owner, {"Name": owner, "Superclass": "<<<ROOT>>>", "Members": [], "Tags": []})

    for name in used:
        if name.startswith("Enum."):
            _, group, item = name.split(".", 2)
            enums.setdefault(group, {"Name": group, "Items": []})["Items"].append({"Name": item, "Value": 0})
        elif " " in name:
            add(name.split(" ")[1])
        else:
            owner, member = name.rstrip("=").split(".")
            if not any(entry["Name"] == member for entry in add(owner)["Members"]):
                rule = {"Read": "None", "Write": "None"}
                add(owner)["Members"].append({"Name": member, "MemberType": "Property", "Security": rule, "Tags": []})
    return {"Classes": list(classes.values()), "Enums": list(enums.values())}


def member(data, owner, name):
    entry = next(entry for entry in data["Classes"] if entry["Name"] == owner)
    return next(found for found in entry["Members"] if found["Name"] == name)


def run():
    failed = []

    def check(value, text):
        if not value:
            failed.append(text)

    for problem in sheet.problems():
        failed.append(problem + " (run python tools/sheet.py)")
    page = sheet.text()
    source = (ROOT / "src" / "section.lua").read_text(encoding="utf-8")
    for kind, line in re.findall(r'(?m)^    (\w+) = "([^"]*)",$', source[source.index("local allowed") : source.index("local rename")]):
        row = next((text for text in page.splitlines() if f"| {sheet.WORDS.get(kind)} |" in text), "")
        check(row, f"no row for {kind}")
        for name in line.split():
            check(f"`{name}`" in row, f"{kind} is missing {name}")

    used = api.USED.read_text(encoding="utf-8").split("\n")[:-1] + api.EXTRA
    whole = dump(used)
    check(api.compare(whole, used) == [], f"a full dump is fine, got {api.compare(whole, used)[:3]}")

    data = copy.deepcopy(whole)
    member(data, "TextLabel", "Text")["Tags"] = ["Deprecated"]
    member(data, "TextLabel", "TextSize")["Tags"] = ["ReadOnly"]
    member(data, "Frame", "Visible")["Security"]["Write"] = "RobloxScriptSecurity"
    member(data, "Frame", "Size")["MemberType"] = "Riddle"
    member(data, "Frame", "Position")["Security"] = 5
    member(data, "TextButton", "Activated").update(Security="PluginSecurity", MemberType="Event")
    data["Classes"] = [entry for entry in data["Classes"] if entry["Name"] != "UIStroke"]
    data["Enums"] = [entry for entry in data["Enums"] if entry["Name"] != "ScaleType"]
    lines = api.compare(data, used)
    for wanted in (
        "TextLabel.Text: deprecated",
        "TextLabel.TextSize: read-only",
        "Frame.Visible: needs RobloxScriptSecurity",
        "TextButton.Activated: needs PluginSecurity",
        "class UIStroke: removed",
        "UIStroke.Color: removed",
        "Enum.ScaleType.Fit: removed",
    ):
        check(wanted in lines, f"wanted {wanted!r}, got {lines}")
    for name in ("Frame.Size", "Frame.Position"):
        check(any(line.startswith(name + ": could not check") for line in lines), f"{name} should say it could not check")
    try:
        api.compare({"Classes": [], "Enums": []}, used)
        failed.append("an empty dump passed")
    except ValueError:
        pass
    return failed
