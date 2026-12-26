## CC0 textures from Poly Haven as small webp files: python textures.py <out folder>. Change W for other materials.
import json,urllib.request,io,sys,concurrent.futures as cf
from PIL import Image
out=sys.argv[1]
W={'asphalt':'asphalt_02','brick':'factory_brick','brick2':'red_brick_03','concrete':'concrete_wall_008','plaster':'painted_plaster_wall','metal':'rusty_metal_02','paving':'rectangular_paving'}
def get(u): return urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'game-maker-skill'}),timeout=40).read()
def one(kv):
    n,a=kv; f=json.loads(get(f'https://api.polyhaven.com/files/{a}')); r=[]
    for ours,k in(('albedo','Diffuse'),('normal','nor_gl'),('arm','arm')):
        im=Image.open(io.BytesIO(get(f[k]['1k']['jpg']['url']))).convert('RGB'); im.save(f'{out}/{n}_{ours}.webp',quality=82,method=6); r.append(im)
    return n,a,r[0]
with cf.ThreadPoolExecutor(7) as ex: R=list(ex.map(one,W.items()))
