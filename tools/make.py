"""Pictures, 3D models and music on the own graphics card, free and without an account.
  python make.py picture "a rusty street lamp, plain grey background" lamp.png [--like old.png] [--size 1024x1024] [--seed 1]
  python make.py model lamp.png lamp.glb [--faces 30000] [--tex 1024] [--seed 1]
  python make.py music "slow sad piano, soft strings, rain" theme.flac [--seconds 60] [--words song.txt] [--bpm 80] [--key "A minor"]
One job at a time (8 GB card). It waits until enough memory is free and gives up after --wait minutes, so it never chokes the computer.
Starts ComfyUI without a window on 127.0.0.1 only and stops it again. Get the parts with toolbox.py."""
import argparse, ctypes, json, os, shutil, socket, subprocess, sys, tempfile, time, urllib.error, urllib.request
from pathlib import Path
import toolbox

PORT = 8199; URL = f'http://127.0.0.1:{PORT}'


def n(kind, **inputs): return {'class_type': kind, 'inputs': inputs}


def picture(a):
    w, h = map(int, a.size.split('x'))
    g = {'net': n('UNETLoader', unet_name='flux-2-klein-4b-fp8.safetensors', weight_dtype='default'),
         'clip': n('CLIPLoader', clip_name='qwen_3_4b_fp4_flux2.safetensors', type='flux2', device='default'), 'vae': n('VAELoader', vae_name='flux2-vae.safetensors'),
         'yes': n('CLIPTextEncode', text=a.what, clip=['clip', 0]), 'no': n('ConditioningZeroOut', conditioning=['yes', 0]),
         'noise': n('RandomNoise', noise_seed=a.seed), 'how': n('KSamplerSelect', sampler_name='euler'), 'steps': n('Flux2Scheduler', steps=4, width=w, height=h),
         'empty': n('EmptyFlux2LatentImage', width=w, height=h, batch_size=1)}
    yes, no = ['yes', 0], ['no', 0]
    if a.like:
        g |= {'ref': n('LoadImage', image=a.like), 'fit': n('ImageScaleToTotalPixels', image=['ref', 0], upscale_method='lanczos', megapixels=1.0, resolution_steps=1), 'lat': n('VAEEncode', pixels=['fit', 0], vae=['vae', 0]),
              'yes2': n('ReferenceLatent', conditioning=yes, latent=['lat', 0]), 'no2': n('ReferenceLatent', conditioning=no, latent=['lat', 0])}
        yes, no = ['yes2', 0], ['no2', 0]
    return g | {'guide': n('CFGGuider', model=['net', 0], positive=yes, negative=no, cfg=1.0),
                'draw': n('SamplerCustomAdvanced', noise=['noise', 0], guider=['guide', 0], sampler=['how', 0], sigmas=['steps', 0], latent_image=['empty', 0]),
                'pixels': n('VAEDecode', samples=['draw', 0], vae=['vae', 0]), 'save': n('SaveImage', images=['pixels', 0], filename_prefix='out')}


