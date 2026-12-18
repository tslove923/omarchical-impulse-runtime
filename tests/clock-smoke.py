#!/usr/bin/env python3
"""Verify repeated top/left/top/right/top transitions with original clock items."""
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
    os.environ.update(II_NATIVE_HOME=temporary,II_NATIVE_FEATURES='clock',LANG='C.UTF-8')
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
            def ipc(method,*args):return output(['qs','--no-color','ipc','-p',shell,'call','nativeClock',method,*args])
            def check_layout(vertical):
                state=json.loads(ipc('status')).get('states',{}).get(name,{})
                if state.get('vertical') != vertical:return False
                return state.get('width',0)>0 and state.get('height',0)>0 and len(state.get('time',''))==5 and len(state.get('date',''))==10 and state['date'][4]=='-'
            horizontal=None
            for cycle in range(3):
                for label,vertical,x in [('top',False,100),('left',True,0),('top',False,100),('right',True,300),('top',False,100),('bottom',False,100)]:
                    ipc('geometry',name,str(x),'100','40' if vertical else '220','100' if vertical else '32',str(vertical).lower(),label,'HH:mm','yyyy-MM-dd','true')
                    wait_for(lambda:check_layout(vertical))
                    state=json.loads(ipc('status'))['states'][name]
                    if not vertical:
                        dims=(state['width'],state['height'])
                        if horizontal is None:horizontal=dims
                        assert dims==horizontal,(dims,horizontal)
                    print('PASS',cycle+1,label,state,flush=True)
            ipc('geometry',name,'100','100','220','32','false','top','HH:mm','yyyy-MM-dd','false')
            wait_for(lambda: not json.loads(ipc('status'))['slots'][name]['showDate'])
            ipc('hide',name)
            assert json.loads(ipc('status'))['slots'][name]['shown'] is False
            print('PASS_CLOCK_ORIENTATION_ROUND_TRIPS')
        finally:
            subprocess.run([sys.executable,launcher,'stop'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
            try:server.wait(timeout=8)
            except subprocess.TimeoutExpired:server.terminate();server.wait(timeout=5)
