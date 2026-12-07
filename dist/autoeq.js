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