def model(a):
    def run(net, cond, latent, steps, cfg, seed, plan='normal'): return n('KSampler', model=net, positive=[cond, 0], negative=[cond, 1], latent_image=latent, seed=seed, steps=steps, cfg=cfg, sampler_name='euler', scheduler=plan, denoise=1.0)
    g = {'pic': n('LoadImage', image=a.what), 'cutter': n('LoadBackgroundRemovalModel', bg_removal_name='birefnet.safetensors'), 'mask': n('RemoveBackground', bg_removal_model=['cutter', 0], image=['pic', 0]),
         'crop': n('ImageCropToMask', images=['pic', 0], masks=['mask', 0], width=1024, height=1024, pad_factor=1.1, grow_mask=0, background='#000000'),
         'eye': n('CLIPVisionLoader', clip_name='dino_v3_vit_l.safetensors'), 'net': n('UNETLoader', unet_name='trellis_2_int8_convrot.safetensors', weight_dtype='default'),
         'svae': n('VAELoader', vae_name='trellis_2_shape_vae_bf16.safetensors'), 'tvae': n('VAELoader', vae_name='trellis_2_texture_vae_bf16.safetensors'),
         'see': n('Trellis2Conditioning', clip_vision_model=['eye', 0], image=['crop', 0]),
         'c1': n('CFGOverride', model=['net', 0], cfg=1.0, start_percent=.667, end_percent=1.0), 'r1': n('RescaleCFG', model=['c1', 0], multiplier=.7), 'm1': n('ModelSamplingSD3', model=['r1', 0], shift=5.0),
         'e1': n('EmptyTrellis2LatentStructure', batch_size=1), 'k1': run(['m1', 0], 'see', ['e1', 0], 12, 7.5, a.seed), 'vox': n('VaeDecodeStructureTrellis2', samples=['k1', 0], vae=['svae', 0], resolution='32'),
         'c2': n('CFGOverride', model=['net', 0], cfg=1.0, start_percent=.769, end_percent=1.0), 'r2': n('RescaleCFG', model=['c2', 0], multiplier=.5),
         's2': n('Trellis2ShapeStage', positive=['see', 0], negative=['see', 1], voxel=['vox', 0]), 'k2': run(['r2', 0], 's2', ['s2', 2], 20, 7.5, a.seed),
         's3': n('Trellis2UpsampleStage', positive=['s2', 0], negative=['s2', 1], shape_latent=['k2', 0], vae=['svae', 0], target_resolution=1024), 'k3': run(['r2', 0], 's3', ['s3', 2], 12, 7.5, a.seed, 'simple'),
         'shape': n('VaeDecodeShapeTrellis', samples=['k3', 0], vae=['svae', 0]),
         's4': n('Trellis2TextureStage', positive=['s3', 0], negative=['s3', 1], shape_latent=['k3', 0]), 'k4': run(['net', 0], 's4', ['s4', 2], 12, 1.0, a.seed),
         'col': n('VaeDecodeTextureTrellis', samples=['k4', 0], vae=['tvae', 0], shape_subdivides=['shape', 1])}
    g |= {'whole': n('RemeshMesh', mesh=['shape', 0], resolution=512, sign_mode='solid', band=1.0, project_back=0.0, fix_poles=False, smooth_iters=0, drop_small_components=.01, precluster_max_verts=20000000, **{'sign_mode.fill': 20.0, 'sign_mode.qef': False}),
          'fewer': n('DecimateMesh', mesh=['whole', 0], target_face_count=a.faces, placement_mode='midpoint'), 'soft': n('MeshSmoothNormals', mesh=['fewer', 0], crease_angle=180.0),
          'uv': n('UnwrapMesh', mesh=['soft', 0], segmenter='pec', resolution=a.tex, padding=2, weld_distance=.0002),
          'bake': n('BakeTextureFromVoxel', mesh=['uv', 0], voxel_colors=['col', 0], reference_mesh=['shape', 0], texture_size=a.tex),
          'bumps': n('BakeNormalMapFromMesh', low_poly=['uv', 0], high_poly=['whole', 0], resolution=a.tex, cage_distance=.05, ignore_backfaces=True),
          'paint': n('ApplyTextureToMesh', mesh=['uv', 0], base_color=['bake', 0], metallic=['bake', 1], roughness=['bake', 2], normal_map=['bumps', 0]),
          'save': n('SaveGLB', mesh=['paint', 0], filename_prefix='out')}
    return g


def music(a):
    words = Path(a.words).read_text(encoding='utf8') if a.words else '[Instrumental]'
    return {'all': n('CheckpointLoaderSimple', ckpt_name='ace_step_1.5_turbo_aio.safetensors'),
            'yes': n('TextEncodeAceStepAudio1.5', clip=['all', 1], tags=a.what, lyrics=words, seed=a.seed, bpm=a.bpm, duration=float(a.seconds), timesignature='4', language='en', keyscale=a.key, generate_audio_codes=True, cfg_scale=2.0, temperature=.85, top_p=.9, top_k=0, min_p=0.0),
            'no': n('ConditioningZeroOut', conditioning=['yes', 0]), 'net': n('ModelSamplingAuraFlow', model=['all', 0], shift=3.0), 'empty': n('EmptyAceStep1.5LatentAudio', seconds=float(a.seconds), batch_size=1),
            'k': n('KSampler', model=['net', 0], positive=['yes', 0], negative=['no', 0], latent_image=['empty', 0], seed=a.seed, steps=8, cfg=1.0, sampler_name='euler', scheduler='simple', denoise=1.0),
            'sound': n('VAEDecodeAudio', samples=['k', 0], vae=['all', 2]), 'save': n('SaveAudio', audio=['sound', 0], filename_prefix='out')}


def free_gb():
    if os.name != 'nt': return next(int(l.split()[1]) for l in open('/proc/meminfo') if l.startswith('MemAvailable')) / 1e6
    class Status(ctypes.Structure): _fields_ = [('length', ctypes.c_ulong), ('load', ctypes.c_ulong)] + [(k, ctypes.c_ulonglong) for k in ('total', 'free', 'c', 'd', 'e', 'f', 'g')]
    m = Status(length=ctypes.sizeof(Status)); ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m)); return m.free / 1e9


def wait_for_room(gb, minutes):
    end = time.time() + minutes * 60
    while True:
        with socket.socket() as s: busy = s.connect_ex(('127.0.0.1', PORT)) == 0
        if not busy and free_gb() >= gb: return
        why = f'another job of this tool is running (or one was cut off: look which program holds port {PORT})' if busy else f'only {free_gb():.1f} GB of memory are free, {gb} are needed'
        if time.time() > end: sys.exit(f'not started: {why}. Close something heavy or try again later.')
        print('waiting:', why, flush=True); time.sleep(min(20, max(1, end - time.time())))


def comfy():
    """The Windows package, or on Linux a plain clone in ~/game-tools/apps/comfyui/ComfyUI run by this Python."""
    return next((p for p in (toolbox.place('comfyui') / q / 'ComfyUI' for q in ('ComfyUI_windows_portable', '')) if (p / 'main.py').is_file()), None)


