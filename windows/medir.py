"""Asistente X-USB. Perfil: salidas USB 1=cajas, 2=sub; entrada 1=ECM8000."""
import json
from pathlib import Path
from tkinter import Tk, messagebox
import numpy as np
from scipy import signal

RATE = 48000
BANDS = [20,25,31.5,40,50,63,80,100,125,160,200,250,315,400,500,630,800,1000,1250,1600,2000,2500,3150,4000,5000,6300,8000,10000,12500,16000,20000]

def stimulus():
    rng = np.random.default_rng(219)
    f = np.fft.rfftfreq(6*RATE,1/RATE)
    noise = np.fft.rfft(rng.normal(size=6*RATE))
    noise *= ((f>=25)&(f<=18000))/np.sqrt(np.maximum(f,1))
    x = np.fft.irfft(noise)
    x[:4800] *= np.linspace(0,1,4800)
    x[-4800:] *= np.linspace(1,0,4800)
    return .06*x/np.max(abs(x))

def measure(x,y):
    if np.max(abs(y)) >= .99: raise ValueError("Entrada saturada. Baja la ganancia del micrófono y repite.")
    if np.std(y)<1e-5: raise ValueError("Señal insuficiente. Revisa el canal del micrófono.")
    corr = signal.correlate(y,x, method="fft")
    lag = np.argmax(abs(corr[len(x)-1:len(x)-1+RATE//3]))
    a=x[RATE:len(x)-RATE]; b=y[RATE+lag:len(x)-RATE+lag]
    options=dict(fs=RATE,nperseg=8192,noverlap=4096)
    f,p=signal.welch(a,**options)
    _,q=signal.welch(b,**options)
    _,cross=signal.csd(a,b,**options)
    h=cross/np.maximum(p,1e-30)*np.exp(-2j*np.pi*f*lag/RATE)
    coherence=abs(cross)**2/np.maximum(p*q,1e-30)
    good=(coherence>=.8)&(p>max(p)*1e-5)
    if np.count_nonzero(good & (f>=40)&(f<=200))<3:
        raise ValueError("Coherencia insuficiente en graves. Revisa ruido de fondo y ruteo.")
    return f,h,coherence,good,lag*1000/RATE,q

def main():
    import sounddevice as sd
    root=Tk(); root.withdraw()
    devices=sd.query_devices()
    options=[i for i,d in enumerate(devices) if any(s in d['name'].lower() for s in ('x-usb','x32')) and d['max_input_channels'] and d['max_output_channels']>=2]
    if not options: raise ValueError("Conecta la X-USB y habilita su entrada y salida estéreo en Windows.")
    idx=options[0]; x=stimulus(); results=[]
    for position in range(1,4):
        if not messagebox.askokcancel("PRISMA · posición "+str(position),
            "Coloca el micrófono en la posición "+str(position)+". Se reproducirán tres pruebas de ruido rosa. Confirma que USB 1 alimenta solo las cajas y USB 2 solo el sub, con sus filtros activos."): return
        takes=[]
        for left,right in [(1,0),(0,1),(1,1)]:
            y=sd.playrec(np.column_stack((x*left,x*right)).astype('float32'),samplerate=RATE,channels=1,device=(idx,idx),blocking=True)
            takes.append(measure(x,y[:,0]))
        a,b,total=takes; f,h,c,g,delay,p=total
        mask=a[3]&b[3]&g&(f>=40)&(f<=200)
        near=mask&(abs(a[1])<2*abs(b[1]))&(abs(b[1])<2*abs(a[1]))
        loss=near&(abs(h)<.71*np.maximum(abs(a[1]),abs(b[1])))
        def spectrum():
            return [float(10*np.log10(max(1e-30,np.sum(p[(f>=hz/2**(1/6))&(f<hz*2**(1/6))])))) for hz in BANDS]
        bands=spectrum()
        Path(f'posicion-{position}.json').write_text(json.dumps(bands))
        results.append(dict(posicion=position,retardo_cajas_ms=a[4],retardo_sub_ms=b[4],
          posible_cancelacion_hz=f[loss].tolist(),solapamiento_fiable_hz=f[near].tolist(),
          fase_relativa_grados=np.angle(a[1][near]*np.conj(b[1][near]),deg=True).tolist(),
          coherencia=c[near].tolist()))
        Path('resultado.json').write_text(json.dumps(results,indent=2))
    persistent=set.intersection(*(set(r['posible_cancelacion_hz']) for r in results))
    messagebox.showinfo("Medición terminada","Cancelación repetida cerca de "+str(round(min(persistent)))+" Hz." if persistent else "Las tres posiciones no muestran una cancelación común con confianza suficiente.")
if __name__=='__main__':
    try: main()
    except Exception as exc: messagebox.showerror("Medición interrumpida",str(exc))
