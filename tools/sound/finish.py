"""Picks, trims and levels raw ElevenLabs takes: python3 tools/sound/finish.py RAW_DIR OUT_DIR [cue ...]
RAW_DIR holds mono 44.1 kHz wavs named cue-take.wav (steps_stone.wav and so on for the walks). Prints one line for each
file: name, seconds, ms until it is within 20 dB of its loudest, peak, loudest 50 ms, brightness in Hz. Needs numpy, scipy, soundfile."""
import sys,re,os,numpy as np,soundfile as sf
from scipy.signal import butter,sosfiltfilt
RAW,OUT=sys.argv[1:3]; ONLY=set(sys.argv[3:]); SR=44100; n=lambda s:int(s*SR)
raw=lambda f:sf.read(f'{RAW}/{f}.wav')[0]
hp=lambda x,f:sosfiltfilt(butter(2,f,'high',fs=SR,output='sos'),x)
bp=lambda x,a,b:sosfiltfilt(butter(1,[a,b],'band',fs=SR,output='sos'),x)
rms=lambda x,w:np.sqrt(np.convolve(x**2,np.ones(w)/w,'same')+1e-14)
PICK={'swing_light':[2,3,4],'swing_heavy':[1,2,3],'hit_stone':[5,6,8],'block':[1,5,6],'voice_imp_hurt':[3,4],'ui_click':[2],'nec_grasp':[2],'nec_grasp_land':[2],'ability':[2],'ability_loud':[3],'pal_smite':[3],'rog_slip':[4,5],'rog_swap_arrive':[2],'shk_dusk':[3]}
SOURCE={'rog_nightfall':'boom-3','shk_eclipse':'boom-2','shrine_pray':'shrine_wake-3'}
STEPS={'step_stone':6,'step_wood':6,'step_carpet':4,'step_grass':4,'step_armour':4}
LOOPS={'amb_town':-27,'amb_mansion':-27,'amb_dungeon':-29,'amb_depths':-27,'fire_crackle':-25,'mag_kindle_burn':-23,'mag_flame_wall_burn':-21,'rng_flare_arrow_burn':-25}
LONG={'trap_alarm':1.05,'shrine_pray':1.9,'bag_close':.45,'ui_click':.25,'lift_bell':5.2}
AIR=('swing_','war_cleave','war_crush','war_groundbreaker','rog_slip','rog_swap','shk_reap','pal_hammer','wind_up')
def limit(x,top=10**(-1.5/20)):
    k=.6*top; a=np.abs(x); return np.where(a<=k,x,np.sign(x)*(k+(top-k)*np.tanh((a-k)/(top-k))))
def finish(cue,x,longest,start_db=-30):
    x=hp(x,100 if cue.startswith(AIR) and not cue.endswith(('_land','_hit')) else 45)
    P=np.abs(np.fft.rfft(x))**2; f=np.fft.rfftfreq(len(x),1/SR)
    if P[f<250].sum()/P.sum()>.8: x=x+1.5*bp(x,350,6000)
    e=20*np.log10(rms(x,n(.005))); a=max(0,np.where(e>e.max()+start_db)[0][0]-n(.002)); b=np.where(e>e.max()-46)[0][-1]
    x=x[a:min(b+n(.02),a+n(longest))].copy(); q=min(n(.12 if len(x)>n(.8) else .05),len(x)//4)
    x[:n(.001)]*=np.linspace(0,1,n(.001)); x[-q:]*=np.cos(np.linspace(0,np.pi/2,q))
    loud=np.sqrt(np.convolve(x**2,np.ones(n(.05))/n(.05),'valid').max()); g=10**(-14/20)/loud
    return limit(x*min(g,10**(3/20)/np.abs(x).max()))
def write(cue,i,x):
    p=f'{OUT}/{cue}_{i}'+'.ogg'
    sf.write(p,x,SR,format='OGG',subtype='VORBIS')
    y,_=sf.read(p); e=20*np.log10(rms(y,n(.005))); w=n(.05)
    P=np.abs(np.fft.rfft(y))**2; c=(P*np.fft.rfftfreq(len(y),1/SR)).sum()/P.sum()
    print(os.path.basename(p),f'{len(y)/SR:.2f}',round(np.where(e>e.max()-20)[0][0]/SR*1000),f'{20*np.log10(np.abs(y).max()):.1f}',f'{10*np.log10(np.convolve(y**2,np.ones(w)/w,"valid").max()):.1f}',round(c),sep='\t')
def main():
    have={}
    for f in os.listdir(RAW):
        m=re.match(r'(.+)-(\d+)\.wav$',f)
        if m: have.setdefault(m[1],[]).append(int(m[2]))
    cues=[l.split('|')[0] for l in open(os.path.dirname(os.path.abspath(__file__))+'/prompts.txt')]+sorted(c for c in have if c.startswith('voice_'))
    takes={'swing_light':3,'swing_heavy':3,'bow_shot':3,'hit_bone':3}
    for cue in cues:
        if ONLY and cue not in ONLY: continue
        if cue in LOOPS:
            x=raw(cue+'-1'); x=x[:np.where(np.abs(x)>1e-4)[0][-1]+1]; write(cue,1,limit(x*10**(LOOPS[cue]/20)/np.sqrt((x**2).mean()))); continue
        if cue in STEPS:
            x=raw('steps_'+cue[5:]); e=20*np.log10(rms(hp(x,100),n(.02))); d=e.copy(); at=[]
            while len(at)<STEPS[cue]:
                k=d.argmax(); at.append(k); d[max(0,k-n(.35)):k+n(.35)]=-200
            for i,k in enumerate(sorted(at)): write(cue,i+1,finish(cue,x[max(0,k-n(.12)):k+n(.33)],.42,-22))
            continue
        if cue in SOURCE: files=[SOURCE[cue]]
        else: files=[f'{cue}-{t}' for t in PICK.get(cue,sorted(have[cue])[:takes.get(cue,9)])]
        for i,f in enumerate(files):
            x=raw(f)
            if cue=='lift_bell':
                a=n(.38); x=x[a:]; y=np.zeros(n(5.4)); y[:min(len(x),len(y))]+=x[:len(y)]; k=n(2.2); y[k:]+=x[:len(y)-k]; x=y
            write(cue,i+1,finish(cue,x,LONG.get(cue,9),-16 if cue=="coins" else -30))
main()
