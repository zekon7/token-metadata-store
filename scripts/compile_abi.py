#!/usr/bin/env python3
'''Compile a standalone Solidity source and write ABI and bytecode files.'''

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path


def parse_args(argv=None):
    parser = argparse.ArgumentParser(description='Compile a Solidity file with solc.')
    parser.add_argument('source', type=Path, help='Solidity source file')
    parser.add_argument('--out-dir', type=Path, help='Directory for generated files')
    parser.add_argument('--solc', default='solc', help='solc executable to use')
    return parser.parse_args(argv)


def main(argv=None):
    args = parse_args(argv)
    if shutil.which(args.solc) is None:
        print(f'solc not found: {args.solc}', file=sys.stderr)
        return 2
    source = args.source.resolve()
    if not source.is_file():
        print(f'source not found: {source}', file=sys.stderr)
        return 2
    out_dir = (args.out_dir or source.parent).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    command = [args.solc, '--combined-json', 'abi,bin', str(source)]
    completed = subprocess.run(command, capture_output=True, text=True)
    if completed.returncode != 0:
        sys.stderr.write(completed.stderr)
        return completed.returncode
    payload = json.loads(completed.stdout)
    contracts = payload.get('contracts', {})
    if not contracts:
        print('solc produced no contracts', file=sys.stderr)
        return 1
    _, artifact = next(iter(contracts.items()))
    abi_path = out_dir / f'{source.stem}.abi.json'
    bin_path = out_dir / f'{source.stem}.bin'
    abi = json.loads(artifact['abi'])
    abi_path.write_text(json.dumps(abi, indent=2) + '\n', encoding='utf-8')
    bin_path.write_text(artifact['bin'] + '\n', encoding='utf-8')
    print(f'wrote {abi_path.name} and {bin_path.name}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
