#!/usr/bin/env python3
"""Actual metric helpers and API state guards; no GTK, model loading or signals."""
import ast
import io
import json
from pathlib import Path
import runpy
import signal
import sys
import tempfile
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'packages/openvino-chat/source/src'))
from openvino_chat import api, perf

source = (ROOT / 'packages/ooonana/usr/lib/ooonana/ui/task_manager_app.py').read_text()
names = {'read_text', 'read_number', 'cpu_totals', 'network_bytes', 'disk_bytes',
         'disk_delta', 'zram_consumption'}
functions = [node for node in ast.parse(source).body if isinstance(node, ast.FunctionDef) and node.name in names]
helpers = {'Path': Path}
exec(compile(ast.Module(body=functions, type_ignores=[]), 'actual-task-manager-helpers', 'exec'), helpers)
cpu, network = helpers['cpu_totals'], helpers['network_bytes']
assert cpu('cpu 100 0 0 100 0 0 0 0 100 0\n') == (200, 100)
assert cpu('cpu 100 20 10 100 5 2 3 4 50 10\n') == (244, 105)
assert cpu('cpu 1 2 3 4 5 6\n') == (21, 9)
for text in ('', 'cpu 1 2', 'cpu nope 2 3 4 5', 'cpu -1 2 3 4 5'):
    assert cpu(text) is None
with patch.object(perf, '_CPU_SAMPLE', None), patch.object(perf.Path, 'read_text', return_value='cpu 100 0 0 100 0 0 0 0 100 0\n'):
    assert perf._get_linux_cpu_usage() == 'cpu=50.0%'
for text in ('', 'other 1 2 3 4 5', 'cpu -1 2 3 4 5', 'cpu nope 2 3 4 5'):
    with patch.object(perf.Path, 'read_text', return_value=text):
        assert perf._get_linux_cpu_usage() == 'cpu=unknown'

