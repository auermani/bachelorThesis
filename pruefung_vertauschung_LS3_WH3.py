# Prueft, ob die Quellen von Setup 3 und 5 vertauscht waren (LS3 <-> WH3).
# Aus den Rohaufnahmen (raw_for_IEM.zip) wird pro NTi-Mikro die Ankunftszeit des
# Direktschalls bestimmt (Entfaltung mit sweep_4s.wav), mit Setup 1 und 2 (bekannte
# Positionen) die Systemlatenz geeicht und daraus der Abstand Quelle-Mikro berechnet.
# Ausfuehren im Ordner BA:  python3 auswertung_nachhallzeit/pruefung_vertauschung_LS3_WH3.py

import zipfile,io,struct,numpy as np
z=zipfile.ZipFile('REITERKASERNE_2026-11-04_raw_for_IEM.zip')
P='REITERKASERNE_2026-11-04_raw_for_IEM/reaper_session/Media/'
def rd(name):
    b=z.read(P+name); i=12; fmt=None
    while i<len(b):
        cid=b[i:i+4]; sz=int.from_bytes(b[i+4:i+8],'little'); d=b[i+8:i+8+sz]
        if cid==b'fmt ': tag,ch,fs,_,ba,bits=struct.unpack('<HHIIHH',d[:16]); fmt=(tag,ch,fs,bits)
        if cid==b'data': data=d; break
        i+=8+sz+(sz&1)
    tag,ch,fs,bits=fmt
    if bits==24:
        a=np.frombuffer(data,dtype=np.uint8).reshape(-1,3).astype(np.int32)
        x=(a[:,0]|(a[:,1]<<8)|(a[:,2]<<16)); x=np.where(x>=2**23,x-2**24,x).astype(float)/2**23
    elif tag==3: x=np.frombuffer(data,dtype='<f8' if bits==64 else '<f4').astype(float)
    else: x=np.frombuffer(data,dtype='<i2').astype(float)/32768
    return x.reshape(-1,ch)[:,0],fs
s,fs=rd('sweep_4s.wav'); print('sweep',len(s),fs,np.isnan(s).sum(),np.abs(s).max())
pos={'LS1':(4.34,1.0,1.5),'LS2':(0.49,4.12,1.5),'LS3':(4.54,5.82,1.5),'WH1':(4.64,5.81,1.5),'WH3':(4.15,5.32,1.5)}
mic={'M1':(3.34,2.5,1.2),'M2':(3.54,5.12,1.2),'M3':(1.09,2.7,1.2),'M4':(1.14,5.27,1.2)}
def dist(a,b): return np.sqrt(sum((p-q)**2 for p,q in zip(pos[a],mic[b])))
takes=[('1','LS1','1203-02'),('2','LS2','1200-02'),('3','LS3','1201-01'),('3','LS3','1159'),('4','WH1','1440-01'),('5','WH3','1442-01')]
c=343.2
res={}
for st,src,tk in takes:
    row=[]
    for k,m in enumerate(['M1','M2','M3','M4']):
        x,_=rd(f'0{k+2}-NTiCh{k+1}-261104_{tk}.wav')
        N=1<<int(np.ceil(np.log2(len(x)+len(s))))
        S=np.fft.rfft(s,N); f=np.fft.rfftfreq(N,1/fs); W=((f>80)&(f<16000)).astype(float); h=np.fft.irfft(np.fft.rfft(x,N)*np.conj(S)/(np.abs(S)**2+1e-3*np.max(np.abs(S))**2)*W,N)[:len(x)]
        e=h**2; n0=np.argmax(e>=e.max()*0.01)
        # sub-sample: peak of first strong arrival within 1 ms after onset
        w=np.argmax(np.abs(h[n0:n0+48]))+n0
        row.append(w)
    res[(st,tk)]=row
    print(st,src,tk,'arrival samples',row)
# offset from setups 1,2
off=[]
for st,src,tk in takes[:2]:
    for k,m in enumerate(['M1','M2','M3','M4']):
        off.append(res[(st,tk)][k]-dist(src,m)/c*fs)
off=np.array(off); print('offset samples (setups 1,2):',np.round(off,1),'mean',off.mean().round(1),'std',off.std().round(1))
o=off.mean()
for st,src,tk in takes[2:]:
    d=[(res[(st,tk)][k]-o)/fs*c for k in range(4)]
    print(f'setup {st} {tk}: gemessen', ' '.join(f'{v:.2f}' for v in d))
    for cand in ['LS3','WH3','WH1']:
        e=[dist(cand,m) for m in ['M1','M2','M3','M4']]
        print(f'      erwartet {cand}:', ' '.join(f'{v:.2f}' for v in e), ' RMS-Fehler %.2f m'%np.sqrt(np.mean((np.array(d)-np.array(e))**2)))
