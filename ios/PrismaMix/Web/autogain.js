/* PRISMA MIX · Auto-gain. Listens to each channel's input meter (after the preamp, before the fader)
   and moves the preamp gain so the channel's PEAK does not go above the target (−18 dBFS by default).
   Two ways to use it: "Ajustar una vez" listens for a few seconds and puts each channel's highest peak at the target;
   "Seguimiento" keeps watching: it cuts right away when a peak passes the target and raises slowly
   (at most 1 dB every 4 s) when the peaks stay well below it.
   Gain structure: with "Compensar con el fader" on, every gain change moves the channel fader the opposite
   way, so the level going to the mix stays the same and only the headroom changes.
   Safety in follow mode: a channel moves at most 12 dB from where following started, and a channel whose
   peak does not react to a change (wrong preamp, routed elsewhere) is left alone.
   Channels fed from USB are skipped: their level does not depend on the preamp. */
const AG_SILENCE=-55;        // dBFS: below this the channel counts as silent and is not measured
const AG_MIN_SAMPLES=25;     // readings with signal needed before a channel is changed (~2.5 s)
// samples: dBFS readings (null = silence). Returns {level, peak, count} or null when there is too little signal.
function agMeasure(samples){const live=samples.filter(v=>v!==null&&v!==undefined&&v>AG_SILENCE);if(live.length<AG_MIN_SAMPLES)return null;const power=live.reduce((s,v)=>s+Math.pow(10,v/10),0)/live.length;return{level:10*Math.log10(power),peak:Math.max.apply(null,live),count:live.length}}
// Gain change for one channel, from the highest peak heard. mode 'once': the full correction; 'follow': a full cut
// as soon as a peak passes the target, and a raise of at most 1 dB when peaks stay more than 2 dB below it. Result is rounded to 0.5 dB and kept inside the console's range.
function agPlan(m,gain,target,mode,range){if(!m)return null;let delta=target-m.peak;if(mode==='follow'){if(delta<-.5){}else if(delta>2)delta=Math.min(1,delta);else return null}const next=Math.round(Math.max(range[0],Math.min(range[1],gain+delta))*2)/2;return Math.abs(next-gain)<.5?null:{from:gain,to:next,level:m.level,peak:m.peak}}
function agRange(){return state.model==='WING'?[-3,45.5]:[-12,60]}
function agSettings(){ensureStudio();const s=state.studio;if(!s.autogain)s.autogain={target:-18,follow:false,skip:[]};if(s.autogain.compensate===undefined)s.autogain.compensate=true;return s.autogain}
function agEligible(i){const c=state.channels[i];return c&&c.processing&&c.processing.source!=='USB'&&!agSettings().skip.includes(i)}
let agSamples={},agTimer=null,agLearnUntil=0,agLast=[],agBusy=false,agWindowStart=0,agBase={},agPrev={},agStuck=new Set();
const AG_FOLLOW_SPAN=12;
function agCollect(d){(d.ch||[]).forEach((v,i)=>{(agSamples[i]=agSamples[i]||[]).push(v===undefined?null:v)})}
// Moves the fader by the opposite of the gain change (X32 fader law), so the mix level stays put.
function agCompensate(i,deltaGain){const c=state.channels[i];if(!(c.level>0))return;const next=Math.max(0,Math.min(1,posFromDb(dbFromPos(c.level)-deltaGain)));if(Math.abs(next-c.level)<.001)return;c.level=next;send(`/ch/${pad(i+1)}/mix/fader`,next,'f')}
function agApply(mode){const s=agSettings(),changes=[],range=agRange();state.channels.forEach((c,i)=>{if(!agEligible(i)||(mode==='follow'&&agStuck.has(i)))return;const m=agMeasure(agSamples[i]||[]);if(!m)return;const gain=+c.processing.gain;
  // follow: if the last change did not move the peak, the preamp is not this channel's: stop touching it
  if(mode==='follow'&&agPrev[i]&&Math.abs(agPrev[i].delta)>=1&&Math.abs((m.peak-agPrev[i].peak)-agPrev[i].delta)>Math.abs(agPrev[i].delta)*.7+1.5){agStuck.add(i);delete agPrev[i];return}
  let lim=range;if(mode==='follow'){const base=agBase[i]===undefined?(agBase[i]=gain):agBase[i];lim=[Math.max(range[0],base-AG_FOLLOW_SPAN),Math.min(range[1],base+AG_FOLLOW_SPAN)]}
  const plan=agPlan(m,gain,s.target,mode,lim);if(!plan){if(mode==='follow')delete agPrev[i];return}c.processing.gain=plan.to;if(s.compensate)agCompensate(i,plan.to-plan.from);agPrev[i]={peak:m.peak,delta:plan.to-plan.from};changes.push(Object.assign({i},plan))});agSamples={};if(changes.length)save();return changes}
async function agTick(){if(agBusy)return;if(!online){agStop();return}agBusy=true;try{agCollect(await api('meters'))}catch(e){}agBusy=false;
 const now=Date.now();if(agLearnUntil&&now>=agLearnUntil){agLearnUntil=0;agLast=agApply('once');agReport();if(!agSettings().follow)agStop();agWindowStart=now;return}
 if(!agLearnUntil&&agSettings().follow&&now-agWindowStart>=4000){agWindowStart=now;const ch=agApply('follow');if(ch.length){agLast=ch;agBadge()}}}
