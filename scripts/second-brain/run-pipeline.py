#!/usr/bin/env python3
"""Launch a Second Brain ``.sh`` pipeline through the right bash.

Why this exists: core launches cron scripts by extension — ``.sh``/``.bash`` go to
``bash`` from PATH, everything else to ``sys.executable``. On a default Windows
install ``bash`` on PATH is ``C:\\Windows\\System32\\bash.exe``, the WSL launcher,
which cannot open a Windows script path and dies with
``execvpe(/bin/bash) failed``. Git Bash IS installed, it is just not on PATH: the
Hermes installer records it in ``HERMES_GIT_BASH_PATH``.

Registering the cron job as a ``.py`` wrapper lets the scheduler use the
interpreter it already runs under, and this runner resolves Git Bash the way the
installer does. Nothing in core needs patching.

Usage: ``run-pipeline.py <pipeline.sh> [args...]``
Exit code is the pipeline's own, so a failing sync still fails the cron job.
"""

import os
import shutil
import subprocess
import sys


def _git_bash_candidates():
    """Git Bash locations, in the same order core and the wizard use.

    Kept deliberately identical to ``tools/environments/local.py:_windows_bash_candidates``
    and ``Resolve-GitBash`` in setup-secondbrain.ps1: the interpreter the CORE cron ticker
    would pick and the one this runner picks must be the same, or the printed sync command
    tests a different bash than the scheduled job uses.
    """
    env = os.environ.get("HERMES_GIT_BASH_PATH")
    if env:
        yield env
    local = os.environ.get("LOCALAPPDATA")
    roots = []
    if local:
        roots += [
            # PortableGit the Hermes installer ships (bin, then MinGit usr\bin).
            os.path.join(local, "hermes", "git", "bin"),
            os.path.join(local, "hermes", "git", "usr", "bin"),
        ]
    roots.append(os.path.join(os.environ.get("ProgramFiles", r"C:\Program Files"), "Git", "bin"))
    roots.append(
        os.path.join(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)"), "Git", "bin")
    )
    if local:
        roots.append(os.path.join(local, "Programs", "Git", "bin"))
    home = os.environ.get("HERMES_HOME")
    if home:
        roots.append(os.path.join(home, "git", "bin"))
    for root in roots:
        yield os.path.join(root, "bash.exe")


def _is_wsl_launcher(path):
    """True for the Windows Subsystem for Linux stub, which cannot run a Windows path."""
    norm = os.path.normcase(os.path.abspath(path))
    return norm.endswith(os.path.join("system32", "bash.exe")) or "windowsapps" in norm


def find_bash():
    """Absolute path to a usable bash, or None.

    On POSIX this keeps the historical which->/bin/bash ladder so a non-bash
    ``$SHELL`` (zsh, fish) is never handed a ``.sh`` script.
    """
    if os.name != "nt":
        return shutil.which("bash") or ("/bin/bash" if os.path.isfile("/bin/bash") else None)

    for candidate in _git_bash_candidates():
        if candidate and os.path.isfile(candidate) and not _is_wsl_launcher(candidate):
            return candidate
    found = shutil.which("bash")
    if found and not _is_wsl_launcher(found):
        return found
    return None


def main(argv=None):
    argv = list(sys.argv if argv is None else argv)
    if len(argv) < 2:
        sys.stderr.write("usage: run-pipeline.py <pipeline.sh> [args...]\n")
        return 2

    target = argv[1]
    if not os.path.isfile(target):
        sys.stderr.write(f"pipeline script not found: {target}\n")
        return 2

    bash = find_bash()
    if not bash:
        sys.stderr.write(
            "bash not found. Install Git for Windows (winget install --id Git.Git) "
            "or set HERMES_GIT_BASH_PATH.\n"
        )
        return 127

    return subprocess.call([bash, target] + argv[2:])


if __name__ == "__main__":
    sys.exit(main())
