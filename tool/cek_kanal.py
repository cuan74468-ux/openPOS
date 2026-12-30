"""Validate the exact public metadata. Optional local APK comparison before promotion."""
import hashlib
import json
from pathlib import Path
import re
import sys


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def validate(raw):
    require(len(raw) <= 1024, 'Metadata terlalu besar')
    data = json.loads(raw.decode('utf-8'))
    require(isinstance(data, dict) and set(data) == {
        'schema', 'package', 'version', 'build', 'bytes', 'sha256', 'available'
    }, 'Hanya identitas versi dan status distribusi yang diizinkan')
    require(raw == (json.dumps(data, indent=2) + '\n').encode(), 'Gunakan JSON baku tanpa kunci ganda')
    require(type(data['schema']) is int and data['schema'] == 1 and
            data['package'] == 'id.linggauai.kasirumkm', 'Skema atau ID paket keliru')
    require(type(data['available']) is bool, 'Status tidak sah')
    require(type(data['bytes']) is int and 1 <= data['bytes'] <= 209715200, 'Ukuran tidak sah')
    require(type(data['build']) is int and 1 <= data['build'] <= 2100000000, 'Kode tidak sah')
    require(re.fullmatch(r'[a-f0-9]{64}', data['sha256']), 'SHA-256 tidak sah')
    require(re.fullmatch(r'(?:0|[1-9][0-9]{0,5})(?:\.(?:0|[1-9][0-9]{0,5})){2}', data['version']),
            'Versi harus stabil')
    version, code = re.search(r'^version: ([0-9.]+)\+(\d+)$', Path('pubspec.yaml').read_text(), re.M).groups()
    def parts(v):
        return tuple(map(int, v.split('.')))
    require((parts(data['version']) < parts(version) and data['build'] < int(code)) or
            (data['version'] == version and data['build'] == int(code)), 'Versi belum ada di kode')
    return data


if __name__ == '__main__':
    info = validate(Path('landing/version.json').read_bytes())
    if len(sys.argv) == 2:
        apk = Path(sys.argv[1])
        require(apk.stat().st_size == info['bytes'], 'Ukuran APK berbeda')
        with apk.open('rb') as source:
            digest = hashlib.sha256()
            for part in iter(lambda: source.read(1024 * 1024), b''):
                digest.update(part)
        require(digest.hexdigest() == info['sha256'], 'SHA-256 APK berbeda')
    print('PASS versi', info['version'], 'build', info['build'], 'ditawarkan', info['available'])
