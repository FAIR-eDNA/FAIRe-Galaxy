// Runs Python (Pyodide) and the FAIRe tools off the page's main thread, so the page stays responsive.
// The page starts this worker from a blob: URL and sends {init: {pyodide, files, pylibs, tools}} first:
// where Pyodide's scripts come from, the bytes of Pyodide's other files by name, of the pure-Python
// libraries (openpyxl, et_xmlfile, pypdf) and of the tools. Then: {id, fn, args} for an engine function, {id, write: {name, data}} to add a
// file, {id, read: path} to get a file's bytes. Messages out: {id, result} or {id, error}, and
// {status} while Python starts.
const say = (status) => self.postMessage({ status });
// Pyodide reports load problems on the console: pass them to the page, which shows the latest one
for (const k of ['error', 'warn']) {
  const orig = console[k].bind(console);
  console[k] = (...a) => { self.postMessage({ log: a.map(String).join(' ').slice(0, 300) }); orig(...a); };
}
self.addEventListener('unhandledrejection', (e) => say('failed: ' + (e.reason?.message || e.reason)));
let py, engine, start;
const ready = new Promise((resolve, reject) => { start = { resolve, reject }; });

async function boot(cfg) {
  // The artifact viewer lets a page load Pyodide's scripts from cdn.jsdelivr.net but not fetch other files
  // from there, so Pyodide's engine, standard library and packages come from the page, which fetched them
  // from its own files and assets: Pyodide asks for them by name, and gets the page's copies.
  const own = cfg.files || {}, realFetch = self.fetch.bind(self);
  self.fetch = async (input, init) => {
    const url = String(input instanceof Request ? input.url : input);
    const name = url.split('?')[0].split('/').pop();
    if (own[name]) return new Response(own[name].slice(0), { status: 200,
      headers: { 'Content-Type': name.endsWith('.wasm') ? 'application/wasm' : name.endsWith('.json') ? 'application/json' : 'application/octet-stream' } });
    return realFetch(input, init);
  };
  const { loadPyodide } = await import(cfg.pyodide + 'pyodide.mjs');
  say('Starting Python');
  py = await loadPyodide({ indexURL: cfg.pyodide });
  say('Loading pandas and the other packages');
  await py.loadPackage(['pandas', 'pydantic', 'pyyaml', 'jinja2'], { messageCallback: () => {} });
  say('Loading the FAIRe tools');
  const site = py.runPython('import site; site.getsitepackages()[0]');
  py.unpackArchive(new Uint8Array(cfg.pylibs), 'zip', { extractDir: site });
  py.FS.mkdirTree('/tools');
  py.unpackArchive(new Uint8Array(cfg.tools), 'zip', { extractDir: '/tools' });
  py.runPython("import importlib, sys; importlib.invalidate_caches(); sys.path.insert(0, '/tools')");
  engine = py.pyimport('engine');
  engine.reset();
  // Load and compile every module the steps use now, so the first step does not wait for it
  say('Preparing the FAIRe tools');
  py.runPython('import openpyxl, faire_mapper, faire_mapper_identify, faire_mapper_review, faire_mapper_apply, '
    + 'faire_primers, faire_method_details, fairefier_cli');
  say('ready');
}

self.onmessage = async ({ data: m }) => {
  if (m.init) {
    boot(m.init).then(start.resolve, (e) => { say('failed: ' + (e.message || e)); start.reject(e); });
    return;
  }
  try {
    await ready;
    if (m.write) {
      py.FS.writeFile('/work/in/' + m.write.name, new Uint8Array(m.write.data));
      self.postMessage({ id: m.id, result: '{"ok": true}' });
    } else if (m.read) {
      const b = py.FS.readFile(m.read);
      self.postMessage({ id: m.id, result: b }, [b.buffer]);
    } else {
      const result = engine[m.fn](...(m.args || []));
      self.postMessage({ id: m.id, result });
    }
  } catch (e) {
    self.postMessage({ id: m.id, error: String(e.message || e) });
  }
};
