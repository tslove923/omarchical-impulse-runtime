#!/usr/bin/env python3
"""Verify repeated top/left/top/right/top transitions with original workspace items."""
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
    os.environ.update(II_NATIVE_HOME=temporary,II_NATIVE_FEATURES='workspaces',LANG='C.UTF-8')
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
            name=json.loads(output(['hyprctl','monitors','-j']))[0]['name']
            def ipc(method,*args):return output(['qs','--no-color','ipc','-p',shell,'call','nativeWorkspaces',method,*args])
            def check_layout(vertical):
                state=json.loads(ipc('status')).get('states',{}).get(name,{})
                layout=state.get('layout',{})
                if layout.get('vertical') != vertical or layout.get('slotSize') != 18:return False
                positions=layout.get('positions',[])
                if not positions:return False
                for item in positions:
                    expected=item['index']*18
                    if abs(item['x']-(0 if vertical else expected))>.1:return False
                    if abs(item['y']-(expected if vertical else 0))>.1:return False
                return True
            for cycle in range(3):
                for label,vertical,x in [('top',False,100),('left',True,0),('top',False,100),('right',True,300),('top',False,100)]:
                    ipc('geometry',name,str(x),'100','30' if vertical else '126','126' if vertical else '30','7','true','true' if vertical else 'false')
                    wait_for(lambda:check_layout(vertical))
                    print('PASS',cycle+1,label,'all original workspace layers retain 18px pitch',flush=True)
            print('PASS_WORKSPACE_ORIENTATION_ROUND_TRIPS')
        finally:
            subprocess.run([sys.executable,launcher,'stop'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
            try:server.wait(timeout=8)
            except subprocess.TimeoutExpired:server.terminate();server.wait(timeout=5)
