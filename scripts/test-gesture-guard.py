#!/usr/bin/env python3
"""Integration check: temporarily changes live HID values, then verifies recovery.

Run on a Mac with its built-in trackpad. Requires a built TrackpadGuard.
Saved macOS preferences are never written by the helper.
"""
import os
import pathlib
import subprocess
import tempfile
import time

root = pathlib.Path(__file__).resolve().parent.parent
helper = root / ".build/debug/TrackpadGuard"
with tempfile.TemporaryDirectory(prefix="absolutetrackpad-guard-") as folder:
    journal = pathlib.Path(folder) / "recovery.plist"
    for mode in ("normal shutdown", "heartbeat timeout"):
        child = subprocess.Popen(
            [str(helper), "--watch", str(os.getpid()), str(journal)],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
        )
        try:
            ready = child.stdout.readline().strip()
            assert ready == "READY", ready
            assert journal.exists()
            if mode == "heartbeat timeout":
                time.sleep(3.5)
            child.stdin.close()
            child.stdin = None
            output, _ = child.communicate(timeout=5)
            assert child.returncode == 0, output
            assert "RESTORED" in output and not journal.exists(), output
            print(f"PASS: {mode}; original live HID values read back successfully")
        finally:
            if child.poll() is None:
                child.terminate()
                child.wait(timeout=5)
