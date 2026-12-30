#!/usr/bin/env python3
# Update the image repository and tag in the demo Helm values file.

import argparse
import re
from pathlib import Path


def replace_scalar(text: str, key: str, value: str) -> str:
    pattern = re.compile(rf"(?m)^([ \t]*{re.escape(key)}:[ \t]*)['\"]?[^\n'\"]*['\"]?[ \t]*$")
    updated, count = pattern.subn(lambda match: f'{match.group(1)}"{value}"', text, count=1)
    if count != 1:
        raise SystemExit(f"Could not find exactly one '{key}:' entry in values file")
    return updated


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--file', required=True, type=Path)
    parser.add_argument('--repository', required=True)
    parser.add_argument('--tag', required=True)
    args = parser.parse_args()

    text = args.file.read_text(encoding='utf-8')
    # Limit replacements to the image block so unrelated tags are untouched.
    match = re.search(r'(?ms)^image:\s*\n(?P<body>(?:^[ \t]+.*\n?)*)', text)
    if not match:
        raise SystemExit("Could not find the 'image:' block")
    body = match.group('body')
    body = replace_scalar(body, 'repository', args.repository)
    body = replace_scalar(body, 'tag', args.tag)
    updated = text[:match.start('body')] + body + text[match.end('body'):]
    args.file.write_text(updated, encoding='utf-8')
    print(f"Updated {args.file}: {args.repository}:{args.tag}")


if __name__ == '__main__':
    main()
