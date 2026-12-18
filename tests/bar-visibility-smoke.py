#!/usr/bin/env python3
"""Verify native widget surfaces unmap/remap; private bus/profile, no app actions."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
ROOT=Path(__file__).resolve().parents[1]
if '--private' not in sys.argv:
    sys.exit(subprocess.call(['dbus-run-session','--',sys.executable,__file__,'--private']))

def output(args,**kwargs):return subprocess.check_output([str(a) for a in args],text=True,**kwargs).strip()
def wait_for(check):
    deadline=time.monotonic()+15
    while time.monotonic()<deadline:
        if check():return
        time.sleep(.1)
    raise AssertionError('Timed out waiting for native visibility transition')
with tempfile.TemporaryDirectory(prefix='impulse-visibility-') as temporary:
    os.environ.update(II_NATIVE_HOME=temporary,II_NATIVE_FEATURES='clock,mpris,workspaces',LANG='C.UTF-8')
    os.environ.setdefault('XDG_RUNTIME_DIR',f'/run/user/{os.getuid()}')
    os.environ.setdefault('WAYLAND_DISPLAY','wayland-1')
    os.environ.setdefault('HYPRLAND_INSTANCE_SIGNATURE',json.loads(output(['hyprctl','instances','-j']))[0]['instance'])
    launcher=ROOT/'bin/ii-control-center';shell=ROOT/'vendor/ii/shell.qml'
    with (Path(temporary)/'launcher.log').open('w') as log:
        server=subprocess.Popen([sys.executable,launcher,'serve'],stdout=log,stderr=log)
        try:
            def ready():
                status=subprocess.run([sys.executable,launcher,'status'],capture_output=True,text=True)
                return status.returncode==0
            wait_for(ready)
            engines=[]
            for proc in Path('/proc').glob('[0-9]*'):
                try:
                    args=[os.fsdecode(s) for s in (proc/'cmdline').read_bytes().split(b'\0') if s]
                    if '-n' in args and str(shell) in args:engines.append(int(proc.name))
                except OSError:pass
            assert len(engines)==1,engines
            pid=engines[0]
            name=json.loads(output(['hyprctl','monitors','-j']))[0]['name']
            def ipc(target,method,*args):return output(['qs','--no-color','ipc','-p',shell,'call',target,method,*args])
            def layers():
                data=json.loads(output(['hyprctl','layers','-j']))
                return {entry['namespace'] for screen in data.values() for level in screen['levels'].values() for entry in level if entry.get('pid')==pid}
            media='quickshell:nativeMedia';workspaces='quickshell:nativeWorkspaces';clock='quickshell:nativeClock'
            def geometry():
                ipc('nativeClock','geometry',name,'500','100','180','32','false','top','HH:mm','ddd','true')
                ipc('nativeMedia','geometry',name,'100','100','180','30')
                ipc('nativeWorkspaces','geometry',name,'300','100','126','30','7','true','false')
            geometry();wait_for(lambda:{media,workspaces,clock}<=layers())
            ipc('nativeMedia','hide',name);wait_for(lambda:media not in layers() and workspaces in layers())
            ipc('nativeClock','hide',name);wait_for(lambda:clock not in layers())
            ipc('nativeWorkspaces','hide',name);wait_for(lambda:not ({media,workspaces,clock}&layers()))
            geometry();wait_for(lambda:{media,workspaces,clock}<=layers())
            print('PASS compositor confirms per-element hide and geometry-driven restore')
        finally:
            subprocess.run([sys.executable,launcher,'stop'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
            try:server.wait(timeout=8)
            except subprocess.TimeoutExpired:server.terminate();server.wait(timeout=5)
