const { app, BrowserWindow, dialog } = require('electron');
const path = require('node:path');
const fs = require('node:fs');
const { pathToFileURL } = require('node:url');
let server;
let window;
// Only one PRISMA MIX per computer: a second launch focuses the first window.
if (!app.requestSingleInstanceLock()) app.quit();
app.on('second-instance', () => { if (window) { if (window.isMinimized()) window.restore(); window.focus(); } });
app.whenReady().then(async () => {
  const root = app.isPackaged ? process.resourcesPath : path.join(__dirname, '..');
  const { createServer } = await import(pathToFileURL(path.join(root, 'bridge.mjs')).href);
  const measurement = path.join(root, 'measurement', 'measurement.exe');
  const hasMeasurement = process.platform === 'win32' && fs.existsSync(measurement);
  const instance = createServer({
    root: path.join(root, 'dist'),
    desktopMeasurement: hasMeasurement,
    measurementExecutable: hasMeasurement ? measurement : undefined
  });
  server = instance.server;
  // Listens on the local network (key-protected) so an iPad or phone on the same Wi-Fi can open it.
  // Port 8787 if free, any free port otherwise; local-only if the network cannot be used.
  const listen = (port, host) => new Promise((resolve, reject) => {
    const fail = error => { server.off('listening', ok); reject(error); };
    const ok = () => { server.off('error', fail); resolve(); };
    server.once('error', fail); server.once('listening', ok); server.listen(port, host);
  });
  try { await listen(8787, '0.0.0.0'); }
  catch { try { await listen(0, '0.0.0.0'); } catch { await listen(0, '127.0.0.1'); } }
  const origin = 'http://127.0.0.1:' + server.address().port;
  window = new BrowserWindow({ width: 1440, height: 900, minWidth: 960, minHeight: 640, backgroundColor: '#0a0a0b', autoHideMenuBar: true, title: 'PRISMA MIX',
    webPreferences: { sandbox: true, contextIsolation: true, nodeIntegration: false } });
  window.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
  window.webContents.on('will-navigate', (event, url) => { if (new URL(url).origin !== origin) event.preventDefault(); });
  await window.loadURL(origin + '/?key=' + instance.key);
}).catch(error => { dialog.showErrorBox('PRISMA MIX', error.message); app.quit(); });
app.on('window-all-closed', () => app.quit());
app.on('before-quit', () => server?.close());
