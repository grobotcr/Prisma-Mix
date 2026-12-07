// PRISMA Bridge: HTTP on a trusted LAN <-> OSC/UDP. No external dependencies.
import {spawn} from 'node:child_process';
import http from 'node:http';
import dgram from 'node:dgram';
import {randomBytes,timingSafeEqual} from 'node:crypto';
import {readFile} from 'node:fs/promises';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';
const here=path.dirname(fileURLToPath(import.meta.url));
const delay=ms=>new Promise(r=>setTimeout(r,ms));
const pad=n=>String(n).padStart(2,'0');
function oscString(s){const b=Buffer.from(s+'\0');return Buffer.concat([b,Buffer.alloc((4-b.length%4)%4)])}
export function encode(address,value,type){if(value===undefined)return oscString(address);const b=Buffer.alloc(4);if(type==='i')b.writeInt32BE(value);else b.writeFloatBE(value);return Buffer.concat([oscString(address),oscString(','+type),b])}
export function decode(b){let offset=0;function str(){const end=b.indexOf(0,offset);if(end<0)throw Error('OSC string');const s=b.toString('utf8',offset,end);offset=Math.ceil((end+1)/4)*4;return s}const address=str();if(offset>=b.length)return{address};const types=str();if(types===',f'&&offset+4<=b.length)return{address,value:b.readFloatBE(offset),type:'f'};if(types===',i'&&offset+4<=b.length)return{address,value:b.readInt32BE(offset),type:'i'};return{address}}
export function paths(model){const map=new Map(),channels=model==='X32'?32:16,buses=model==='X32'?16:6;for(let i=1;i<=channels;i++){const p=`/ch/${pad(i)}/mix`;map.set(p+'/fader','f');map.set(p+'/on','i');map.set(p+'/pan','f');for(let j=1;j<=buses;j++)map.set(p+'/'+pad(j)+'/level','f')}for(let j=1;j<=buses;j++){const p=`/bus/${model==='X32'?pad(j):j}/mix`;map.set(p+'/fader','f');map.set(p+'/on','i')}const main=model==='X32'?'/main/st/mix':'/lr/mix';map.set(main+'/fader','f');map.set(main+'/on','i');return map}
export function privateIP(ip){const a=ip.split('.');if(a.length!==4||a.some(x=>!/^\d{1,3}$/.test(x)||+x>255))return false;return +a[3]!==0&&+a[3]!==255&&(+a[0]===10||(+a[0]===192&&+a[1]===168)||(+a[0]===172&&+a[1]>=16&&+a[1]<=31))}
export class MixerBridge{
 constructor({allowLoopback=false}={}){this.allowLoopback=allowLoopback;this.generation=0;this.values={};this.active=false;this.ready=false;this.busy=false}
 stop(){this.generation++;this.active=false;this.ready=false;clearInterval(this.heartbeat);if(this.socket){try{this.socket.close()}catch{}}this.socket=null}
 async connect(model,ip){if(this.busy)throw Error('Conexión en curso');if(!['X32','XR18'].includes(model)||(!privateIP(ip)&&!(this.allowLoopback&&ip==='127.0.0.1')))throw Error('Selecciona un modelo y una IPv4 privada válida');this.busy=true;this.stop();const generation=this.generation;this.model=model;this.ip=ip;this.port=model==='X32'?10023:10024;this.allowed=paths(model);this.values={};this.lastSeen=0;const socket=this.socket=dgram.createSocket('udp4');
 try{socket.on('error',()=>{this.ready=false});socket.on('message',(packet,peer)=>{if(peer.address!==ip||peer.port!==this.port)return;try{const d=decode(packet);if(this.allowed.get(d.address)===d.type&&Number.isFinite(d.value)&&d.value>=0&&d.value<=1){this.values[d.address]=d.value;this.lastSeen=Date.now()}}catch{}});await new Promise(r=>socket.bind(0,r));this.active=true;
 for(let attempt=0;attempt<3;attempt++){for(const p of this.allowed.keys()){if(generation!==this.generation)throw Error('Conexión cancelada');if(!(p in this.values)){this.query(p);await delay(5)}}if(Object.keys(this.values).length===this.allowed.size)break;await delay(300)}
 if(Object.keys(this.values).length!==this.allowed.size)throw Error(`No se recibió el estado completo (${Object.keys(this.values).length}/${this.allowed.size}). Revisa modelo, IP y red.`);
 this.ready=true;this.query('/xremote');this.heartbeat=setInterval(()=>{if(!this.active)return;this.query('/xremote');this.query(model==='X32'?'/main/st/mix/fader':'/lr/mix/fader')},2000);return this.snapshot();
 }catch(e){this.stop();throw e}finally{this.busy=false}}
 query(p){if(this.socket&&this.active)this.socket.send(encode(p),this.port,this.ip,()=>{})}
 snapshot(){return{connected:this.ready&&Date.now()-this.lastSeen<6000,model:this.model,values:this.values}}
 set(batch){if(!this.snapshot().connected)throw Error('La consola no responde; reconecta antes de continuar');if(!Array.isArray(batch)||batch.length>64)throw Error('Lote inválido');for(const x of batch)if(this.allowed.get(x.path)!==x.type||!Number.isFinite(x.value)||x.value<0||x.value>1||(x.type==='i'&&!Number.isInteger(x.value)))throw Error('Parámetro inválido');for(const x of batch){this.socket.send(encode(x.path,x.value,x.type),this.port,this.ip,()=>{});this.query(x.path)}return{sent:batch.length}}
}
export function createServer({key=randomBytes(24).toString('hex'),mixer=new MixerBridge(),root=path.join(here,'dist'),desktopMeasurement=false,measurementExecutable=null}={}){
let measuring=false;
const server=http.createServer(async(req,res)=>{res.setHeader('Cache-Control','no-store');res.setHeader('Referrer-Policy','no-referrer');res.setHeader('X-Content-Type-Options','nosniff');const json=(status,data)=>{res.writeHead(status,{'Content-Type':'application/json'});res.end(JSON.stringify(data))};let pathname;try{pathname=new URL(req.url,'http://localhost').pathname}catch{return json(400,{error:'URL inválida'})}
 if(pathname.startsWith('/api/')){const k=Buffer.from(req.headers['x-prisma-key']||'');const expected=Buffer.from(key);if(k.length!==expected.length||!timingSafeEqual(k,expected))return json(401,{error:'Clave inválida: abre la URL con clave de la terminal'});if(req.headers.origin&&req.headers.origin!==`http://${req.headers.host}`)return json(403,{error:'Origen no permitido'});
 try{let body={};if(req.method==='POST'){if(!String(req.headers['content-type']).startsWith('application/json'))return json(415,{error:'JSON requerido'});let data='';for await(const chunk of req){data+=chunk;if(data.length>20000)throw Error('Solicitud demasiado grande')}body=JSON.parse(data||'{}')}
 if(pathname==='/api/measurement' && req.method==='POST' && desktopMeasurement && process.platform==='win32' && req.socket.remoteAddress==='127.0.0.1'){
 if(measuring)return json(409,{error:'El asistente ya está abierto'});
 measuring=true;
 const position=body.position;
 if(![1,2,3].includes(position)){measuring=false;return json(400,{error:'Posición inválida'})}
 const child=spawn(measurementExecutable || path.join(here,'windows','.venv','Scripts','python.exe'),measurementExecutable ? [String(position)] : ['-X','utf8',path.join(here,'windows','medir.py'),String(position)],{windowsHide:true});
 let output='',errors='',failed=false;
 child.stdout.on('data',chunk=>output+=chunk);child.stderr.on('data',chunk=>errors+=chunk);
 child.once('error',()=>{failed=true;measuring=false;json(500,{error:'Instala el motor con windows/Preparar-medicion.cmd'})});
 child.once('close',code=>{measuring=false;if(failed)return;try{if(code!==0)throw Error(errors.trim().split('\n').pop()||'Captura interrumpida');json(200,JSON.parse(output))}catch(e){json(400,{error:e.message})}});
 return;
 }
 if(pathname==='/api/health'&&req.method==='GET')return json(200,{ok:true,version:'0.1',desktopMeasurement:desktopMeasurement && process.platform==='win32'});if(pathname==='/api/state'&&req.method==='GET')return json(200,mixer.snapshot());if(pathname==='/api/connect'&&req.method==='POST')return json(200,await mixer.connect(body.model,body.ip));if(pathname==='/api/set'&&req.method==='POST')return json(200,mixer.set(body.batch));if(pathname==='/api/disconnect'&&req.method==='POST'){mixer.stop();return json(200,{ok:true})}return json(404,{error:'Ruta no encontrada'})}catch(e){return json(400,{error:e.message})}}
 if(req.method!=='GET')return json(405,{error:'Método no permitido'});const files={'/':'index.html','/index.html':'index.html','/app.js':'app.js','/studio.js':'studio.js','/autoeq.js':'autoeq.js','/graphs.js':'graphs.js','/compat.js':'compat.js','/style.css':'style.css','/LEEME.txt':'LEEME.txt','/prisma-local.zip':'prisma-local.zip'};const file=files[pathname];if(!file)return json(404,{error:'No encontrado'});try{const data=await readFile(path.join(root,file));res.writeHead(200,{'Content-Type':file.endsWith('.html')?'text/html; charset=utf-8':file.endsWith('.js')?'application/javascript':file.endsWith('.css')?'text/css':file.endsWith('.zip')?'application/zip':'text/plain; charset=utf-8'});res.end(data)}catch{return json(404,{error:'Archivo no encontrado'})}});server.on('close',()=>mixer.stop());return{server,key,mixer}}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){const {server,key}=createServer();const port=Number(process.env.PRISMA_PORT||8787);server.listen(port,'0.0.0.0',()=>{console.log('\nPRISMA MIX · Puente local experimental\nMantén esta terminal abierta. Comparte la URL solo con tus operadores.\n');console.log(`Este equipo: http://localhost:${port}/?key=${key}`);for(const list of Object.values(os.networkInterfaces()))for(const net of list||[])if(net.family==='IPv4'&&!net.internal)console.log(`Wi-Fi / LAN: http://${net.address}:${port}/?key=${key}`);console.log('\nNo abras este puerto a Internet. Ctrl+C para detener.\n')});server.on('error',e=>{console.error(e.message);process.exitCode=1})}
