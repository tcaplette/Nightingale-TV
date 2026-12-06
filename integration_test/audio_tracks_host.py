#!/usr/bin/env python3
"""Host side of audio_tracks_live_test.dart: follows the test's log and carries
out each "AUDIO HOST <verb> ..." line on the emulator.

  audio_tracks_host.py <flutter log> <screenshot dir> <adb serial>

Verbs: key K (adb input keyevent KEYCODE_K) | snap NAME (a screenshot).
"""
import re
import subprocess
import sys
import time

log, shots, serial = sys.argv[1], sys.argv[2], sys.argv[3]

with open(log, errors='replace') as f:
    while True:
        line = f.readline()
        if not line:
            time.sleep(0.05)
            continue
        if 'All tests passed' in line or 'Some tests failed' in line:
            break
        m = re.search(r'AUDIO HOST (\w+) (\S+)$', line.strip())
        if not m:
            continue
        verb, arg = m.groups()
        if verb == 'key':
            subprocess.run(['adb', '-s', serial, 'shell', 'input', 'keyevent', f'KEYCODE_{arg}'], check=False)
        elif verb == 'snap':
            with open(f'{shots}/{arg}.png', 'wb') as out:
                subprocess.run(['adb', '-s', serial, 'exec-out', 'screencap', '-p'], stdout=out, check=False)