function agStart(){if(!agTimer){agSamples={};agBase={};agPrev={};agStuck=new Set();agWindowStart=Date.now();agTimer=setInterval(agTick,100)}agBadge()}
function agStop(){if(agTimer)clearInterval(agTimer);agTimer=null;agLearnUntil=0;agBadge()}
function agLearn(){if(!online){toast('Conecta la consola para usar el auto-gain');return}agSamples={};agLearnUntil=Date.now()+8000;agStart();autoGainDialog()}
function agFollow(on){agSettings().follow=on;save();if(on){if(!online){toast('Conecta la consola para usar el auto-gain');agSettings().follow=false;save();return}agStart()}else if(!agLearnUntil)agStop();autoGainDialog()}
function agBadge(){const b=document.getElementById('agBadge');if(!b)return;const on=!!agTimer;b.classList.toggle('on',on);b.textContent=agLearnUntil?'AUTO-GAIN · ESCUCHANDO':on?'AUTO-GAIN ●':'Auto-gain'}
function agReport(){if($('#modal').hasAttribute('open')&&$('#agResult'))autoGainDialog();else toast(agLast.length?`Auto-gain: ${agLast.length} canal${agLast.length>1?'es':''} ajustado${agLast.length>1?'s':''}`:'Auto-gain: ningún canal necesitó cambio (o no tenía señal)');if(!knobDrag&&!pointer)render()}
function autoGainDialog(){const s=agSettings(),listening=agLearnUntil>Date.now();
 modal(`<h2>Auto-gain</h2><p class="sub">Ajusta la ganancia de entrada para que el <b>pico</b> de cada canal no pase de <b>${s.target} dBFS</b>. Pide a todos que toquen y canten tan fuerte como en el servicio mientras escucha. Los canales por USB no se tocan.</p>
 <div class="btn-row"><button class="on-btn ${s.compensate?'on':''}" onclick="agSettings().compensate=!agSettings().compensate;save();autoGainDialog()">${s.compensate?'● Compensar con el fader':'○ Compensar con el fader'}</button></div><p class="sub">${s.compensate?'Mantiene la mezcla: si sube la ganancia, baja el fader lo mismo (y al revés).':'Solo cambia la ganancia: la mezcla puede sonar más fuerte o más suave.'}</p><div class="card-label">PICO MÁXIMO</div>${seg([[-24,'−24'],[-20,'−20'],[-18,'−18 dBFS'],[-12,'−12']],s.target,"agSettings().target=@;save();autoGainDialog()")}
 <div class="ag-actions"><button class="primary" ${listening||!online?'disabled':''} onclick="agLearn()">${listening?'Escuchando… '+Math.ceil((agLearnUntil-Date.now())/1000)+' s':'Ajustar una vez (8 s)'}</button><button class="on-btn ${s.follow?'on':''}" ${online?'':'disabled'} onclick="agFollow(!agSettings().follow)">${s.follow?'● Seguimiento activo':'○ Seguimiento continuo'}</button></div>
 <p class="sub">Seguimiento: si un pico pasa de ${s.target} dBFS baja la ganancia enseguida; si los picos quedan más de 2 dB abajo, sube como máximo 1 dB cada 4 s. Nunca se aleja más de 12 dB de donde empezó, y si un canal no responde al cambio, lo deja quieto. ${online?'':'<b>Conecta la consola para usarlo.</b>'}</p>
 <div class="card-label">CANALES (toca para excluir)</div><div class="num-grid">${state.channels.map((c,i)=>{const usb=c.processing&&c.processing.source==='USB',skip=s.skip.includes(i);return `<button class="${!usb&&!skip?'on':''}" ${usb?'disabled title="Entra por USB"':''} onclick="agToggle(${i})">${i+1}<small>${usb?'USB':esc(c.name)}</small></button>`}).join('')}</div>
 <div id="agResult">${agStuck.size?`<div class="notice">Sin respuesta al cambio, se dejaron quietos: ${[...agStuck].map(i=>i+1).join(', ')}. Revisa su preamp o su ruteo.</div>`:''}${agLast.length?`<div class="card-label" style="margin-top:12px">ÚLTIMO AJUSTE</div><div class="ag-list">${agLast.map(x=>`<div><b>${x.i+1} · ${esc(state.channels[x.i].name)}</b><span>pico ${x.peak.toFixed(1)} dBFS</span><span>gan. ${x.from.toFixed(1)} → ${x.to.toFixed(1)} dB</span></div>`).join('')}</div>`:''}</div>
 <div class="modal-actions">${s.follow||listening?'<button onclick="agSettings().follow=false;save();agStop();autoGainDialog()">Detener</button>':''}<button onclick="closeModal()">Cerrar</button></div>`);
 if(listening)setTimeout(()=>{if($('#modal').hasAttribute('open')&&$('#agResult'))autoGainDialog()},1000)}
function agToggle(i){const s=agSettings();s.skip=s.skip.includes(i)?s.skip.filter(x=>x!==i):s.skip.concat(i);save();autoGainDialog()}
// Button in the channel overview bar and in Canal → Entrada.
{const baseOverview=overview;overview=function(){return baseOverview()+`<button id="agBadge" class="ag-badge ${agTimer?'on':''}" onclick="autoGainDialog()">${agLearnUntil?'AUTO-GAIN · ESCUCHANDO':agTimer?'AUTO-GAIN ●':'Auto-gain'}</button>`}}
{const baseChannel=channelPage;channelPage=function(){const html=baseChannel();return channelTab==='Entrada'?html.replace('<div class="btn-row">',`<div class="btn-row"><button onclick="autoGainDialog()">Auto-gain…</button>`):html}}
{const baseDisconnect2=disconnect;disconnect=function(){agStop();return baseDisconnect2.apply(this,arguments)}}
// Resume follow mode after a reconnect if it was left on.
{const baseConnect2=connectMixer;connectMixer=async function(){await baseConnect2.apply(this,arguments);if(online&&agSettings().follow)agStart()}}
render();
