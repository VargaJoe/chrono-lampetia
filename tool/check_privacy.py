# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Check staged Git blobs or a committed tree. Never print matched values."""
import argparse
import re
import subprocess
import sys

LOCAL = re.compile(
    r'(?:^|/)(?:\.dart_tool|chrome-device|\.flutter-plugins(?:-dependencies)?|'
    r'key\.properties|local\.properties|\.env|[^/]+\.(?:jks|keystore|p12|pfx|iml))(?:/|$)'
    r'|^(?:artifacts|build|docs/local)/|^docs/[^/]*(?:-phone-|[-_]validation\.md|'
    r'_acceptance\.md|_code_review\.md|pre-release-skin-review|startup[-_]performance)'
    r'|^docs/images/m2/native_windows_', re.I)
RULES = {
    'local path': rb'(?:[a-z]:[\\/]+(?:users|dev)[\\/]+|/(?:home|Users)/)[\w.-]+[\\/]',
    'device identifier': rb'(?:\bserial(?:number)?\b|\bandroid_id\b|\bimei\b|'
                         rb'\badb(?:\.exe)?\s+-s)\s*[:= ]\s*[\x60"\x27]?[a-z0-9-]{8,}\b',
    'installation record': rb'\b(?:firstInstallTime|lastUpdateTime)\s*[:= ]\s*[\x60"]?20\d\d-',
    'private key': rb'-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----',
    'access token': rb'\b(?:gh[pousr]_[a-z0-9]{25,}|github_pat_[a-z0-9_]{30,})',
}
PATTERNS = {name: re.compile(rule, re.I) for name, rule in RULES.items()}


def findings(path, data):
    if LOCAL.search(path):
        yield 'local-only file'
    # Native build products can embed UTF-16 paths.
    for name, pattern in PATTERNS.items():
        if pattern.search(data) or (name == 'local path' and b'\x00' in data
                                    and pattern.search(data.replace(b'\x00', b''))):
            yield name


def git(*args):
    return subprocess.check_output(['git', *args])


def check(revision=None):
    if revision:
        tree = git('rev-parse', '--verify', '--end-of-options', revision + '^{tree}').strip()
        entries = git('ls-tree', '-r', '-z', tree.decode())
    else:
        entries = git('ls-files', '-s', '-z')
    failed = False
    with subprocess.Popen(['git', 'cat-file', '--batch'], stdin=subprocess.PIPE,
                          stdout=subprocess.PIPE) as reader:
        for record in entries.split(b'\0'):
            if not record:
                continue
            meta, path = record.split(b'\t', 1)
            fields = meta.split()
            if fields[0] == b'160000':
                continue
            reader.stdin.write(fields[2 if revision else 1] + b'\n')
            reader.stdin.flush()
            size = int(reader.stdout.readline().split()[2])
            data = reader.stdout.read(size)
            if len(data) != size or reader.stdout.read(1) != b'\n':
                raise RuntimeError('Incomplete Git object')
            path = path.decode('utf-8', 'replace')
            for reason in findings(path, data):
                print(f'{path!r} ({reason})', file=sys.stderr)
                failed = True
        reader.stdin.close()
        if reader.wait():
            raise RuntimeError('Git object check failed')
    return int(failed)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--revision', help='Check a committed tree instead of the Git index')
    sys.exit(check(parser.parse_args().revision))
