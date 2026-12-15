#!/usr/bin/env python3
# Reads/edits the lock, screen-off and suspend listeners of hypridle.conf.
# Adapted from pctrade/end4-pC (scripts/hyprland/hypridleconfigurator.py).
import argparse
import json
import os
import re
import tempfile

# A listener is recognized when its text contains any of its "match" needles,
# so a customized on-timeout isn't mistaken for a missing listener (duplicate)
LISTENERS = {
    "lock": {
        "match": ["lock-session", "$lock_cmd", "hyprlock"],
        "on-timeout": "loginctl lock-session",
    },
    "screenOff": {
        "match": ["dpms"],
        "on-timeout": "hyprctl dispatch 'hl.dsp.dpms({ action = \"disable\" })'",
        "on-resume": "hyprctl dispatch 'hl.dsp.dpms({ action = \"enable\" })'",
    },
    "suspend": {
        "match": ["$suspend_cmd", "systemctl suspend", "loginctl suspend"],
        "on-timeout": "$suspend_cmd",
    },
}


def write_atomic(path, content):
    dir_name = os.path.dirname(os.path.abspath(path))
    os.makedirs(dir_name, exist_ok=True)
    tmp_path = None
    try:
        with tempfile.NamedTemporaryFile(mode="w", dir=dir_name, delete=False) as f:
            f.write(content)
            tmp_path = f.name
        if os.path.exists(path):
            os.chmod(tmp_path, os.stat(path).st_mode)
        os.replace(tmp_path, path)
    except Exception as e:
        if tmp_path and os.path.exists(tmp_path):
            os.remove(tmp_path)
        raise e


def is_listener_open(line):
    return re.match(r"^\s*listener\s*\{", line) is not None


def split_blocks(lines):
    blocks = []
    current = None
    depth = 0

    for line in lines:
        if current is None:
            if is_listener_open(line):
                current = [line]
                depth = line.count("{") - line.count("}")
                continue
            blocks.append({"kind": "raw", "lines": [line]})
            continue

        current.append(line)
        depth += line.count("{") - line.count("}")
        if depth <= 0:
            blocks.append({"kind": "listener", "lines": current})
            current = None

    if current is not None:
        blocks.append({"kind": "raw", "lines": current})

    return blocks


def identify(block):
    text = "".join(block["lines"])
    for name, spec in LISTENERS.items():
        if any(needle in text for needle in spec["match"]):
            return name
    return None


def render_listener(name, timeout):
    spec = LISTENERS[name]
    lines = ["listener {\n", f"    timeout = {timeout}\n"]
    lines.append(f"    on-timeout = {spec['on-timeout']}\n")
    if "on-resume" in spec:
        lines.append(f"    on-resume = {spec['on-resume']}\n")
    lines.append("}\n")
    return "".join(lines)


TIMEOUT_RE = re.compile(r"^(\s*timeout\s*=\s*)\d+", re.M)


def set_timeout(lines, name, timeout):
    """Change only the timeout line, keeping the user's commands and comments."""
    text = "".join(lines)
    new_text, n = TIMEOUT_RE.subn(rf"\g<1>{timeout}", text, count=1)
    return [new_text] if n else [render_listener(name, timeout)]


def edit_idle(file_path, values):
    try:
        with open(file_path) as f:
            lines = f.readlines()
    except FileNotFoundError:
        lines = []

    blocks = split_blocks(lines)
    found = {}
    new_lines = []

    for block in blocks:
        if block["kind"] == "raw":
            new_lines.extend(block["lines"])
            continue

        name = identify(block)
        if name is None:
            new_lines.extend(block["lines"])
            continue

        found[name] = True
        timeout = values.get(name)
        if timeout is None:  # not asked to change: keep as is
            new_lines.extend(block["lines"])
        elif timeout <= 0:
            while new_lines and new_lines[-1].strip() == "":
                new_lines.pop()
            print(f"Removed listener: {name}")
        else:
            new_lines.extend(set_timeout(block["lines"], name, timeout))
            print(f"Updated listener: {name} -> {timeout}s")

    for name in LISTENERS:
        timeout = values.get(name)
        if found.get(name) or timeout is None or timeout <= 0:
            continue
        if new_lines and not new_lines[-1].endswith("\n"):
            new_lines[-1] += "\n"
        if new_lines and new_lines[-1].strip() != "":
            new_lines.append("\n")
        new_lines.append(render_listener(name, timeout))
        print(f"Added listener: {name} -> {timeout}s")

    write_atomic(file_path, "".join(new_lines))


def dump(file_path):
    """Print {"lock": s, "screenOff": s, "suspend": s}; 0 means no listener."""
    try:
        with open(file_path) as f:
            lines = f.readlines()
    except FileNotFoundError:
        lines = []
    result = {name: 0 for name in LISTENERS}
    for block in split_blocks(lines):
        if block["kind"] != "listener":
            continue
        name = identify(block)
        if name is None:
            continue
        m = TIMEOUT_RE.search("".join(block["lines"]))
        if m:
            result[name] = int(m.group(0).split("=")[1])
    print(json.dumps(result))


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--file", default="~/.config/hypr/hypridle.conf")
    p.add_argument("--dump", action="store_true", help="Print current timeouts as JSON")
    p.add_argument("--lock", type=int)
    p.add_argument("--screen-off", type=int)
    p.add_argument("--suspend", type=int)
    args = p.parse_args()

    if args.dump:
        dump(os.path.expanduser(args.file))
        raise SystemExit(0)

    values = {
        "lock": args.lock,
        "screenOff": args.screen_off,
        "suspend": args.suspend,
    }
    edit_idle(os.path.expanduser(args.file), values)