def start(folder):
    app = comfy(); own = app.parent / 'python_embeded' / 'python.exe'; paths = folder / 'paths.yaml'; models = toolbox.HOME / 'models'
    paths.write_text('mine:\n  base_path: ' + models.as_posix() + '\n' + ''.join(f'  {k}: {k}\n' for k in ('checkpoints', 'clip_vision', 'diffusion_models', 'text_encoders', 'vae', 'background_removal')), encoding='utf8')
    (folder / 'user').mkdir(); log = open(folder / 'log.txt', 'w', encoding='utf8')
    return subprocess.Popen([str(own if own.is_file() else sys.executable), '-s', 'main.py', '--listen', '127.0.0.1', '--port', str(PORT), '--disable-auto-launch', '--disable-all-custom-nodes', '--disable-partner-nodes', '--offline', '--cache-none',
                             '--extra-model-paths-config', str(paths), '--input-directory', str(folder), '--output-directory', str(folder), '--temp-directory', str(folder), '--user-directory', str(folder / 'user'), '--database-url', 'sqlite:///:memory:'],
                            cwd=app, stdout=log, stderr=log, creationflags=getattr(subprocess, 'BELOW_NORMAL_PRIORITY_CLASS', 0) | getattr(subprocess, 'CREATE_NO_WINDOW', 0))


def ask(path, body=None):
    with urllib.request.urlopen(urllib.request.Request(URL + '/api' + path, None if body is None else json.dumps(body).encode(), {'Content-Type': 'application/json'}), timeout=60) as r: return json.load(r)


def run(graph, ends):
    """Runs the graph and returns the file it saved."""
    with tempfile.TemporaryDirectory(prefix='make-', ignore_cleanup_errors=True) as tmp:
        folder = Path(tmp)
        for node in graph.values():
            if node['class_type'] == 'LoadImage': shutil.copy(node['inputs']['image'], folder / Path(node['inputs']['image']).name); node['inputs']['image'] = Path(node['inputs']['image']).name
        server = start(folder); log = lambda: (folder / 'log.txt').read_text(encoding='utf8', errors='replace')[-2500:]
        try:
            for _ in range(240):
                try: ask('/system_stats'); break
                except (urllib.error.URLError, OSError): time.sleep(1)
                if server.poll() is not None: sys.exit('ComfyUI did not start:\n' + log())
            else: sys.exit('ComfyUI did not answer in 4 minutes:\n' + log())
            try: job = ask('/prompt', {'prompt': graph})['prompt_id']
            except urllib.error.HTTPError as e: sys.exit('refused: ' + e.read().decode()[:3000])
            end = time.time() + 3600
            while not (done := ask('/history/' + job).get(job)):
                if time.time() > end: sys.exit('stopped after an hour:\n' + log())
                if server.poll() is not None: sys.exit('ComfyUI stopped, most likely out of memory:\n' + log())
                time.sleep(2)
            if done['status']['status_str'] != 'success': sys.exit('failed: ' + json.dumps([m for m in done['status']['messages'] if m[0] == 'execution_error'])[:2500])
            made = [f for f in folder.rglob('*') if f.is_file() and f.suffix in ends and f.name.startswith('out')]
            keep = Path(tempfile.gettempdir()) / f'made-{os.getpid()}{made[0].suffix}'; shutil.copy(made[0], keep); return keep
        finally: server.kill(); server.wait()


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter); s = p.add_subparsers(dest='job', required=True)
    for name in ('picture', 'model', 'music'):
        q = s.add_parser(name); q.add_argument('what'); q.add_argument('out', type=Path); q.add_argument('--seed', type=int, default=1); q.add_argument('--wait', type=float, default=20)
        if name == 'picture': q.add_argument('--size', default='1024x1024'); q.add_argument('--like')
        if name == 'model': q.add_argument('--faces', type=int, default=30000); q.add_argument('--tex', type=int, default=1024)
        if name == 'music': q.add_argument('--seconds', type=int, default=60); q.add_argument('--words'); q.add_argument('--bpm', type=int, default=90); q.add_argument('--key', default='A minor')
    a = p.parse_args(); part = {'picture': 'pictures', 'model': 'models3d', 'music': 'music'}[a.job]
    if not (comfy() and toolbox.here(part)): sys.exit(f'first: python toolbox.py get {part}')
    ends = {'picture': ('.png',), 'model': ('.glb',), 'music': ('.flac',)}[a.job]
    if a.out.suffix.lower() != ends[0]: sys.exit(f'the result is a {ends[0]} file')
    if a.job == 'model' and not Path(a.what).is_file(): sys.exit(f'no such picture: {a.what}')
    wait_for_room(5, a.wait); t = time.time(); a.out.parent.mkdir(parents=True, exist_ok=True); shutil.move(run(globals()[a.job](a), ends), a.out); print(f'{a.out}  {a.out.stat().st_size / 1e6:.1f} MB in {time.time() - t:.0f} s')
