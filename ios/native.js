/* Bundled app only: no HTTP bridge or external server. */
(function(){
  var requests={},sequence=0;
  window.prismaReply=function(reply){var req=requests[reply.id];if(!req)return;clearTimeout(req.timer);delete requests[reply.id];if(reply.error)req.reject(Error(reply.error));else req.resolve(reply.value)};
  api=function(action,data){return new Promise(function(resolve,reject){var id=++sequence;requests[id]={resolve:resolve,reject:reject,timer:setTimeout(function(){delete requests[id];reject(Error('La app no respondió; vuelve a conectar'))},22000)};window.webkit.messageHandlers.prisma.postMessage({id:id,action:action,data:data||{}})})};
  bridge=true;
  connectionDialog=function(){modal('<h2>Conexión Wi-Fi directa</h2><p class="sub">Versión nativa experimental. Conecta este iPad y la consola al mismo router. La X32 Rack y la WING Rack se conectan al router mediante Ethernet.</p><div class="notice">Control directo desde el iPad, sin computadora: mezcla, canal completo, efectos, salidas, escenas de la consola y RTA en X32 y XR18. Versión nativa sin firmar: pruébala antes de usarla en un servicio.</div><div class="formgrid"><div class="field"><label for="model">Consola</label><select id="model">'+Object.keys(MODELS).map(function(m){return '<option value="'+m+'"'+(state.model===m?' selected':'')+'>'+MODELS[m].option+'</option>'}).join('')+'</select></div><div class="field"><label for="ip">IP de la consola</label><input id="ip" placeholder="192.168.1.100" inputmode="decimal"></div></div><p class="sub">Primero se lee la consola. No se envía el estado del demo.</p><div class="modal-actions">'+closeButton+'<button class="primary" id="link" onclick="connectMixer()">Conectar por Wi-Fi</button></div>'+(online?'<button onclick="disconnect();closeModal();render()">Desconectar</button>':''))};
  $('#connectBtn').onclick=connectionDialog;
  // iOS 12 does not implement Pointer Events. Avoid redraw while dragging.
  document.addEventListener('touchstart',function(){pointer=true},{passive:true});
  document.addEventListener('touchend',function(){pointer=false},{passive:true});
  document.addEventListener('touchcancel',function(){pointer=false},{passive:true});
})();
