const { app, BrowserWindow } = require('electron');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
let server;
let window;
app.whenReady().then(async () => {
  const root = process.resourcesPath;
  const { createServer } = await import(pathToFileURL(path.join(root,'bridge.mjs')).href);
  const instance = createServer({
    desktopMeasurement:true,
    measurementExecutable:path.join(root,'measurement','measurement.exe')
  });
  server = instance.server;
  await new Promise((resolve,reject) => {
    server.once('error',reject);
    server.listen(0,'127.0.0.1',resolve);
  });
  const origin = 'http://127.0.0.1:' + server.address().port;
  window = new BrowserWindow({width:1280,height:840,autoHideMenuBar:true,
    webPreferences:{sandbox:true,contextIsolation:true,nodeIntegration:false}});
  window.webContents.setWindowOpenHandler(() => ({action:'deny'}));
  window.webContents.on('will-navigate',(event,url) => {
    if(new URL(url).origin !== origin) event.preventDefault();
  });
  await window.loadURL(origin + '/?key=' + instance.key);
}).catch(error => {require('electron').dialog.showErrorBox('PRISMA MIX',error.message);app.quit()});
app.on('window-all-closed',()=>app.quit());
app.on('before-quit',()=>server?.close());
