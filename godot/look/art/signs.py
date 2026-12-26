## Sign sheet for the demo street: python signs.py <DelaGothicOne-Regular.ttf> <out.webp>   (font: Google Fonts, OFL)
from PIL import Image,ImageDraw,ImageFont
import random,sys
random.seed(4)
A=Image.new('RGB',(2048,1536),(6,6,8)); D=sys.argv[1]
F=lambda p,s: ImageFont.truetype(p,s)
def grime(im,a=26):
    w,h=im.size; n=Image.effect_noise((w//6+1,h//6+1),60).resize((w,h),Image.BICUBIC)
    return Image.composite(im,Image.blend(im,Image.new('RGB',im.size,(0,0,0)),.35),n.point(lambda v:min(255,int(v*1.5))))
V=[('ラーメン',(255,60,40),1),('ホテル',(90,220,255),0),('カラオケ',(255,70,150),0),('薬',(80,255,150),1),('電気街',(255,190,70),0),('喫茶店',(255,240,215),1),('酒場',(255,120,40),0),('駐車場',(255,214,60),1)]
for i,(t,c,solid) in enumerate(V):
    im=Image.new('RGB',(256,1024),c if solid else (14,12,16)); d=ImageDraw.Draw(im); ink=(18,14,14) if solid else c
    d.rounded_rectangle((12,12,244,1012),18,outline=ink,width=8)
    if len(t)==1:
        d.text((128,250),t,font=F(D,210),fill=ink,anchor='mm'); 
        for k,ch in enumerate('24H'): d.text((128,500+k*170),ch,font=F(D,150),fill=ink,anchor='mm')
    else:
        s=min(196,int(900/len(t)))
        for k,ch in enumerate(t):
            y=512+(k-(len(t)-1)/2)*(960/len(t)*.95)
            if ch=='ー': d.rounded_rectangle((118,y-s*.38,142,y+s*.38),8,fill=ink)
            else: d.text((128,y),ch,font=F(D,s),fill=ink,anchor='mm')
    A.paste(grime(im),(i*256,0))
H=[('NOODLES 24H',(255,196,90),1),('ARCADE',(255,60,130),0),('HOTEL ARGO',(110,225,255),0),('コンビニ',(240,250,255),1),('PAWN & LOAN',(255,170,40),0),('居酒屋 ともしび',(255,90,50),1),('REPAIR',(120,255,190),0),('OPEN',(255,50,40),0),
 ('書店 BOOKS',(255,236,200),1),('LAUNDRY',(150,200,255),1),('MOTEL',(255,110,200),0),('RECORDS',(255,215,80),0),('中華料理',(255,60,40),1),('DENTIST',(200,255,240),1),('BAR ZERO',(90,160,255),0),('GARAGE 9',(255,140,40),0)]
for i,(t,c,solid) in enumerate(H):
    im=Image.new('RGB',(512,128),c if solid else (14,12,16)); d=ImageDraw.Draw(im); ink=(18,14,14) if solid else c
    s=88
    while d.textlength(t,font=F(D,s))>460: s-=2
    d.text((256,62),t,font=F(D,s),fill=ink,anchor='mm'); d.rounded_rectangle((5,5,506,122),10,outline=ink,width=4)
    A.paste(grime(im),(i%4*512,1024+i//4*128))
A.save(sys.argv[2],quality=88)
