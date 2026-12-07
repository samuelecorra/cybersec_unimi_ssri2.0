#!/usr/bin/env python3
"""Verifica la wiki di crouter: link, ancore e formattazione.

Uso (da qualunque cartella):  python note/verifica_wiki.py

Controlla tutti i file .md del progetto, esclusa build/:
  * ogni link relativo deve puntare a un file esistente, oppure a un file
    multimediale pubblicato su R2 e registrato in src/data/r2-assets.json
    (immagini e PDF sono esclusi da Git e serviti da R2);
  * un'ancora #Titolo verso un file .md deve coincidere con il testo
    letterale di un titolo del file di destinazione, come la risolve
    Obsidian (spazi codificati come %20);
  * i titoli della wiki non devono contenere apici inversi o «: », che Obsidian
    non gestisce nelle ancore;
  * fuori dai blocchi di codice non devono comparire tag HTML (per
    esempio <details>), che Obsidian e il sito mostrano male.
Esce con codice 1 se trova problemi.
"""
import json
import os
import re
import sys
import urllib.parse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LINK = re.compile(r'\[([^\]]*)\]\((<[^>]+>|[^)\s]+(?:\([^)\s]*\)[^)\s]*)*)\)')
FENCE = re.compile(r'^(\s*>)*\s*(```|~~~)')


def repo_root():
    d = ROOT
    while not os.path.exists(os.path.join(d, '.git')):
        parent = os.path.dirname(d)
        if parent == d:
            return None
        d = parent
    return d


REPO = repo_root()


def r2_assets():
    if not REPO:
        return set()
    path = os.path.join(REPO, 'src', 'data', 'r2-assets.json')
    try:
        with open(path, encoding='utf-8') as f:
            return set(json.load(f).get('assets', {}))
    except (OSError, ValueError):
        return set()


R2 = r2_assets()


def exists(target):
    if os.path.exists(target):
        return True
    if REPO:
        rel = os.path.relpath(target, REPO).replace(os.sep, '/')
        return rel in R2
    return False


def md_files():
    for root, dirs, files in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d != 'build']
        for fn in files:
            if fn.endswith('.md'):
                yield os.path.join(root, fn)


def headings(path, cache={}):
    if path not in cache:
        found, infence = set(), False
        with open(path, encoding='utf-8') as f:
            for line in f:
                if FENCE.match(line):
                    infence = not infence
                    continue
                m = re.match(r'^#{1,6}\s+(.*?)\s*$', line)
                if m and not infence:
                    found.add(m.group(1))
        cache[path] = found
    return cache[path]


def main():
    problems, nlinks = [], 0
    for src in sorted(md_files()):
        rel = os.path.relpath(src, ROOT)
        in_wiki = rel.split(os.sep)[0] == 'wiki'
        infence = False
        with open(src, encoding='utf-8') as f:
            lines = f.read().split('\n')
        for n, line in enumerate(lines, 1):
            if FENCE.match(line):
                infence = not infence
                continue
            if infence:
                continue
            text = re.sub(r'(`+).+?\1', '', line)
            h = re.match(r'^#{1,6}\s+(.*)$', line)
            if in_wiki and h and ('`' in h.group(1) or re.search(r':\s', h.group(1))):
                problems.append(f'{rel}:{n}: titolo con apice inverso o due punti (ancora inaffidabile in Obsidian)')
            if re.search(r'<(details|summary|div|span|br|p)\b', text, re.I):
                problems.append(f'{rel}:{n}: tag HTML fuori dal codice')
            for m in LINK.finditer(text):
                url = m.group(2).strip('<>')
                if url.startswith(('http://', 'https://', 'mailto:')):
                    continue
                nlinks += 1
                path, _, anchor = url.partition('#')
                target = src if path == '' else os.path.normpath(
                    os.path.join(os.path.dirname(src), urllib.parse.unquote(path)))
                if not exists(target):
                    problems.append(f'{rel}:{n}: file inesistente: {url}')
                    continue
                if anchor and target.endswith('.md'):
                    want = urllib.parse.unquote(anchor)
                    if want not in headings(target):
                        problems.append(f'{rel}:{n}: ancora assente in {os.path.basename(target)}: #{want}')
    for p in problems:
        print(p)
    print(f'{nlinks} link controllati, {len(problems)} problemi')
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
