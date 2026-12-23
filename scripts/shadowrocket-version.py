"""Synchronize Shadowrocket release markers in the Git index before publishing."""
from datetime import datetime, timedelta, timezone
from pathlib import Path
import re
import subprocess
import sys

PROFILE = "shadowrocket/rule.conf"
VERSION = "shadowrocket/version.txt"
LOCAL = re.compile(
    r"^RULE-SET,https://raw\.githubusercontent\.com/orange23qi/Clash/"
    r"(?:refs/heads/)?main/(ruleset/[\w.-]+),", re.M)
NUMBER = r"\d{4}\.\d{2}\.\d{2}\.\d+"
MARKERS = (rf"^# Version: ({NUMBER}) \| Shadowrocket ",
           rf"^📌 配置版本 ({NUMBER}) = select,DIRECT,hidden=0$")


def git(*args, data=None):
    return subprocess.check_output(["git", *args], input=data).decode("utf-8")


def parse(value):
    if not re.fullmatch(NUMBER, value):
        raise SystemExit("Invalid Shadowrocket version: " + value)
    return tuple(map(int, value.split(".")))


def next_version(previous, today):
    date, revision = previous.rsplit(".", 1)
    if today < date:
        raise SystemExit("Local date precedes the previous Shadowrocket release")
    return f"{today}.{int(revision) + 1 if date == today else 1}"


def render(text, version):
    for pattern in MARKERS:
        matches = list(re.finditer(pattern, text, re.M))
        if len(matches) != 1:
            raise SystemExit("Expected one Shadowrocket header and one version group")
        start, end = matches[0].span(1)
        text = text[:start] + version + text[end:]
    return text


def main(base):
    changed = set(git("diff", "--cached", "--no-renames", "--name-only", "-z",
                      base, "--", PROFILE, VERSION, "ruleset").split("\0"))
    if not any(changed):
        return
    profile = git("show", ":" + PROFILE)
    if not changed.intersection({PROFILE, VERSION, *LOCAL.findall(profile)}):
        return
    previous = git("show", base + ":" + VERSION).strip()
    staged = git("show", ":" + VERSION).strip()
    today = datetime.now(timezone(timedelta(hours=8))).strftime("%Y.%m.%d")
    # A repeated hook, or a push already versioned locally, needs no second bump.
    target = staged if parse(staged) > parse(previous) else next_version(previous, today)
    updated = {PROFILE: render(profile, target), VERSION: target + "\n"}
    if updated[PROFILE] == profile and git("show", ":" + VERSION) == updated[VERSION]:
        return

    # Only the two marker values may change in an unstaged profile. Never
    # include unrelated local edits in the commit or overwrite a local version.
    for name in updated:
        if not Path(name).is_file() or Path(name).is_symlink():
            raise SystemExit("Missing or unsafe release file: " + name)
    if Path(VERSION).read_bytes() != git("show", ":" + VERSION).encode():
        raise SystemExit("Unstaged edits in " + VERSION + " — stage or restore them first")
    working = render(Path(PROFILE).read_bytes().decode(), target)
    entries = []
    for path, content in updated.items():
        blob = git("hash-object", "-w", "--stdin", data=content.encode()).strip()
        entries.append(f"100644 {blob}\t{path}\n")
    git("update-index", "--index-info", data="".join(entries).encode())
    Path(PROFILE).write_bytes(working.encode())
    Path(VERSION).write_bytes(updated[VERSION].encode())
    print("Shadowrocket", target)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "HEAD")
