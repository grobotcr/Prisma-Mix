/* PRISMA MIX · channel presets by instrument. Applying one sets filter, EQ, gate and compressor;
   when the console is connected those values go to the console. */
// b(type,freq,gain,q): one EQ band. Types: LC low cut, LS low shelf, PEQ bell, HS high shelf, HC high cut.
const PT={LC:'Low cut',LS:'Low shelf',PEQ:'Bell',HS:'High shelf',HC:'High cut'};
function cp_(name,cat,desc,o){return{name,cat,desc,hpf:o.hpf,eq:o.eq.map(([t,f,g,q])=>({type:PT[t],f,g,q})),comp:o.comp,gate:o.gate||null}}
// comp: [threshold dB, ratio, attack ms, release ms, makeup dB]   gate: [threshold dB, range dB, attack, hold, release]
const CHANNEL_PRESETS=[
 cp_('Voz principal masculina','Voces','Cuerpo en graves medios, sin barro, presencia clara.',{hpf:90,eq:[['LS',150,-1,.7],['PEQ',300,-2.5,1.4],['PEQ',3200,3,1.2],['HS',10000,2,.7]],comp:[-20,3,8,120,3]}),
 cp_('Voz principal femenina','Voces','Limpia, brillante y sin dureza en 2–4 kHz.',{hpf:120,eq:[['LS',200,-1.5,.7],['PEQ',450,-2,1.3],['PEQ',2500,-1.5,2],['HS',11000,3,.7]],comp:[-20,3,6,110,3]}),
 cp_('Voz de alabanza','Voces','Cálida y cercana, ideal para guiar a la congregación.',{hpf:100,eq:[['LS',180,1,.7],['PEQ',350,-2,1.5],['PEQ',3000,2.5,1.1],['HS',9000,1.5,.7]],comp:[-22,3,10,150,4]}),
 cp_('Coros','Voces','Más atrás y suaves para que no compitan con la voz principal.',{hpf:150,eq:[['LS',220,-3,.7],['PEQ',500,-2,1.2],['PEQ',2800,-1,1.4],['HS',10000,2,.7]],comp:[-24,4,10,150,3]}),
 cp_('Voz hablada · predicador','Voces','Inteligible, sin graves de proximidad ni sibilancia.',{hpf:110,eq:[['LS',160,-3,.7],['PEQ',400,-2,1.2],['PEQ',2200,2.5,1],['HS',8000,-1,.7]],comp:[-24,4,5,200,5],gate:[-55,15,2,100,250]}),
 cp_('Micrófono de diadema','Voces','Recorta graves y ruido de roce típicos de diadema.',{hpf:140,eq:[['LS',200,-3,.7],['PEQ',700,-1.5,1.4],['PEQ',3500,2,1.2],['HS',9000,1,.7]],comp:[-26,3,6,180,4],gate:[-58,12,2,80,250]}),
 cp_('Voz potente / rock','Voces','Firme y adelante en la mezcla.',{hpf:100,eq:[['LS',200,-1,.7],['PEQ',500,-2,1],['PEQ',2000,3,1.2],['HS',8000,2.5,.7]],comp:[-18,5,4,80,5]}),
 cp_('Voz suave / balada','Voces','Aire y cercanía con compresión ligera.',{hpf:90,eq:[['LS',150,1,.7],['PEQ',300,-1.5,1.4],['PEQ',4500,1.5,1.4],['HS',12000,3,.7]],comp:[-22,2,15,180,2]}),
 cp_('Rap / voz rítmica','Voces','Ataque claro y constante.',{hpf:100,eq:[['LS',140,-1,.7],['PEQ',350,-2,1.5],['PEQ',2500,3,1.4],['HS',9000,1.5,.7]],comp:[-20,6,3,60,5]}),
 cp_('Bombo (kick)','Batería','Golpe en 60 Hz, sin cartón en 350 Hz, ataque arriba.',{hpf:35,eq:[['LS',60,4,.9],['PEQ',350,-5,1.5],['PEQ',3500,4,1.6],['HC',12000,0,.7]],comp:[-16,4,10,90,2],gate:[-45,30,1,40,120]}),
 cp_('Bombo · micro adentro','Batería','Más clic y menos resonancia del parche.',{hpf:40,eq:[['PEQ',55,3,1.2],['PEQ',400,-6,1.8],['PEQ',4500,5,1.4],['HC',13000,0,.7]],comp:[-14,4,8,80,2],gate:[-40,35,1,30,100]}),
 cp_('Caja arriba (snare)','Batería','Cuerpo en 200 Hz, quita el pitido, chasquido claro.',{hpf:90,eq:[['PEQ',200,2,1.2],['PEQ',900,-3,2],['PEQ',5000,3,1.4],['HS',10000,1,.7]],comp:[-18,4,5,90,2],gate:[-40,20,1,60,150]}),
 cp_('Caja abajo','Batería','Solo la bordonera: sin graves.',{hpf:180,eq:[['LS',250,-4,.7],['PEQ',700,-2,1.4],['PEQ',6000,3,1.2],['HS',11000,1,.7]],comp:[-20,3,5,100,0],gate:[-42,25,1,50,140]}),
 cp_('Hi-hat','Batería','Brillo sin dureza; fuera graves de la caja.',{hpf:300,eq:[['LS',500,-3,.7],['PEQ',1200,-2,1.4],['PEQ',7000,1.5,1.2],['HS',12000,2,.7]],comp:[-22,2,10,120,0]}),
 cp_('Tom alto','Batería','Ataque y cuerpo, sin resonancia larga.',{hpf:70,eq:[['PEQ',120,3,1.2],['PEQ',500,-4,1.6],['PEQ',4000,3,1.4],['HC',12000,0,.7]],comp:[-18,4,5,120,2],gate:[-40,30,1,80,200]}),
 cp_('Tom de piso (floor)','Batería','Peso grave y ataque.',{hpf:50,eq:[['PEQ',90,3,1.2],['PEQ',400,-4,1.6],['PEQ',3500,3,1.4],['HC',12000,0,.7]],comp:[-18,4,5,140,2],gate:[-40,30,1,90,250]}),
 cp_('Overheads','Batería','Platos abiertos; los graves los dan bombo y toms.',{hpf:150,eq:[['LS',250,-2,.7],['PEQ',600,-2,1.2],['PEQ',4000,-1,1.4],['HS',11000,2.5,.7]],comp:[-22,2,20,150,1]}),
 cp_('Room / ambiente de batería','Batería','Ambiente comprimido para dar tamaño.',{hpf:80,eq:[['LS',150,-1,.7],['PEQ',400,-3,1.2],['PEQ',3000,1,1.4],['HS',10000,1,.7]],comp:[-26,6,15,200,4]}),
 cp_('Cajón / percusión','Batería','Grave redondo y golpe de dedos.',{hpf:50,eq:[['PEQ',90,3,1.2],['PEQ',350,-3,1.5],['PEQ',3500,3,1.4],['HS',10000,1,.7]],comp:[-18,3,8,120,2]}),
 cp_('Congas / bongós','Batería','Cuerpo y slap.',{hpf:90,eq:[['PEQ',200,2,1.2],['PEQ',600,-2,1.4],['PEQ',5000,2.5,1.4],['HS',11000,1,.7]],comp:[-20,3,8,120,1]}),
 cp_('Bajo DI','Bajo','Graves firmes y definición en 800 Hz.',{hpf:35,eq:[['LS',80,2,.7],['PEQ',250,-3,1.4],['PEQ',800,2,1.2],['HC',8000,0,.7]],comp:[-20,4,15,150,3]}),
 cp_('Bajo con amplificador','Bajo','Tono de ampli con control del retumbe.',{hpf:40,eq:[['PEQ',70,2,1],['PEQ',200,-3,1.4],['PEQ',1200,2,1.4],['HC',6000,0,.7]],comp:[-18,4,20,160,2]}),
 cp_('Bajo slap / pick','Bajo','Ataque brillante y graves controlados.',{hpf:40,eq:[['LS',90,1,.7],['PEQ',300,-3,1.4],['PEQ',2500,3,1.4],['HS',6000,2,.7]],comp:[-16,5,5,90,3]}),
 cp_('Guitarra eléctrica limpia','Guitarras','Transparente y brillante.',{hpf:100,eq:[['LS',200,-1,.7],['PEQ',500,-2,1.2],['PEQ',3000,2,1.2],['HC',12000,0,.7]],comp:[-22,2,15,150,1]}),
 cp_('Guitarra crunch','Guitarras','Medios con cuerpo sin chocar con la voz.',{hpf:100,eq:[['LS',150,-2,.7],['PEQ',400,-1,1.2],['PEQ',2500,-1.5,1.5],['HC',10000,0,.7]],comp:[-22,2,20,150,0]}),
 cp_('Guitarra distorsionada','Guitarras','Pared de guitarra con hueco para la voz.',{hpf:90,eq:[['LS',120,-2,.7],['PEQ',250,-1.5,1.2],['PEQ',3000,-2,1.6],['HC',9000,0,.7]],comp:[-24,2,25,150,0]}),
 cp_('Guitarra acústica (línea)','Guitarras','Quita el pico piezo y agrega aire.',{hpf:90,eq:[['LS',150,-2,.7],['PEQ',1200,-3,2],['PEQ',3500,1,1.4],['HS',11000,3,.7]],comp:[-20,3,10,120,2]}),
 cp_('Guitarra acústica (micro)','Guitarras','Natural, sin retumbe de la boca de la caja.',{hpf:100,eq:[['PEQ',200,-2.5,1.4],['PEQ',800,-1,1.4],['PEQ',5000,2,1.2],['HS',12000,2,.7]],comp:[-22,2.5,10,150,1]}),
 cp_('Ukelele / requinto','Guitarras','Brillo y definición.',{hpf:150,eq:[['LS',250,-2,.7],['PEQ',1000,-1.5,1.4],['PEQ',4000,2,1.2],['HS',11000,2,.7]],comp:[-20,3,10,120,1]}),
 cp_('Piano acústico','Teclados','Abierto y equilibrado.',{hpf:50,eq:[['LS',120,0,.7],['PEQ',350,-2,1.2],['PEQ',2500,1.5,1.2],['HS',10000,2,.7]],comp:[-22,2,20,200,1]}),
 cp_('Piano digital','Teclados','Menos graves para dejar lugar al bajo.',{hpf:70,eq:[['LS',150,-2,.7],['PEQ',400,-1.5,1.2],['PEQ',3000,1.5,1.2],['HS',10000,1.5,.7]],comp:[-22,2,20,200,1]}),
 cp_('Órgano','Teclados','Cuerpo sin enmascarar voces.',{hpf:60,eq:[['LS',100,1,.7],['PEQ',600,-2,1.2],['PEQ',2500,-1,1.4],['HC',10000,0,.7]],comp:[-24,2,25,250,0]}),
 cp_('Synth pad','Teclados','Fondo amplio que no tapa nada.',{hpf:120,eq:[['LS',200,-2,.7],['PEQ',500,-2,1],['PEQ',2500,-1.5,1.2],['HS',10000,1,.7]],comp:[-24,2,30,300,0]}),
 cp_('Rhodes / piano eléctrico','Teclados','Calidez en medios.',{hpf:70,eq:[['LS',150,0,.7],['PEQ',350,-1,1.2],['PEQ',1500,1,1.2],['HS',8000,1,.7]],comp:[-22,2.5,15,180,1]}),
 cp_('Saxofón','Vientos y cuerdas','Cuerpo y borde sin estridencia.',{hpf:100,eq:[['LS',180,-1,.7],['PEQ',400,-2,1.4],['PEQ',2500,-1.5,2],['HS',8000,1.5,.7]],comp:[-22,3,10,150,2]}),
 cp_('Trompeta','Vientos y cuerdas','Brillo controlado.',{hpf:150,eq:[['LS',250,-2,.7],['PEQ',1000,1,1.2],['PEQ',3500,-2,2],['HS',9000,1,.7]],comp:[-20,3,8,120,1]}),
 cp_('Trombón','Vientos y cuerdas','Redondo y presente.',{hpf:80,eq:[['LS',150,1,.7],['PEQ',500,-1.5,1.2],['PEQ',2000,1.5,1.4],['HS',8000,0,.7]],comp:[-22,3,10,150,1]}),
 cp_('Flauta','Vientos y cuerdas','Aire sin silbido.',{hpf:200,eq:[['LS',300,-1,.7],['PEQ',800,1,1.2],['PEQ',5000,-1,2],['HS',11000,2,.7]],comp:[-24,2,10,150,1]}),
 cp_('Violín','Vientos y cuerdas','Dulce, sin aspereza del arco.',{hpf:180,eq:[['LS',300,-1,.7],['PEQ',1000,-1,1.4],['PEQ',3000,-2,2],['HS',10000,2,.7]],comp:[-22,2,15,150,1]}),
 cp_('Cello / contrabajo','Vientos y cuerdas','Graves con definición.',{hpf:50,eq:[['LS',100,1,.7],['PEQ',250,-2,1.2],['PEQ',1500,1.5,1.2],['HS',8000,0,.7]],comp:[-22,2.5,15,180,1]}),
 cp_('Pistas / secuencias','Otros','Pistas estéreo sin chocar con la banda en vivo.',{hpf:30,eq:[['LS',100,-1,.7],['PEQ',400,-1,1],['PEQ',2500,-1,1.2],['HS',10000,0,.7]],comp:[-14,2,20,200,0]}),
 cp_('Video / computadora','Otros','Audio de videos y anuncios, nivel parejo.',{hpf:60,eq:[['LS',100,-1,.7],['PEQ',400,-1,1.2],['PEQ',2500,1.5,1.2],['HS',10000,0,.7]],comp:[-24,4,10,200,4]}),
 cp_('Micrófono de ambiente / congregación','Otros','Capta el canto de la gente para grabación.',{hpf:120,eq:[['LS',200,-3,.7],['PEQ',500,-2,1],['PEQ',3000,1,1.2],['HS',10000,2,.7]],comp:[-26,3,20,250,3]}),
 cp_('Plano (sin procesamiento)','Otros','Todo a cero para empezar desde cero.',{hpf:80,eq:[['LS',80,0,.7],['PEQ',400,0,1],['PEQ',2500,0,1],['HS',10000,0,.7]],comp:null})
];
const PRESET_CATS=['Todos','Voces','Batería','Bajo','Guitarras','Teclados','Vientos y cuerdas','Otros','Efectos'];
let presetTarget=null;
presets=function(){const cats=PRESET_CATS,fxList=library.filter(p=>p.fx);if(!cats.includes(presetFilter))presetFilter='Todos';const items=presetFilter==='Efectos'?[]:CHANNEL_PRESETS.filter(p=>presetFilter==='Todos'||p.cat===presetFilter);
 return `<div class="tabs studio-tabs">${cats.map(f=>`<button class="${presetFilter===f?'active':''}" onclick="presetFilter='${f}';render()">${f}</button>`).join('')}</div><p class="sub">Elige un preset y luego los canales. Ajusta filtro, EQ, compresor y, en batería y voz hablada, el gate. ${online?'Se aplica directo en la consola.':'En modo demo queda en la app.'}</p><div class="preset-grid">${items.map(p=>{const i=CHANNEL_PRESETS.indexOf(p);return `<button class="preset-item" onclick="presetPick(${i})"><span class="tag">${p.cat}</span><b>${esc(p.name)}</b><small>${esc(p.desc)}</small></button>`}).join('')}${presetFilter==='Efectos'||presetFilter==='Todos'?fxList.map(p=>`<button class="preset-item" onclick="presetDialog(${library.indexOf(p)})"><span class="tag">Efecto</span><b>${esc(p.name)}</b><small>${esc(p.desc)}</small></button>`).join(''):''}</div>`};
