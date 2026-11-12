#!/usr/bin/env python3
"""Integration check: temporarily changes live HID values, then verifies recovery.

Run on a Mac with its built-in trackpad. Requires a built TrackpadGuard.
Saved macOS preferences are never written by the helper.
"""
import os
import pathlib
import signal
import subprocess
import sys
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

    # A crashed parent closes its pipe even if its normal shutdown code never ran.
    coordinator = subprocess.Popen(
        [sys.executable, "-c", """
import os,subprocess,sys,time
child=subprocess.Popen([sys.argv[1],'--watch',str(os.getpid()),sys.argv[2]],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
print(child.stdout.readline().strip(),flush=True)
while True:
    child.stdin.write('P');child.stdin.flush();time.sleep(0.4)
""", str(helper), str(journal)], stdout=subprocess.PIPE, text=True,
    )
    try:
        assert coordinator.stdout.readline().strip() == "READY"
        coordinator.kill()
        coordinator.wait(timeout=5)
        deadline = time.monotonic() + 5
        while journal.exists() and time.monotonic() < deadline:
            time.sleep(0.05)
        assert not journal.exists(), "Parent crash did not restore settings"
        print("PASS: parent crash restored original live HID values")
    finally:
        if coordinator.poll() is None:
            coordinator.terminate()
            coordinator.wait(timeout=5)
        if journal.exists():
            subprocess.run([str(helper), "--restore", str(os.getpid()), str(journal)], check=True)

    # If the helper itself is killed, the next launch must recover its journal.
    child = subprocess.Popen([str(helper), "--watch", str(os.getpid()), str(journal)],
                             stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
    try:
        assert child.stdout.readline().strip() == "READY"
        # A second process must not override the active session's snapshot.
        duplicate = subprocess.run([str(helper), "--watch", str(os.getpid()), str(journal)], capture_output=True, text=True)
        assert duplicate.returncode != 0 and "already active" in duplicate.stdout
        child.send_signal(signal.SIGKILL)
        child.wait(timeout=5)
        assert journal.exists()
    finally:
        if child.poll() is None:
            child.terminate(); child.wait(timeout=5)
        child.stdin.close()
        if journal.exists():
            recovery = subprocess.run([str(helper), "--restore", str(os.getpid()), str(journal)], capture_output=True, text=True, check=True)
            assert "RESTORED" in recovery.stdout and not journal.exists()
    print("PASS: exclusive ownership and recovery after forced helper termination")
