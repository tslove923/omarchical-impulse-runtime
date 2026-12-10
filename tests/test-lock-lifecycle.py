#!/usr/bin/env python3
"""A surviving engine helper must not retain the supervisor's flock."""
import fcntl
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time
ROOT=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as temporary:
    base=Path(temporary)
    fake=base/'fake-qs'
    fake.write_text('''#!/usr/bin/env python3
import json, os, signal, subprocess, sys, time
from pathlib import Path
# Deliberately allow inherited descriptors, like a daemon-spawning engine.
helper=subprocess.Popen([sys.executable,'-c','import time; time.sleep(30)'],close_fds=False)
Path(os.environ['II_NATIVE_HOME'],'started.json').write_text(json.dumps({'helper':helper.pid}))
signal.signal(signal.SIGTERM,lambda *_:sys.exit(0))
while True:time.sleep(.05)
''');fake.chmod(0o755)
    env=dict(os.environ,II_NATIVE_QS=str(fake),II_NATIVE_HOME=str(base/'profile'),II_NATIVE_FEATURES='workspaces')
    child=subprocess.Popen([sys.executable,ROOT/'bin/ii-control-center','serve'],env=env,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    helper=None
    try:
        marker=base/'profile/started.json';deadline=time.monotonic()+10
        while not marker.exists():
            if child.poll() is not None:raise AssertionError(child.communicate())
            if time.monotonic()>deadline:raise AssertionError('fake engine did not start')
            time.sleep(.05)
        helper=json.loads(marker.read_text())['helper']
        with (base/'profile/runtime.lock').open('a') as lock:
            try:fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
            except BlockingIOError:pass
            else:raise AssertionError('supervisor did not hold the lock')
        child.terminate();child.wait(timeout=5)
        assert child.returncode==0
        os.kill(helper,0) # the helper really is still alive
        with (base/'profile/runtime.lock').open('a') as lock:
            fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        print('PASS supervisor forwards termination, exits cleanly, and releases lock while helper survives')
    finally:
        if child.poll() is None:child.kill();child.wait()
        if helper:
            try:os.kill(helper,signal.SIGTERM)
            except ProcessLookupError:pass