function presetPick(i){const p=CHANNEL_PRESETS[i];presetTarget=new Set([selected]);modal(`<h2>${esc(p.name)}</h2><p class="sub">${esc(p.desc)}</p><div class="card-label">APLICAR A LOS CANALES</div><div class="num-grid" id="presetTargets">${state.channels.map((c,j)=>`<button class="${j===selected?'on':''}" onclick="presetTarget.has(${j})?presetTarget.delete(${j}):presetTarget.add(${j});this.classList.toggle('on')" title="${esc(c.name)}">${j+1}<small>${esc(c.name)}</small></button>`).join('')}</div><div class="modal-actions">${closeButton}<button class="primary" onclick="applyChannelPreset(${i})">Aplicar</button></div>`)}
function applyChannelPreset(i){const pr=CHANNEL_PRESETS[i];[...presetTarget].forEach(j=>{const c=state.channels[j],p=c.processing;c.preset=pr.name;p.hpfOn=true;p.hpf=pr.hpf;p.eqOn=true;pr.eq.forEach((b,k)=>{p.eqType[k]=b.type;p.eqFreq[k]=b.f;p.eqQ[k]=b.q;c.eq[k]=b.g});if(pr.comp){const [t,r,a,rel,mk]=pr.comp;Object.assign(p,{compOn:true,compMode:'Compressor',compThreshold:t,ratio:r,attack:a,release:rel,makeup:mk,knee:2})}else p.compOn=false;if(pr.gate){const [t,rg,a,h,rel]=pr.gate;Object.assign(p,{gateOn:true,gateMode:'Gate',gateThreshold:t,gateRange:rg,gateAttack:a,gateHold:h,gateRelease:rel})}else p.gateOn=false});save();closeModal();render();toast(`${pr.name} aplicado a ${presetTarget.size} canal${presetTarget.size>1?'es':''}`)}
render();
