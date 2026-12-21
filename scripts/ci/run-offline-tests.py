"""Run the Python and API tests using the built-in offline tokenizer."""

from importlib.util import find_spec
import os
from pathlib import Path
import sys


def main():
    if find_spec('tiktoken') is not None:
        print('Use the isolated test environment from scripts/ci/requirements.lock.', file=sys.stderr)
        return 2
    if find_spec('fastapi') is None or find_spec('httpx') is None:
        print('Install the API test dependencies from scripts/ci/requirements.lock.', file=sys.stderr)
        return 2

    root = Path(__file__).resolve().parents[2]
    os.chdir(root)
    sys.path.insert(0, str(root))
    os.environ['PYTEST_DISABLE_PLUGIN_AUTOLOAD'] = '1'
    import pytest

    return pytest.main(['-p', 'no:cacheprovider', '-q', 'tests'])


if __name__ == '__main__':
    raise SystemExit(main())
