"""Build the FAIRe workbook builder web page from this repository.

The page (index.html and worker.js) runs the FAIRe mapper, FAIRe-fier and the converters written in
Python inside the web browser, with Pyodide. This script gathers what the page loads:

  tools.zip    engine.py and the tools' own folders (scripts, checklists, templates), as in tools/
  pylibs.zip   openpyxl, et_xmlfile and pypdf, which Pyodide does not include, at the versions the
               FAIRe mapper's Galaxy wrapper names
  demo/        the SEA-MES example, from shiny/demo/seames
  assets.json  where Pyodide comes from, the two zips and the tool versions

Usage: python web/build_site.py OUTDIR [--release NAME] [--pyodide URL]

The workflow web.yaml runs this at each release and publishes OUTDIR with GitHub Pages, so the page
always runs the tools of the latest release. Pyodide (Python, pandas and the other packages) loads
from the Pyodide CDN.
"""
import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WEB = ROOT / 'web'
PYODIDE = 'https://cdn.jsdelivr.net/pyodide/v314.0.8/full/'
TOOLS = ['faire_mapper', 'fairefier', 'faire2ncbi', 'faire2ena', 'faire2qiime', 'faire2dwc', 'faire_sense_check']
DEMO = ['SEA-MES_10L_samples.csv', '4_SEA-MES_16S_ASV_level_output_with_seq.csv',
        '5_SEA_MES_Fish16S_Tax_Feb_27_2025.csv', 'methods.txt', 'SEA-MES_notes.md',
        'filereport_read_run_PRJNA1263580.tsv']
ET_XMLFILE = '2.0.0'   # openpyxl's one dependency


def skipped(path):
    """Galaxy's own files (tool and macro XML) and test data, which the page does not need."""
    if {'test-data', '__pycache__'} & set(path.parts) or path.name in ('README.md', 'tool_test_output.html'):
        return True
    head = path.read_text(errors='replace')[:2000] if path.suffix == '.xml' else ''
    return '<tool ' in head or '<macros>' in head


def token(xml, name):
    m = re.search(rf'<token name="@{name}@">([^<]*)</token>', xml.read_text())
    return m.group(1) if m else ''


def requirement(xml, package):
    m = re.search(rf'<requirement type="package" version="([^"]+)">{package}</requirement>', xml.read_text())
    if not m:
        sys.exit(f'{xml} names no version of {package}')
    return m.group(1)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('outdir')
    ap.add_argument('--release', default='the main branch')
    ap.add_argument('--pyodide', default=PYODIDE, help='where Pyodide loads from (default: the Pyodide CDN)')
    a = ap.parse_args(argv)
    out = Path(a.outdir)
    if out.exists():
        shutil.rmtree(out)
    (out / 'demo' / 'seames').mkdir(parents=True)

    for f in ('index.html', 'worker.js'):
        shutil.copy(WEB / f, out / f)
    for f in DEMO:
        shutil.copy(ROOT / 'shiny' / 'demo' / 'seames' / f, out / 'demo' / 'seames' / f)

    with zipfile.ZipFile(out / 'tools.zip', 'w', zipfile.ZIP_DEFLATED) as z:
        z.write(WEB / 'engine.py', 'engine.py')
        for tool in TOOLS:
            for p in sorted((ROOT / 'tools' / tool).rglob('*')):
                if p.is_file() and not skipped(p):
                    z.write(p, p.relative_to(ROOT / 'tools'))

    macros = ROOT / 'tools' / 'faire_mapper' / 'macros.xml'
    wanted = [f'openpyxl=={requirement(macros, "openpyxl")}', f'et_xmlfile=={ET_XMLFILE}',
              f'pypdf=={requirement(macros, "pypdf")}']
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run([sys.executable, '-m', 'pip', 'download', '--quiet', '--no-deps', '--only-binary=:all:',
                        '-d', tmp, *wanted], check=True)
        with zipfile.ZipFile(out / 'pylibs.zip', 'w', zipfile.ZIP_DEFLATED) as z:
            for wheel in sorted(Path(tmp).glob('*.whl')):
                with zipfile.ZipFile(wheel) as w:
                    for name in w.namelist():
                        z.writestr(name, w.read(name))

    fairefier = ROOT / 'tools' / 'fairefier' / 'fairefier.xml'
    version = {'mapper': f'{token(macros, "TOOL_VERSION")}+galaxy{token(macros, "VERSION_SUFFIX")}',
               'fairefier': f'{token(fairefier, "TOOL_VERSION")}+galaxy{token(fairefier, "VERSION_SUFFIX")}',
               'release': a.release}
    (out / 'assets.json').write_text(json.dumps({'pyodide': a.pyodide, 'pylibs': 'pylibs.zip',
                                                 'tools': 'tools.zip', 'version': version}, indent=1) + '\n')
    print(f'Built {out}: FAIRe mapper {version["mapper"]}, FAIRe-fier {version["fairefier"]}; '
          f'{", ".join(wanted)}')


if __name__ == '__main__':
    main()
