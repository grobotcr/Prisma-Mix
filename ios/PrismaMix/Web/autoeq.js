function openAutoEQ(){
 modal('<h2>Auto EQ · GEQ 31 bandas</h2><p>Importa los archivos posicion-*.json del asistente de Windows. La propuesta es relativa al GEQ actual.</p><input type="file" multiple accept=".json" onchange="calculateAutoEQ(this.files)"><div id="eqReview"></div>'+closeButton)
}
async function calculateAutoEQ(files){
 try{
 const rows=[];
 for(const file of Array.from(files)){
 const values=JSON.parse(await new Promise((ok,fail)=>{const reader=new FileReader();reader.onload=()=>ok(reader.result);reader.onerror=fail;reader.readAsText(file)}));
 if(!Array.isArray(values)||values.length!==31||!values.every(Number.isFinite))throw Error('Se requieren 31 niveles en dB por posición.');
 const mid=values.slice(12,21).sort((a,b)=>a-b)[4];rows.push(values.map(n=>n-mid));
 }
 if(!rows.length)return;
 const bands=[20,25,31.5,40,50,63,80,100,125,160,200,250,315,400,500,630,800,1000,1250,1600,2000,2500,3150,4000,5000,6300,8000,10000,12500,16000,20000];
 const proposal=bands.map((f,i)=>{const v=rows.map(r=>r[i]).sort((a,b)=>a-b);return f<32||f>16000||v[0]<-10||v[v.length-1]-v[0]>6?0:Math.round(Math.max(-6,Math.min(3,-v[Math.floor(v.length/2)]))*2)/2});
 document.querySelector('#eqReview').innerHTML=bands.map((f,i)=>'<label>'+f+' Hz <input class="geqdelta" type="number" min="-6" max="3" step=".5" value="'+proposal[i]+'"> dB</label>').join(' ')+'<button onclick="saveAutoEQ()">Guardar propuesta local</button>';
 }catch(e){toast(e.message)}
}
function saveAutoEQ(){state.studio.geqProposal=Array.from(document.querySelectorAll('.geqdelta'),el=>Math.max(-6,Math.min(3,Number(el.value)||0)));save();toast('Propuesta guardada')}

if (location.hostname === '127.0.0.1' && token) {
  api('health').then(info => {
    if (!info.desktopMeasurement) return;
    const button = document.createElement('button');
    button.textContent = 'Medición del sistema';
    button.onclick = showMeasurement;
    document.querySelector('header .header-right').appendChild(button);
  }).catch(() => {});
}

let measurements=[], capturing=false;
function showMeasurement(){
 const n=measurements.length;
 if(document.querySelector('#modal').hasAttribute('open'))closeModal();
 modal('<h2>Medición del sistema</h2><p>X-USB · 48 kHz. Retorno USB 1 a cajas, retorno 2 a sub y micrófono en entrada USB 1.</p><p id="measurementStatus"></p><div id="measureActions"></div>'+closeButton);
 const status=document.querySelector('#measurementStatus'), actions=document.querySelector('#measureActions');
 if(capturing){status.textContent='Capturando cajas, sub y conjunto…';return}
 status.textContent=measurements.map(r=>'Posición '+r.posicion+' · cajas '+r.retardo_cajas_ms.toFixed(1)+' ms · sub '+r.retardo_sub_ms.toFixed(1)+' ms').join(' | ');
 if(n===3){
 const repeated=measurements[0].posible_cancelacion_hz.filter(f=>measurements.every(r=>r.posible_cancelacion_hz.includes(f)));
 status.textContent+= repeated.length?' · Posible cancelación repetida cerca de '+Math.round(repeated[0])+' Hz.':' · Sin cancelación común detectable en las tres posiciones.';
 }
 const details=document.createElement('details');const title=document.createElement('summary');title.textContent='Fase y coherencia en la zona de cruce';details.appendChild(title);
 measurements.forEach(r=>{const text=document.createElement('pre');text.textContent='Posición '+r.posicion+'\n'+r.solapamiento_fiable_hz.map((f,i)=>Math.round(f)+' Hz · '+Math.round(r.fase_relativa_grados[i])+'° · '+Math.round(r.coherencia[i]*100)+' %').join('\n');details.appendChild(text)});if(n)actions.appendChild(details);
 const btn=document.createElement('button');actions.appendChild(btn);
 btn.textContent=n===3?'Nueva serie':'Micrófono en posición '+(n+1)+' · iniciar ruido de prueba';
 btn.onclick=async()=>{
 if(n===3){measurements=[];showMeasurement();return}
 if(capturing)return;capturing=true;btn.disabled=true;status.textContent='Capturando cajas, sub y conjunto…';
 try{measurements.push(await api('measurement',{position:n+1}))}catch(e){toast(e.message)}finally{capturing=false;if(document.querySelector('#modal').hasAttribute('open')&&document.querySelector('#measurementStatus'))showMeasurement()}
 };
}