with tempfile.TemporaryDirectory(prefix='ooonana-metrics-api-test-') as temporary:
    work = Path(temporary)
    health = runpy.run_path(str(ROOT / 'packages/ooonana/usr/bin/ooonana-health'))
    proc, blocks = work / 'proc', work / 'blocks'
    (proc / 'pressure').mkdir(parents=True)
    (blocks / 'sda').mkdir(parents=True)
    (proc / 'stat').write_text('cpu 100 0 0 100 0 0 0 0 30 2\n')
    (proc / 'meminfo').write_text('MemAvailable: 2048 kB\n')
    (proc / 'pressure/memory').write_text('some avg10=0.01 total=1000\n')
    (blocks / 'sda/stat').write_text('0 0 0 0 0 0 4\n')
    before = health['performance_counters'](proc, blocks)
    (proc / 'stat').write_text('cpu 140 0 0 160 0 0 0 0 60 4\n')
    (proc / 'pressure/memory').write_text('some avg10=0.02 total=101000\n')
    (blocks / 'sda/stat').write_text('0 0 0 0 0 0 8\n')
    after = health['performance_counters'](proc, blocks)
    sample = health['performance_interval'](before, after, 2)
    assert sample['cpu_busy_percent'] == 40
    assert sample['memory_available_end_bytes'] == 2097152
    assert sample['pressure_stall_percent'] == {'memory': {'some': 5.0}}
    assert sample['disk_write_bytes'] == {'sda': 2048}
    (proc / 'meminfo').write_text('MemTotal:\nmalformed\nSwapFree: -100 kB\nMemAvailable: 42 kB\n')
    assert health['read_memory'](proc / 'meminfo') == {'MemAvailable': 42 * 1024}
    for name, fields in [('zram0', '420 140 180 0'), ('zram1', '100 30'), ('zram2', '45 20 -1')]:
        block = blocks / name
        block.mkdir()
        (block / 'disksize').write_text('1000')
        (block / 'mm_stat').write_text(fields)
    assert helpers['zram_consumption'](blocks) == (420, 140, 180)
    assert [z['device'] for z in health['read_zram'](blocks)] == ['zram0']

    disk, delta = helpers['disk_bytes'], helpers['disk_delta']
    baseline = disk(blocks)
    assert baseline == {('sda', None): (0, 4096)}
    (blocks / 'sdb').mkdir()
    (blocks / 'sdb/diskseq').write_text('42')
    (blocks / 'sdb/stat').write_text('0 0 50000 0 0 0 70000\n')
    (blocks / 'sda/stat').write_text('0 0 3 0 0 0 9\n')
    attached = disk(blocks)
    assert delta(baseline, attached) == (3 * 512, 512)
    assert delta(attached, attached) == (0, 0)
    prior = health['performance_counters'](proc, blocks)
    (blocks / 'sdb/diskseq').write_text('43')
    (blocks / 'sdb/stat').write_text('0 0 80000 0 0 0 90000\n')
    (blocks / 'sda/stat').write_text('0 0 4 0 0 0 10\n')
    assert delta(attached, disk(blocks)) == (512, 512)
    later = health['performance_counters'](proc, blocks)
    assert health['performance_interval'](prior, later, 1)['disk_write_bytes'] == {'sda': 512}
    (blocks / 'sdb/stat').unlink()
    assert delta(attached, disk(blocks)) == (512, 512)
    for bad in ('0 0 3 0 0 0 nope', '0 0 -1 0 0 0 11', '0 0 2 0 0 0 20'):
        (blocks / 'sda/stat').write_text(bad)
        assert delta(attached, disk(blocks)) is None
    boot = work / 'boot-timing.tsv'
    boot.write_text('mounts\t0.55\nmalformed\nservices\t3.15\n')
    assert health['read_boot_stages'](boot) == {'mounts': 0.55, 'services': 3.15}
    assert health['boot_step_durations']({
        'dbus-start': 1.05, 'dbus-end': 1.27, 'wireless-diagnostics-start': 2.4,
        'session-services-start': 1.7, 'session-services-end': 2.45,
        'network-fallback-start': 4.0, 'network-fallback-end': 3.0,
    }) == {'dbus': 0.22, 'session-services': 0.75}
    net = work / 'net'
    net.mkdir()

    def device(name, state, rx=10, tx=20, carrier=None, wifi=False):
        folder = net / name
        (folder / 'statistics').mkdir(parents=True, exist_ok=True)
        (folder / 'operstate').write_text(state)
        for key, value in (('rx_bytes', rx), ('tx_bytes', tx)):
            (folder / 'statistics' / key).write_text(str(value))
        if carrier is not None:
            (folder / 'carrier').write_text(str(carrier))
        if wifi:
            (folder / 'wireless').mkdir(exist_ok=True)
        return folder

    device('lo', 'up', 9999, 9999, 1)
    wlan = device('wlan0', 'down', carrier=0, wifi=True)
    eth = device('eth0', 'up', 100, 200, 1)
    assert network(net) == ('eth0', 100, 200)
    (wlan / 'operstate').write_text('up')
    (wlan / 'carrier').write_text('1')
    assert network(net) == ('wlan0', 10, 20)
    (wlan / 'operstate').write_text('unknown')
    (wlan / 'carrier').unlink()
    assert network(net) == ('eth0', 100, 200)
    (eth / 'operstate').write_text('lowerlayerdown')
    assert network(net) == ('wlan0', 10, 20)  # Missing metadata: cautious fallback.
    (wlan / 'statistics/rx_bytes').write_text('-1')
    assert network(net) is None
    (wlan / 'statistics/rx_bytes').write_text('bad')
    assert network(net) is None
    (wlan / 'statistics/rx_bytes').write_text('10')
    (wlan / 'operstate').write_text('down')
    vpn = device('tun0', 'unknown', 300, 400, 1)
    assert network(net) == ('tun0', 300, 400)
    (vpn / 'carrier').write_text('0')
    assert network(net) is None
    device('dormant0', 'dormant', carrier=1)
    assert network(net) is None
    device('gone0', 'notpresent', carrier=1)
    assert network(net) is None
    refresh = next(node for node in ast.walk(ast.parse(source)) if isinstance(node, ast.FunctionDef) and node.name == 'update_performance')
    assert 'self.previous_network = None' in ast.unparse(refresh)

    state = work / 'api.json'
    good = {'pid': 1234, 'host': '127.0.0.1', 'port': 11435, 'instance_id': 'owned'}
    body = json.dumps({'instance_id': 'owned', 'loaded': False, 'model': 'fixture'}).encode()
    with patch.object(api, 'API_STATE_PATH', state), patch.object(api.os, 'kill') as kill, \
            patch.object(api.urllib.request, 'urlopen', side_effect=lambda *_args, **_kwargs: io.BytesIO(body)) as request:
        for field, values in (
            ('port', [[], [11435], {}, True, 1.5, None, '', 'bad', -1, 0, 65536]),
            ('pid', [[], {}, True, 1.5, None, '', 'bad', -1, 0, 2**31]),
            ('host', [[], {}, [1], {'host': 'bad'}, False, True, 0, 12, None]),
            ('instance_id', [[], {}, True, 12, None, '']),
        ):
            for value in values:
                request.reset_mock()
                state.write_text(json.dumps({**good, field: value}))
                assert not api.api_status()['running'], (field, value)
                assert api.stop_api_process() is False
                request.assert_not_called()
                kill.assert_not_called()
        for data in (b'{broken', b'[]', b'null', b'\xff', b' ' * 65537):
            state.write_bytes(data)
            assert api.api_status() == {'running': False}
            assert api.stop_api_process() is False
            api._remove_owned_state('owned')
            kill.assert_not_called()
        state.write_text(json.dumps(good))
        assert api.api_status()['running']
        assert request.call_args.kwargs['timeout'] == 0.35
        assert request.call_args.args[0] == 'http://127.0.0.1:11435/health'
        request.side_effect = lambda *_args, **_kwargs: io.BytesIO(b'{"instance_id":"other"}')
        assert not api.api_status()['running']
        request.side_effect = lambda *_args, **_kwargs: io.BytesIO(b' ' * 65537)
        assert not api.api_status()['running']
        request.side_effect = TimeoutError('fixture timeout')
        assert not api.api_status()['running']
        for invalid in (0, 1, -1, [], True, api.os.getpid()):
            with patch.object(api, 'api_status', return_value={**good, 'running': True, 'pid': invalid}):
                try:
                    api.stop_api_process()
                except RuntimeError:
                    pass
                else:
                    raise AssertionError('unsafe mocked PID accepted')
                kill.assert_not_called()
        # Stop may encounter newer state from a replacement instance. Keep it.
        state.write_text(json.dumps(good))
        replacement = {**good, 'instance_id': 'replacement'}
        with patch.object(api, 'api_status', return_value={**good, 'running': True}), \
                patch.object(api, '_health_matches', side_effect=[True, False, False]), \
                patch.object(api.os, 'pidfd_open', return_value=91, create=True) as opened, \
                patch.object(api.os, 'close') as closed, \
                patch.object(api.signal, 'pidfd_send_signal', create=True,
                             side_effect=lambda *_args: state.write_text(json.dumps(replacement))) as sent:
            assert api.stop_api_process()
        opened.assert_called_once_with(1234, 0)
        sent.assert_called_once_with(91, signal.SIGTERM, None, 0)
        closed.assert_called_once_with(91)
        kill.assert_not_called()
        assert json.loads(state.read_text()) == replacement
        api._remove_owned_state('owned')
        assert state.exists()
        api._remove_owned_state('replacement')
        assert not state.exists()

        # Server disappears/restarts between status and descriptor binding.
        # Health is checked after binding; never signal numeric replacement PID.
        for bind_error in (None, ProcessLookupError('exited')):
            state.write_text(json.dumps(good))
            with patch.object(api, 'api_status', return_value={**good, 'running': True}), \
                    patch.object(api, '_health_matches', return_value=False), \
                    patch.object(api.os, 'pidfd_open', return_value=91, side_effect=bind_error, create=True), \
                    patch.object(api.os, 'close') as closed, \
                    patch.object(api.signal, 'pidfd_send_signal', create=True) as sent:
                assert api.stop_api_process() is False
                sent.assert_not_called()
                assert closed.call_count == (1 if bind_error is None else 0)
                kill.assert_not_called()
                assert not state.exists()

        state.write_text(json.dumps(good))
        with patch.object(api, 'api_status', return_value={**good, 'running': True}), \
                patch.object(api, '_health_matches', side_effect=[True, False, False]), \
                patch.object(api.os, 'pidfd_open', return_value=91, create=True), \
                patch.object(api.os, 'close') as closed, \
                patch.object(api.signal, 'pidfd_send_signal', create=True,
                             side_effect=ProcessLookupError('bound server exited')):
            assert api.stop_api_process()
            closed.assert_called_once_with(91)
            kill.assert_not_called()

print('ok backend-metrics-api: guest counters, active links, malformed/bounded state, safe mocked signals')
