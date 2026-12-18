#!/usr/bin/env python3
"""Temporary configs: independent selection, narrow rollback, update verification."""
import copy
import json
from pathlib import Path
import runpy
import tempfile
import types
import unittest
ROOT=Path(__file__).resolve().parents[1]
m=types.ModuleType('manage');m.__file__=str(ROOT/'bin/manage')
exec(compile(Path(m.__file__).read_text(),m.__file__,'exec'),m.__dict__)
l=runpy.run_path(str(ROOT/'bin/ii-control-center'))

class Lifecycle(unittest.TestCase):
    def config(self):
        return {'version':1,'plugins':[{'id':'other.service'}],'bar':{'layout':{'left':[{'id':'other.widget'}, {'id':'trevor.ii-native-mpris','width':210}], 'right':[], 'center':[]}},'disabledPlugins':['other.disabled']}
    def test_selection_preserves_other_elements(self):
        cfg=self.config();before=copy.deepcopy(cfg)
        slots=m.edit_install(cfg,'mpris')
        self.assertEqual(cfg['bar']['layout']['left'][1],{'id':m.IDS['mpris'],'width':210})
        self.assertFalse(m.present(cfg,m.IDS['control-center']))
        self.assertEqual(cfg['disabledPlugins'],before['disabledPlugins'])
        m.edit_install(cfg,'runtime');m.edit_install(cfg,'workspaces')
        cfg['newSetting']='kept'
        m.edit_uninstall(cfg,'mpris',{'legacySlots':slots,'restoreLegacyOnRemove':True})
        self.assertEqual(cfg['bar']['layout']['left'],before['bar']['layout']['left'])
        self.assertTrue(m.present(cfg,m.IDS['runtime']))
        self.assertTrue(m.present(cfg,m.IDS['workspaces']))
        self.assertEqual(cfg['newSetting'],'kept')
    def test_all_legacy_strings_and_objects(self):
        for feature,ids in m.LEGACY.items():
            for old in ids:
                for row in (old, {'id':old,'width':205}):
                    cfg=self.config();cfg['bar']['layout']['left']=[row]
                    oldcfg=copy.deepcopy(cfg)
                    slots=m.edit_install(cfg,feature)
                    self.assertTrue(m.present(cfg,m.IDS[feature]))
                    m.edit_uninstall(cfg,feature,{'legacySlots':slots,'restoreLegacyOnRemove':True})
                    self.assertEqual(cfg,oldcfg)
    def test_foreign_installation_and_config_race_refused(self):
        with tempfile.TemporaryDirectory() as temp:
            base=Path(temp);m.PLUGINS=base/'plugins';m.PLUGINS.mkdir()
            (m.PLUGINS/'foreign').mkdir()
            with self.assertRaises(RuntimeError):m.destination(base/'source','foreign')
            m.CONFIG=base/'shell.json';m.CONFIG.write_text('{}')
            with self.assertRaises(RuntimeError):m.save_config({'version':1},b'changed')
            self.assertEqual(m.CONFIG.read_text(),'{}')
    def test_restart_rejects_old_pid_and_wrong_build(self):
        original={name:getattr(m,name) for name in ('host_pids','stop_children','run','ROOT','runpy','time')}
        try:
            m.stop_children=lambda:None
            m.run=lambda *args,**kwargs:types.SimpleNamespace(stdout=json.dumps({'ready':True,'build':'wrong','features':['mpris']}))
            m.host_pids=lambda:{12}
            with self.assertRaisesRegex(RuntimeError,'fresh engine'):m.restart_and_verify()
            ticks=iter([0,1,30]);m.time=types.SimpleNamespace(monotonic=lambda:next(ticks),sleep=lambda _:None)
            pids=iter([{12},{13},{13}]);m.host_pids=lambda:next(pids)
            m.runpy=types.SimpleNamespace(run_path=lambda _: {'build_id':lambda:'expected','features':lambda:['mpris'],'ready':lambda:True})
            with self.assertRaisesRegex(RuntimeError,'build/features'):m.restart_and_verify()
            ticks=iter([0,1]);m.time=types.SimpleNamespace(monotonic=lambda:next(ticks),sleep=lambda _:None)
            pids=iter([{12},{13},{13}]);m.host_pids=lambda:next(pids)
            m.run=lambda *args,**kwargs:types.SimpleNamespace(stdout=json.dumps({'ready':True,'build':'expected','features':['mpris']}))
            m.restart_and_verify()
        finally:
            for name,value in original.items():setattr(m,name,value)
    def test_selected_elements_are_independent(self):
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as temp:
            config=Path(temp)/'omarchy/shell.json';config.parent.mkdir()
            for feature in ('clock','mpris','workspaces','control-center'):
                config.write_text(json.dumps({'plugins':[], 'bar':{'layout':{'left':[{'id':m.IDS[feature]}]}}, 'disabledPlugins':[]}))
                with patch.dict(l['features'].__globals__['os'].environ, {'II_NATIVE_ORIGINAL_CONFIG_HOME':temp}, clear=True):
                    self.assertEqual(l['features'](),[feature])
            config.write_text(json.dumps({'plugins':[], 'bar':{'layout':{'left':[{'id':m.IDS['mpris']}]}}, 'disabledPlugins':[m.IDS['mpris']]}))
            with patch.dict(l['features'].__globals__['os'].environ, {'II_NATIVE_ORIGINAL_CONFIG_HOME':temp}, clear=True):self.assertEqual(l['features'](),[])
    def test_only_verified_notification_handoff_is_inherited(self):
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as temp:
            identity='trevor.ii-native-control-center';path=Path(temp)/identity/'installation.json';path.parent.mkdir()
            path.write_text(json.dumps({'plugin':identity,'status':'installed','notificationsDisabledByInstaller':True}))
            with patch.dict(m.os.environ,{'XDG_STATE_HOME':temp}):
                self.assertEqual(m.inherited_notification_handoff([{'row':{'id':identity}}]),str(path))
                path.write_text(json.dumps({'plugin':'unrelated','status':'installed','notificationsDisabledByInstaller':True}))
                self.assertIsNone(m.inherited_notification_handoff([{'row':{'id':identity}}]))
    def test_removal_does_not_reactivate_old_runtime(self):
        cfg=self.config();slots=m.edit_install(cfg,'mpris')
        m.edit_uninstall(cfg,'mpris',{'legacySlots':slots})
        self.assertFalse(m.present(cfg,m.IDS['mpris']))
        self.assertFalse(m.present(cfg,'trevor.ii-native-mpris'))
        self.assertTrue(m.present(cfg,'other.widget'))

if __name__=='__main__':unittest.main(verbosity=2)
