#!/usr/bin/env python3
"""List and toggle what starts at login.

Two sources:
  - hl.exec_cmd(...) lines inside hl.on("hyprland.start", ...) blocks of
    ~/.config/hypr/hyprland/execs.lua and ~/.config/hypr/custom/execs.lua.
    Disabling comments the line out ("-- hl.exec_cmd(...)"), enabling removes
    the comment.
  - systemd user units that are enabled. Turning one off masks it for this
    user (works even when the unit is enabled system-wide in /etc/systemd/user,
    where a per-user "disable" does nothing); turning it on unmasks it. Units
    masked from here are remembered in a state file so they stay listed.

Usage:
  startup_manager.py list --state STATE_FILE
  startup_manager.py toggle-exec --file base|custom --line N --expect CMD (--enable|--disable)
  startup_manager.py add-exec --command CMD [--workspace N]
  startup_manager.py remove-exec --line N --expect CMD          (custom file only)
  startup_manager.py toggle-unit --unit UNIT --state STATE_FILE (--enable|--disable)
"""
import argparse
import json
import os
import re
import subprocess
import tempfile

HYPR = os.path.expanduser("~/.config/hypr")
FILES = {
    "base": os.path.join(HYPR, "hyprland", "execs.lua"),
    "custom": os.path.join(HYPR, "custom", "execs.lua"),
}

# Things the session can't work without: shown, but not switchable from the UI
ESSENTIAL_PREFIXES = ["qs -c"]  # the shell itself: turning it off would also hide this page
ESSENTIAL_PARTS = ["dbus-update-activation-environment"]
# Turning these off asks for confirmation first, with this explanation
CONFIRM_EXECS = {
    "gnome-keyring-daemon": "Saved passwords (Wi-Fi, browser, apps) won't be available.",
    "hypridle": "The screen will no longer lock, turn off or suspend when you're away.",
    "cliphist": "Clipboard history will stop being saved.",
    "start_geoclue_agent": "Apps won't get your location (weather, night light timing).",
    "hyprpm reload": "Hyprland plugins (touch gestures) won't load.",
}
CONFIRM_UNITS = {
    "pipewire": "You will have no sound.",
    "pipewire-pulse": "Most apps will have no sound.",
    "wireplumber": "You will have no sound.",
    "gnome-keyring-daemon": "Saved passwords (Wi-Fi, browser, apps) won't be available.",
    "ydotool": "Shell features that simulate input will stop working.",
}
# Shown under the name
UNIT_NOTES = {
    "pipewire": "Needed for sound",
    "pipewire-pulse": "Needed for sound",
    "wireplumber": "Needed for sound",
    "gnome-keyring-daemon": "Stores passwords (Wi-Fi, browser, apps)",
    "p11-kit-server": "Certificate/smart-card access",
    "ydotool": "Input automation (used by some shell features)",
    "xdg-user-dirs": "Creates Documents, Downloads... folders",
}

START_RE = re.compile(r'hl\.on\(\s*"hyprland\.start"')
EXEC_RE = re.compile(r'^(\s*)(--\s*)?hl\.exec_cmd\((.*)\)\s*(--.*)?$')
LUA_STRING_RE = re.compile(r'"((?:[^"\\]|\\.)*)"')
WORKSPACE_RE = re.compile(r'workspace\s*=\s*"?(\d+)')
COMMENT_RE = re.compile(r'^\s*--\s*(.*?)\s*$')


def write_atomic(path, content):
    dir_name = os.path.dirname(os.path.abspath(path))
    os.makedirs(dir_name, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=dir_name)
    try:
        with os.fdopen(fd, "w") as f:
            f.write(content)
        if os.path.exists(path):
            os.chmod(tmp, os.stat(path).st_mode)
        os.replace(tmp, path)
    except Exception:
        if os.path.exists(tmp):
            os.remove(tmp)
        raise


def read_lines(path):
    try:
        with open(path) as f:
            return f.readlines()
    except FileNotFoundError:
        return []


def lua_unescape(s):
    return re.sub(r'\\(.)', r'\1', s)


def lua_escape(s):
    return s.replace("\\", "\\\\").replace('"', '\\"')


def parse_execs(key):
    """Exec entries inside hyprland.start blocks of one file."""
    entries = []
    in_start = False
    group = ""
    for i, line in enumerate(read_lines(FILES[key]), start=1):
        if START_RE.search(line):
            in_start = True
            continue
        if in_start and re.match(r'^end\)', line):
            in_start = False
            continue
        if not in_start:
            continue
        m = EXEC_RE.match(line)
        if m:
            args = m.group(3)
            s = LUA_STRING_RE.search(args)
            if not s:
                continue
            command = lua_unescape(s.group(1))
            ws = WORKSPACE_RE.search(args[s.end():])
            note = (m.group(4) or "").lstrip("-").strip()
            entries.append({
                "file": key,
                "line": i,
                "command": command,
                "enabled": m.group(2) is None,
                "workspace": int(ws.group(1)) if ws else 0,
                "group": group,
                "note": note,
                "essential": any(command.startswith(e) for e in ESSENTIAL_PREFIXES)
                or any(e in command for e in ESSENTIAL_PARTS),
                "confirm": next((r for k, r in CONFIRM_EXECS.items() if k in command), ""),
            })
            continue
        c = COMMENT_RE.match(line)
        if c and c.group(1):
            group = c.group(1)
    return entries


def load_state(path):
    try:
        with open(path) as f:
            data = json.load(f)
            return data if isinstance(data, list) else []
    except (FileNotFoundError, json.JSONDecodeError):
        return []


