"""Targeted packaging contracts; fixture engine is never executed."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location('package', Path(__file__).resolve().parents[3] / 'tools/mv30_package/package.py')
pkg = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(pkg)


class PackagingContracts(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='mv30-pack12-')
        self.root = Path(self.temp.name)
        self.source = self.root / '旧包 中文 空格' / 'project'
        (self.source / '.godot/imported').mkdir(parents=True)
        (self.source / 'project.godot').write_bytes(b'config_version=5\n')
        (self.source / '.godot/imported/test.cache').write_bytes(b'prepared')
        (self.source / 'LICENSE.md').write_text('project notices', encoding='utf-8')
        self.engine = self.root / 'engine-cache'
        (self.engine / 'engine').mkdir(parents=True)
        for name in (pkg.EXE, pkg.CONSOLE):
            (self.engine / 'engine' / name).write_bytes(b'fixture-not-an-executable')
        for name in ('LICENSE.txt', 'COPYRIGHT.txt'):
            (self.engine / name).write_text('fixture notice', encoding='utf-8')
        self.output = self.root / '新包 中文 & 空格'
        self.guard = patch.object(pkg, 'check_engine', return_value=self.engine)
        self.guard.start()

    def tearDown(self):
        self.guard.stop()
        self.temp.cleanup()

    def build(self):
        return pkg.build(self.source, self.engine, self.output, 'a' * 40, 'fixture')

    def test_preserves_source_and_licenses_and_isolated_launch(self):
        before = {p.as_posix(): pkg.digest(self.source / p) for p in pkg.inventory(self.source)}
        self.build()
        self.assertEqual(before, {p.as_posix(): pkg.digest(self.source / p) for p in pkg.inventory(self.source)})
        self.assertTrue((self.output.with_suffix('.zip')).is_file())
        self.assertTrue((self.output / 'project/LICENSE.md').is_file())
        identity = json.loads((self.output / 'BUILD_IDENTITY.json').read_text())
        self.assertEqual(identity['source_files_sha256'], before)
        self.assertGreater(pkg.verify(self.output), 7)
        self.assertFalse((self.output / 'portable-profile').exists())

    def test_refuses_existing_output_without_touching(self):
        self.output.mkdir()
        sentinel = self.output / 'save.dat'
        sentinel.write_bytes(b'old-save')
        with self.assertRaises(ValueError):
            self.build()
        self.assertEqual(sentinel.read_bytes(), b'old-save')

    def test_refuses_existing_archive(self):
        self.output.with_suffix('.zip').write_bytes(b'old-zip')
        with self.assertRaises(ValueError):
            self.build()
        self.assertFalse(self.output.exists())

    def test_refuses_existing_checksum(self):
        sidecar = Path(str(self.output) + '.zip.sha256')
        sidecar.write_bytes(b'old-checksum')
        with self.assertRaises(ValueError):
            self.build()
        self.assertEqual(sidecar.read_bytes(), b'old-checksum')

    def test_output_directory_can_have_dots(self):
        self.output = self.root / 'candidate.v1'
        self.build()
        self.assertTrue((self.root / 'candidate.v1.zip').is_file())

    def test_requires_prepared_cache(self):
        self.source = self.root / 'unprepared'
        self.source.mkdir()
        (self.source / 'project.godot').write_text('config_version=5')
        with self.assertRaises(ValueError):
            self.build()
        self.assertFalse(self.output.exists())

    def test_detects_source_mutation_during_copy(self):
        real_copy = pkg.shutil.copy2
        def mutating_copy(src, dst):
            result = real_copy(src, dst)
            if Path(src).name == 'project.godot':
                Path(src).write_bytes(b'concurrent edit')
            return result
        with patch.object(pkg.shutil, 'copy2', side_effect=mutating_copy):
            with self.assertRaisesRegex(ValueError, 'Source changed'):
                self.build()
        self.assertFalse(Path(str(self.output) + '.zip').exists())

    def test_refuses_nested_output_and_git_worktree(self):
        self.output = self.source / 'nested'
        with self.assertRaises(ValueError):
            self.build()
        self.output = self.root / 'worktree/out'
        (self.root / 'worktree').mkdir()
        (self.root / 'worktree/.git').write_text('gitdir: somewhere')
        with self.assertRaises(ValueError):
            self.build()

    def test_detects_corruption(self):
        self.build()
        (self.output / 'engine' / pkg.EXE).write_bytes(b'corrupted')
        with self.assertRaises(ValueError):
            pkg.verify(self.output)

    def test_cache_tamper_rejected_by_real_guard(self):
        self.guard.stop()
        self.guard = patch.object(pkg, 'check_engine', wraps=pkg.check_engine)
        self.guard.start()
        for name in pkg.PINS:
            (self.engine / name).write_bytes(b'not official')
        with self.assertRaises(ValueError):
            self.build()
        self.assertFalse(self.output.exists())

    def test_manifest_escape_rejected(self):
        self.build()
        sentinel = self.root / 'outside'
        sentinel.write_bytes(b'outside')
        (self.output / 'SHA256.json').write_text(json.dumps({'../outside': pkg.digest(sentinel)}))
        with self.assertRaises(ValueError):
            pkg.verify(self.output)


if __name__ == '__main__':
    unittest.main(verbosity=2)
