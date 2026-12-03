"""Run the catalog examples on Python 3.12 and Java 21."""

import argparse
import contextlib
import io
import json
import subprocess
import sys
import tempfile
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlparse

ROOT = Path(__file__).resolve().parents[1]


class Anchors(HTMLParser):
    def __init__(self):
        super().__init__()
        self.ids = set()

    def handle_starttag(self, tag, attrs):
        self.ids.update(value for key, value in attrs if key == 'id')


def records(name):
    return json.loads((ROOT / 'assets' / 'catalog' / name).read_text(encoding='utf-8'))


def verify_python(cards):
    if sys.version_info[:2] != (3, 12):
        raise RuntimeError('Run this check with Python 3.12')
    for type_object in (str, list, dict, set, tuple):
        actual = {name for name in dir(type_object) if not name.startswith('_')}
        covered = {card['name'] for card in cards if card['type'] == type_object.__name__}
        if actual != covered:
            raise ValueError((type_object.__name__, actual - covered, covered - actual))
    for card in cards:
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            exec(compile(card['example'], card['id'], 'exec'), {})
        if output.getvalue().rstrip('\n') != card['output']:
            raise ValueError(f"{card['id']}: expected {card['output']!r}, got {output.getvalue()!r}")
    print(f'Python {sys.version.split()[0]}: {len(cards)} examples passed')


def verify_java(cards):
    version = subprocess.run(
        ['java', '-version'], check=True, capture_output=True
    ).stderr.decode('ascii', errors='replace')
    if 'version "21' not in version:
        raise RuntimeError('Run this check with JDK 21')
    statements = []
    functions = []
    for index, card in enumerate(cards):
        functions.append(f"static void example{index}() {{\n{card['example']}\n}}")
        quoted = [json.dumps(card[field], ensure_ascii=False) for field in ('id', 'output')]
        statements.append(f'check({quoted[0]}, {quoted[1]}, Examples::example{index});')
    code = '''
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;

class Examples {
  static void check(String id, String expected, Runnable example) {
    var capture = new ByteArrayOutputStream();
    var previous = System.out;
    try {
      System.setOut(new PrintStream(capture, true, StandardCharsets.UTF_8));
      example.run();
    } finally {
      System.setOut(previous);
    }
    String actual = capture.toString(StandardCharsets.UTF_8).replace("\\r\\n", "\\n");
    if (actual.endsWith("\\n")) actual = actual.substring(0, actual.length() - 1);
    if (!expected.equals(actual)) {
      throw new AssertionError(id + ": expected [" + expected + "] but got [" + actual + "]");
    }
  }
  public static void main(String[] args) {
''' + '\n'.join(statements) + '\n}\n' + '\n'.join(functions) + '\n}\n'
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder) / 'Examples.java'
        source.write_text(code, encoding='utf-8')
        subprocess.run(['javac', '-encoding', 'UTF-8', '--release', '21', str(source)], check=True)
        subprocess.run(['java', '-cp', folder, 'Examples'], check=True)
    print(f'Java 21: {len(cards)} examples passed')


def verify_links(cards, reference_dir):
    known = {}
    for card in cards:
        url = urlparse(card['url'])
        name = Path(url.path).name
        if name not in known:
            html = Anchors()
            html.feed((reference_dir / name).read_text(encoding='utf-8'))
            known[name] = html.ids
        if unquote(url.fragment) not in known[name]:
            raise ValueError(f"{card['id']}: target not found: {card['url']}")
    print(f'{len(cards)} official documentation targets found')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--reference-dir', type=Path)
    args = parser.parse_args()
    python = records('python-3.12.json')
    java = records('java-21.json')
    verify_python(python)
    verify_java(java)
    if args.reference_dir:
        verify_links(python + java, args.reference_dir)


if __name__ == '__main__':
    main()
