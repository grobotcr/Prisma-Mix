import { spawn } from 'node:child_process';
import { createServer } from '../bridge.mjs';

const { server, key } = createServer({ desktopMeasurement: true });
server.on('error', error => console.error(error.message));
server.listen(0, '127.0.0.1', () => {
  const url = 'http://127.0.0.1:' + server.address().port + '/?key=' + key;
  console.log('PRISMA MIX. Mantén abierta esta ventana. Puedes abrir ' + url);
  if (process.platform === 'win32') {
    spawn('rundll32.exe', ['url.dll,FileProtocolHandler', url]).on('error', error => console.error(error.message));
  }
});