def save_state(path, units):
    write_atomic(path, json.dumps(sorted(set(units))))


def systemctl(*args):
    return subprocess.run(["systemctl", "--user", *args], capture_output=True, text=True)


def unit_file_description(name):
    """Masked units report no Description; read it from the packaged unit file."""
    for d in ("/usr/lib/systemd/user", "/etc/systemd/user"):
        try:
            with open(os.path.join(d, name)) as f:
                for line in f:
                    if line.startswith("Description="):
                        return line.split("=", 1)[1].strip()
        except OSError:
            pass
    return ""


def list_units(state_path):
    out = systemctl("list-unit-files", "--type=service,socket", "--state=enabled",
                    "--no-legend", "--plain").stdout
    enabled = [line.split()[0] for line in out.splitlines() if line.strip()]
    disabled_by_us = [u for u in load_state(state_path) if u not in enabled]
    # Sorted so a row never moves when its switch is flipped
    names = sorted(enabled + disabled_by_us)
    descriptions = {}
    if names:
        show = systemctl("show", "-p", "Id", "-p", "Description", *names).stdout
        for block in show.strip().split("\n\n"):
            fields = dict(l.split("=", 1) for l in block.splitlines() if "=" in l)
            if "Id" in fields:
                descriptions[fields["Id"]] = fields.get("Description", "")
    result = []
    for name in names:
        base = re.sub(r'\.(service|socket)$', "", name)
        result.append({
            "unit": name,
            "enabled": name in enabled,
            # Masked units echo their own name as Description
            "description": (descriptions.get(name) if descriptions.get(name) not in (None, "", name)
                            else unit_file_description(name)),
            "note": UNIT_NOTES.get(base, ""),
            "confirm": CONFIRM_UNITS.get(base, ""),
        })
    return result


def toggle_exec(key, line_no, expect, enable):
    path = FILES[key]
    lines = read_lines(path)
    if not (1 <= line_no <= len(lines)):
        raise SystemExit("line out of range")
    line = lines[line_no - 1]
    m = EXEC_RE.match(line.rstrip("\n"))
    if not m or expect not in lua_unescape(line):
        raise SystemExit("file changed since it was read; refresh and retry")
    indent, rest = m.group(1), line[len(m.group(1)):]
    rest = re.sub(r'^--\s*', "", rest)
    lines[line_no - 1] = indent + ("" if enable else "-- ") + rest
    write_atomic(path, "".join(lines))


def add_exec(command, workspace):
    path = FILES["custom"]
    lines = read_lines(path)
    call = f'hl.exec_cmd("{lua_escape(command)}"'
    if workspace and workspace > 0:
        call += f', {{ workspace = "{workspace} silent" }}'
    call += ")\n"
    # Insert before the end of the first hyprland.start block, or create one
    start = next((i for i, l in enumerate(lines) if START_RE.search(l)), None)
    end = None
    if start is not None:
        end = next((i for i in range(start + 1, len(lines)) if re.match(r'^end\)', lines[i])), None)
    if end is None:
        if lines and not lines[-1].endswith("\n"):
            lines[-1] += "\n"
        if lines and lines[-1].strip():
            lines.append("\n")
        lines += ['hl.on("hyprland.start", function ()\n', "    " + call, "end)\n"]
    else:
        lines.insert(end, "    " + call)
    write_atomic(path, "".join(lines))


def remove_exec(line_no, expect):
    path = FILES["custom"]
    lines = read_lines(path)
    if not (1 <= line_no <= len(lines)) or not EXEC_RE.match(lines[line_no - 1].rstrip("\n")) \
            or expect not in lua_unescape(lines[line_no - 1]):
        raise SystemExit("file changed since it was read; refresh and retry")
    del lines[line_no - 1]
    write_atomic(path, "".join(lines))


def toggle_unit(unit, state_path, enable):
    if not re.match(r'^[\w@.\-]+\.(service|socket)$', unit):
        raise SystemExit("bad unit name")
    res = systemctl("unmask" if enable else "mask", unit)
    if res.returncode != 0:
        raise SystemExit(res.stderr.strip())
    state = load_state(state_path)
    if enable:
        state = [u for u in state if u != unit]
    else:
        state.append(unit)
    save_state(state_path, state)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("action", choices=["list", "toggle-exec", "add-exec", "remove-exec", "toggle-unit"])
    p.add_argument("--state", help="JSON file remembering units disabled from the UI")
    p.add_argument("--file", choices=list(FILES))
    p.add_argument("--line", type=int)
    p.add_argument("--expect", default="")
    p.add_argument("--command")
    p.add_argument("--workspace", type=int, default=0)
    p.add_argument("--unit")
    g = p.add_mutually_exclusive_group()
    g.add_argument("--enable", action="store_true")
    g.add_argument("--disable", action="store_true")
    a = p.parse_args()

    if a.action == "list":
        print(json.dumps({
            "execs": parse_execs("base") + parse_execs("custom"),
            "units": list_units(a.state) if a.state else [],
        }))
    elif a.action == "toggle-exec":
        toggle_exec(a.file, a.line, a.expect, a.enable)
    elif a.action == "add-exec":
        if not a.command or not a.command.strip():
            raise SystemExit("empty command")
        add_exec(a.command.strip(), a.workspace)
    elif a.action == "remove-exec":
        remove_exec(a.line, a.expect)
    elif a.action == "toggle-unit":
        toggle_unit(a.unit, a.state, a.enable)
