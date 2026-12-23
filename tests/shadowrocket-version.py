"""Exercise the actual hook in a disposable repository with a local scanner stub."""
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
script = "scripts/shadowrocket-version.py"
profile = Path("shadowrocket/rule.conf")
version = Path("shadowrocket/version.txt")
next_version = runpy.run_path(str(root / script))["next_version"]
assert next_version("2026.12.31.9", "2027.01.01") == "2027.01.01.1"
assert next_version("2026.12.31.9", "2026.12.31") == "2026.12.31.10"


def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()


def commit():
    git("commit", "-qm", "fixture")
    number = git("show", "HEAD:" + str(version))
    assert git("show", "HEAD:" + str(profile)).count(number) == 2
    return number


with tempfile.TemporaryDirectory() as tmp:
    os.chdir(tmp)
    git("init", "-q")
    git("config", "user.email", "fixture@example.invalid")
    git("config", "user.name", "Fixture")
    git("config", "commit.gpgsign", "false")
    git("config", "core.hooksPath", ".git/hooks")
    for folder in ("shadowrocket", "ruleset"):
        shutil.copytree(root / folder, folder)
    Path("scripts").mkdir()
    shutil.copy(root / script, script)
    original = version.read_text().strip()
    profile.write_text(profile.read_text().replace(original, "2000.01.01.1"))
    version.write_text("2000.01.01.1\n")
    git("add", ".")
    commit()
    hook = Path(".git/hooks/pre-commit")
    hook.parent.mkdir(exist_ok=True)
    shutil.copy(root / ".githooks/pre-commit", hook)
    hook.chmod(0o755)
    scanner = Path(".git/tools/gitleaks")
    scanner.parent.mkdir()
    scanner.write_text('#!/bin/sh\ngit show :shadowrocket/version.txt > .git/scanned\n')
    scanner.chmod(0o755)
    for name in ("ruleset/Home.list", "shadowrocket/itools.conf", "README.md"):
        with open(name, "a") as f:
            f.write("# unrelated\n")
    git("add", ".")
    assert commit() == "2000.01.01.1"
    for name in ("ruleset/Direct.list", "ruleset/AWSDirect.list"):
        with open(name, "a") as f:
            f.write("# release\n")
    git("add", "ruleset")
    with profile.open("a") as f:
        f.write("# unstaged\n")
    git("hook", "run", "pre-commit")
    first = version.read_text().strip()
    assert first != "2000.01.01.1" and first.endswith(".1")
    assert commit() == first == Path(".git/scanned").read_text().strip()
    assert "# unstaged" in git("diff") and "# unstaged" not in git("show", "HEAD:" + str(profile))
    git("add", str(profile))
    second = commit()
    assert second == first[:-1] + "2"
    assert not git("status", "--porcelain")
    subprocess.run(["python3", script, "HEAD^"], check=True)
    assert not git("status", "--porcelain")
    with open("ruleset/GoogleOneVPN.list", "a") as f:
        f.write("# remote change\n")
    git("add", ".")
    git("commit", "--no-verify", "-qm", "web edit")
    subprocess.run(["python3", script, "HEAD^"], check=True)
    assert version.read_text().strip() == first[:-1] + "3"
    assert set(git("diff", "--cached", "--name-only").splitlines()) == {str(profile), str(version)}
print("Shadowrocket version checks passed")
