#!/usr/bin/env python3
"""Check that every FAIRe tool uses one of the three shared requirement sets, exactly.

Galaxy Australia runs tools in BioContainers images. A tool with several requirements needs a
multi-package ("mulled") image built for exactly its packages and versions, so the tools share
three sets, and each set has one image:

- python: the Python FAIRe tools (FAIRe mapper, FAIRe-fier, FAIRe2NCBI, FAIRe2ENA, FAIRe2QIIME, faire2dwc)
- r: the R tools (FAIRe-ator, FAIRe2MDT)
- edna2obis: edna2obis, whose packages would make the Python image much larger
- sense_check: FAIRe sense check, whose PDF needs WeasyPrint (and its drawing libraries)

A tool with a single Bioconda package (SINGLE below) needs no shared set: BioContainers builds an
image for every Bioconda package. eDNAFlow LCA is one.

Each Tool Shed repository is a folder of its own, so each folder carries its own copy of its set,
in its macros.xml or in the tool. This script checks the copies against the sets below. To change
a set, change it here and in every folder that uses it, bump each tool's version suffix, and request
the new image (see `--targets`).

Usage: python3 dev/check_requirements.py [--targets]
  --targets  print each set as BioContainers' multi-package builder takes it (package=version,...)
"""
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

SETS = {
    'python': [('python', '3.12'), ('pandas', '2.2.3'), ('openpyxl', '3.1.5'), ('pyyaml', '6.0.3'),
               ('pypdf', '5.1.0'), ('pydantic', '2.7.0'), ('jinja2', '3.1.6')],
    'r': [('r-base', '4.4.3'), ('r-readxl', '1.6.0'), ('r-openxlsx', '4.2.9'), ('r-dplyr', '1.2.1'),
          ('r-tibble', '3.3.1'), ('r-rcolorbrewer', '1.1_3'), ('r-here', '1.0.2')],
    'edna2obis': [('python', '3.12'), ('pandas', '2.2.3'), ('numpy', '2.5.4'), ('openpyxl', '3.1.5'),
                  ('pyyaml', '6.0.3'), ('pyworms', '0.3.0'), ('pygbif', '0.6.5'), ('multiprocess', '0.70.19'),
                  ('requests', '2.34.2'), ('rich', '15.0.0'), ('pyfiglet', '1.0.3')],
    'sense_check': [('python', '3.12'), ('pandas', '2.2.3'), ('openpyxl', '3.1.5'), ('weasyprint', '70.0')],
}
FOLDERS = {'faire_mapper': 'python', 'fairefier': 'python', 'faire2ncbi': 'python', 'faire2ena': 'python',
           'faire2qiime': 'python', 'faire2dwc': 'python', 'faireator': 'r', 'faire2mdt': 'r',
           'edna2obis': 'edna2obis', 'faire_sense_check': 'sense_check'}
SINGLE = {'ednaflow_lca': ('ednaflow-lca', '0.1.0')}


def folder_requirements(folder):
    """The package requirements written in a tool folder's XML files (its tools and macros.xml)."""
    found = []
    for f in sorted(folder.glob('*.xml')):
        for r in ET.parse(f).getroot().iter('requirement'):
            if r.get('type', 'package') == 'package':
                found.append((r.text.strip(), r.get('version')))
    return found


def mulled_name(packages):
    """The image's name, as Galaxy looks it up, when galaxy-tool-util is installed."""
    try:
        from galaxy.tool_util.deps.mulled.util import build_target, v2_image_name
    except ImportError:
        return None
    return v2_image_name([build_target(n, v) for n, v in packages])


def main():
    tools = Path(__file__).resolve().parent.parent / 'tools'
    problems = []
    folders = sorted(p for p in tools.iterdir() if p.is_dir())
    for name in sorted((set(FOLDERS) | set(SINGLE)) - {p.name for p in folders}):
        problems.append(f'{name}: listed in dev/check_requirements.py but not in tools/')
    for folder in folders:
        found = folder_requirements(folder)
        if not found:
            # A folder with no tools needs none; a tool folder that has lost its requirements is a fault
            if folder.name in FOLDERS:
                problems.append(f'{folder.name}: no package requirements in its XML files (expected the '
                                f'{FOLDERS[folder.name]} set)')
            continue
        if folder.name in SINGLE:
            if found == [SINGLE[folder.name]]:
                print(f'ok  {folder.name}: its own package, {SINGLE[folder.name][0]} {SINGLE[folder.name][1]}')
            else:
                problems.append(f'{folder.name}: expected only {SINGLE[folder.name]}, found {found}')
            continue
        name = FOLDERS.get(folder.name)
        if name is None:
            problems.append(f'{folder.name}: not assigned to a requirement set in dev/check_requirements.py')
            continue
        want = SETS[name]
        if sorted(found) != sorted(want):
            extra = sorted(set(found) - set(want))
            missing = sorted(set(want) - set(found))
            problems.append(f'{folder.name}: differs from the {name} set'
                            + (f'; not in the set: {extra}' if extra else '')
                            + (f'; missing: {missing}' if missing else ''))
        else:
            print(f'ok  {folder.name}: the {name} set')
    print()
    for name, packages in SETS.items():
        image = mulled_name(packages)
        print(f'{name}: {len(packages)} packages' + (f', image {image}' if image else ''))
        if '--targets' in sys.argv:
            print('  ' + ','.join(f'{n}={v}' for n, v in packages))
    if problems:
        print('\n' + '\n'.join(problems), file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
