#!/usr/bin/env python3
"""Isolated installer lifecycle tests: no live shell, bus, or system mutation."""
import copy, json, pathlib, tempfile, types
m=types.ModuleType('ii_installer');m.__file__=str(pathlib.Path(__file__).resolve().parents[1] / 'bin/install')
exec(compile(pathlib.Path(m.__file__).read_text(),m.__file__,'exec'),m.__dict__)
with tempfile.TemporaryDirectory() as temporary:
    base=pathlib.Path(temporary)
    m.ROOT=base/'checkout';m.ROOT.mkdir()
    m.CONFIG=base/'config/shell.json';m.CONFIG.parent.mkdir()
    m.TARGET=base/'config/plugins'/m.PLUGIN
    m.STATE_DIR=base/'state';m.STATE=m.STATE_DIR/'installation.json'
    cfg={'version':1,'bar':{'layout':{'right':[{'id':'untouched'},{'id':m.OLD,'mySetting':17}]}},'plugins':[],'disabledPlugins':['omarchy.lock']}
    prior=copy.deepcopy(cfg)
    known={m.NOTIFICATIONS:{'id':m.NOTIFICATIONS,'enabled':True},m.OLD:{'id':m.OLD,'enabled':True}}
    calls=[]
    def sync():m.CONFIG.write_text(json.dumps(cfg))
    sync()
    def ipc(method,*args):
        calls.append((method,args))
        if method=='ping':return 'ok'
        if method=='listShellConfig':return json.dumps(cfg)
        if method=='listPlugins':return json.dumps(list(known.values()))
        if method=='rescanPlugins':
            if m.TARGET.exists():known[m.PLUGIN]={'id':m.PLUGIN,'enabled':False}
            else:known.pop(m.PLUGIN,None)
            return ''
        if method=='setPluginEnabled':
            plugin=args[0];known[plugin]['enabled']=False
            for entries in cfg['bar']['layout'].values():entries[:]=[e for e in entries if e['id']!=plugin]
            cfg['plugins'][:]=[e for e in cfg['plugins'] if e['id']!=plugin]
            if plugin==m.NOTIFICATIONS:cfg['disabledPlugins'].append(plugin)
        elif method=='enablePlugin':
            plugin=args[0];known[plugin]['enabled']=True
            if plugin==m.NOTIFICATIONS:cfg['disabledPlugins'].remove(plugin)
            else:
                placement=json.loads(args[1]);entries=cfg['bar']['layout'].setdefault(placement.get('section','right'),[])
                entries.insert(placement.get('index',len(entries)),{'id':plugin})
        elif method=='setBarWidget':
            plugin,key,value,selector=args
            for entries in cfg['bar']['layout'].values():
                for entry in entries:
                    if entry['id']==plugin:entry[key]=json.loads(value)
        else:raise AssertionError(method)
        sync();return 'ok'
    m.ipc=ipc;m.run=lambda command:None;m.shutil.which=lambda command:'/usr/bin/omarchy'
    m.notification_owner=lambda:False
    m.runtime_status=lambda **kwargs:{"ready":True}
    m.install()
    assert m.TARGET.is_symlink() and m.NOTIFICATIONS in cfg['disabledPlugins']
    assert not m.locations(cfg,m.OLD) and m.locations(cfg,m.PLUGIN)
    cfg['newSetting']='preserved';cfg['bar']['layout']['right'].append({'id':'new-user-widget'});sync()
    m.uninstall()
    assert not m.TARGET.is_symlink() and not m.STATE.exists()
    assert cfg['disabledPlugins']==['omarchy.lock']
    assert m.locations(cfg,m.OLD)[0]['entry']==prior['bar']['layout']['right'][1]
    assert cfg['newSetting']=='preserved' and m.locations(cfg,'new-user-widget')
    assert not m.locations(cfg,m.PLUGIN)
    print('PASS mocked install/notification handover/incremental rollback preserves newer unrelated settings')
    before=copy.deepcopy(cfg);calls.clear()
    def fail_doctor(command):raise RuntimeError('doctor failed')
    m.run=fail_doctor
    try:m.install()
    except RuntimeError:pass
    else:raise AssertionError('doctor failure accepted')
    assert cfg==before and not calls and not m.STATE.exists()
    print('PASS doctor failure stops before shell IPC or plugin/config mutations')
    run_calls=[]
    m.run=lambda command:run_calls.append([str(part) for part in command])
    real_wait=m.wait_runtime_ready
    def fail_ready():
        raise RuntimeError('runtime never became ready; runtime.log')
    m.wait_runtime_ready=fail_ready
    try:m.install(packages=True)
    except RuntimeError:pass
    else:raise AssertionError('unready runtime accepted')
    assert run_calls[0]==['bash',str(m.ROOT / 'bin/setup-dependencies'),'--install']
    assert json.loads(m.STATE.read_text())['status']=='installing'
    assert m.locations(cfg,m.PLUGIN)
    m.uninstall()
    print('PASS runtime readiness failure retains rollback record; uninstall recovers')
    m.wait_runtime_ready=real_wait
    m.notification_owner=lambda:True
    m.notification_owner_is_omarchy=lambda:False
    try:m.wait_notification_release(timeout=0)
    except RuntimeError as error:assert 'still owned' in str(error)
    else:raise AssertionError('existing notification daemon accepted')
    def fail_bus():
        raise RuntimeError('notification daemon still owns name')
    m.wait_notification_release=fail_bus
    try:m.install()
    except RuntimeError:pass
    else:raise AssertionError('conflicting notification daemon accepted')
    assert json.loads(m.STATE.read_text())['status']=='installing'
    assert not m.locations(cfg,m.PLUGIN)
    m.uninstall()
    print('PASS existing notification daemon prevents new plugin activation, rollback recovers')
    run_calls.clear()
    m.notification_owner_is_omarchy=lambda:True
    m.runtime_status=lambda **kwargs:{'ready':True}
    m.install()
    assert ['omarchy-restart-shell'] in run_calls
    assert m.locations(cfg,m.PLUGIN)
    assert json.loads(m.STATE.read_text())['hostRestartForNotificationHandoff'] is True
    m.uninstall()
    print('PASS verified Omarchy owner permits sanctioned restart after new service activation')
    m.runtime_status=lambda **kwargs:{'ready':False,'log':'test-runtime.log'}
    try:real_wait(timeout=0)
    except RuntimeError as error:assert 'runtime.log' in str(error)
    else:raise AssertionError('readiness deadline not enforced')
    print('PASS readiness timeout reports runtime log')
    # A pre-branding native install must restore its actual ID, not the older
    # adapted implementation, and unrelated settings must remain intact.
    native_legacy='trevor.ii-native-control-center'
    for rows in cfg['bar']['layout'].values():
        for row in rows:
            if row['id']==m.OLD:row['id']=native_legacy
    known[native_legacy]={'id':native_legacy,'enabled':True}
    sync()
    m.runtime_status=lambda **kwargs:{'ready':True}
    m.wait_notification_release=lambda:None
    m.install()
    assert json.loads(m.STATE.read_text())['oldPlugin']==native_legacy
    assert not m.locations(cfg,native_legacy) and m.locations(cfg,m.PLUGIN)
    m.uninstall()
    assert m.locations(cfg,native_legacy)[0]['entry']['mySetting']==17
    assert cfg['newSetting']=='preserved' and m.locations(cfg,'new-user-widget')
    print('PASS pre-branding native ID rollback preserves original settings')
