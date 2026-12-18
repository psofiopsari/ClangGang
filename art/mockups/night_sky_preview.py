import numpy as np
from PIL import Image
W,H=640,360
rng=np.random.default_rng(7)
Gn=rng.random((64,64))
def vn(x,y):
    xi=np.floor(x).astype(int); yi=np.floor(y).astype(int); fx=x-xi; fy=y-yi
    fx=fx*fx*(3-2*fx); fy=fy*fy*(3-2*fy)
    a=Gn[yi%64,xi%64]; b=Gn[yi%64,(xi+1)%64]; c=Gn[(yi+1)%64,xi%64]; d=Gn[(yi+1)%64,(xi+1)%64]
    return (a*(1-fx)+b*fx)*(1-fy)+(c*(1-fx)+d*fx)*fy
def fbm(x,y):
    v=0;a=.5
    for _ in range(4): v+=a*vn(x,y); x=x*2.03; y=y*2.03; a*=.5
    return v
Y,X=np.mgrid[0:H,0:W].astype(float)
# sky: banded gradient, deep navy to violet to blue-violet
def lerp(a,b,t): return a+(b-a)*t[...,None]
yy=np.floor(Y/H*7)/7
top=np.array([7,9,30.]);mid=np.array([32,16,60.]);bot=np.array([20,24,72.])
t1=np.clip(yy*2,0,1); t2=np.clip(yy*2-1,0,1)
sky=lerp(lerp(top,mid,t1),bot,t2)
# stars
N=230
sx=rng.integers(2,W-2,N); sy=rng.integers(2,H-2,N); sb=rng.random(N); sp=rng.random(N)*6.28; ss=0.5+rng.random(N)
tint=np.where(rng.random(N)[:,None]>.5,np.array([[215,225,255]]),np.array([[255,236,190]])).astype(float)
def stars(t):
    img=np.zeros((H,W,3))
    for i in range(N):
        tw=0.6+0.4*np.sin(t*ss[i]*1.6+sp[i]); b=(0.5+0.8*sb[i])*tw
        x,y=sx[i],sy[i]; c=tint[i]
        img[y,x]=np.maximum(img[y,x],c*b)
        if sb[i]>0.55:   # glowing ones: cross + soft halo
            for dx,dy,k in ((1,0,.55),(-1,0,.55),(0,1,.55),(0,-1,.55),(1,1,.18),(-1,-1,.18),(1,-1,.18),(-1,1,.18),(2,0,.2),(-2,0,.2),(0,2,.2),(0,-2,.2)):
                img[y+dy,x+dx]=np.maximum(img[y+dy,x+dx],c*b*k)
    return img
def clouds(t):
    x=(X-t*1.4)*0.013; y=Y*0.034
    n=fbm(x,y)*0.8+fbm(x*2.1+7,y*2.1)*0.2
    m=n>0.585; core=n>0.665
    up=np.zeros_like(m); up[2:]=m[:-2]
    rim=m&~up
    return m,core,rim
def shoot(t,period=5.0,dur=1.1):
    ph=(t%period)/dur
    img=np.zeros((H,W,3))
    if ph>1: return img
    x0,y0=470,18; dx,dy=-1.0,0.55
    hx=x0+dx*ph*190; hy=y0+dy*ph*190
    for k in range(14):
        a=(1-k/14)**1.6*(1-abs(ph-.5)*0.6)
        px=int(round(hx-dx*k*1.8)); py=int(round(hy-dy*k*1.8))
        if 0<=px<W and 0<=py<H: img[py,px]=np.maximum(img[py,px],np.array([255,248,225])*a)
    return img
PAN=[(24,24,687,1056),(712,24,1207,120),(712,136,1207,556),(1233,24,1896,1056)]
def frame(t,panels=True):
    s=sky.copy()
    st=stars(t); s=np.clip(s+st*1.0,0,255)
    m,core,rim=clouds(t)
    cl=np.array([9,8,26.]); cc=np.array([5,5,18.])
    s=np.where(m[...,None],s*0.22+cl*0.78,s)
    s=np.where(core[...,None],s*0.5+cc*0.5,s)
    s=np.where(rim[...,None],s*0.5+np.array([58,38,104.])*0.5,s)
    s=np.clip(s+shoot(t),0,255)
    im=Image.fromarray(s.astype(np.uint8))
    if panels:
        from PIL import ImageDraw
        d=ImageDraw.Draw(im)
        for (a,b,c,e) in PAN:
            d.rectangle((a//3,b//3,c//3,e//3),fill=(14,14,20),outline=(194,139,178))
        d.rectangle((768//3,712//3,1152//3,808//3),fill=(30,22,40),outline=(232,150,60))
    return im
if __name__=='__main__':
    frames=[]
    FPS=12; T=10
    for i in range(FPS*T):
        frames.append(frame(i/FPS).resize((1280,720),Image.NEAREST))
    frames[0].save('night_sky_preview.gif',save_all=True,append_images=frames[1:],duration=int(1000/FPS),loop=0,optimize=False)
    frame(3.0,panels=False).resize((1280,720),Image.NEAREST).save('night_sky_background_only.png')
    frame(3.0).resize((1280,720),Image.NEAREST).save('night_sky_in_game_layout.png')
