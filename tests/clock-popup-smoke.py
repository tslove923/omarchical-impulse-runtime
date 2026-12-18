#!/usr/bin/env python3
"""Original popup in a private runtime/bus; synthetic hover, no input injection."""
import json,os,runpy,shutil,subprocess,sys,tempfile,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
if '--private' not in sys.argv:
    sys.exit(subprocess.call(['dbus-run-session','--',sys.executable,__file__,'--private']))
with tempfile.TemporaryDirectory(prefix='impulse-clock-popup-') as tmp:
    base=Path(tmp);os.environ.update(II_NATIVE_HOME=str(base/'profile'),II_NATIVE_FEATURES='clock',LANG='C.UTF-8')
    os.environ.setdefault('XDG_RUNTIME_DIR',f'/run/user/{os.getuid()}');os.environ.setdefault('WAYLAND_DISPLAY','wayland-1')
    os.environ.setdefault('HYPRLAND_INSTANCE_SIGNATURE',json.loads(subprocess.check_output(['hyprctl','instances','-j'],text=True))[0]['instance'])
    launcher=runpy.run_path(str(ROOT/'bin/ii-control-center'));launcher['prepare']()
    shutil.copytree(ROOT/'vendor/ii',base/'runtime');shutil.copy2(ROOT/'tests/clock-popup-probe.qml',base/'runtime/shell.qml')
    with (base/'popup.log').open('w') as log:
        proc=subprocess.Popen(['qs','--no-color','-p',str(base/'runtime')],env=launcher['environment'](),stdout=log,stderr=log)
        def ipc(method,*args):
            return subprocess.check_output(['qs','--no-color','ipc','-p',str(base/'runtime'),'call','clockProbe',method,*args],text=True).strip()
        def wait(check):
            until=time.monotonic()+10
            while time.monotonic()<until:
                if proc.poll() is not None:raise AssertionError((base/'popup.log').read_text())
                try:
                    state=json.loads(ipc('state'))
                    if check(state):return state
                except (ValueError,subprocess.CalledProcessError):pass
                time.sleep(.1)
            raise AssertionError((base/'popup.log').read_text())
        try:
            wait(lambda s:s['loaded'] and s['width']>0)
            for edge in ['top','left','right','bottom','top']:
                ipc('edge',edge)
                s=wait(lambda s:s['loaded'] and s['top']==(edge!='bottom') and s['left']==(edge!='right'))
                assert s['date'] and s['uptime'] and s['todos'],s
                time.sleep(.35)
                layers=json.loads(subprocess.check_output(['hyprctl','layers','-j'],text=True))
                matches=[v for screen in layers.values() for level in screen['levels'].values() for v in level if v.get('pid')==proc.pid]
                assert len(matches)==1,matches
                layer=matches[0]
                monitor=next(m for m in json.loads(subprocess.check_output(['hyprctl','monitors','-j'],text=True)) if m['name']==s['screen'])
                expected_x=monitor['x']+(s['margins']['left'] if s['left'] else s['screenWidth']-s['margins']['right']-s['width'])
                expected_y=monitor['y']+(s['margins']['top'] if s['top'] else s['screenHeight']-s['margins']['bottom']-s['height'])
                assert abs(layer['x']-expected_x)<=1 and abs(layer['y']-expected_y)<=1,(layer,expected_x,expected_y)
                print('PASS clock popup',edge,'compositor placement and original content',flush=True)
            capture=Path('/tmp/impulse-clock-popup.png')
            subprocess.run(['grim','-o',s['screen'],str(capture)],check=True)
            ipc('hide');wait(lambda s:not s['active'] and not s['loaded'])
            print('PASS_CLOCK_POPUP_EDGES_AND_HIDE; screenshot:',capture)
        finally:
            proc.terminate();proc.wait(timeout=8)
            content=(base/'popup.log').read_text()
            if any(v in content for v in ['TypeError:','ReferenceError:','Cannot assign']):raise AssertionError(content)
