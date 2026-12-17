"""Exercise the actual Lua loader and WinMM DLL with silent PCM. No game."""
from pathlib import Path
import sys,time,os,wave,shutil,tempfile,json
base=Path(__file__).resolve().parents[1]
from lupa.lua54 import LuaRuntime
source=base/'build/PalVoiceJP/Scripts'
(base/'work').mkdir(exist_ok=True)
folder=Path(tempfile.mkdtemp(dir=base/'work',prefix='wave-'))
for name in ('pv_audio.lua','pv_map.lua','PalVoiceAudio.dll'):
    shutil.copyfile(source/name,folder/name)
os.chdir(folder)
Path('Audio').mkdir()
for slot,n in [(1,32000),(2,32000),(3,3200),(4,6400)]:
    with wave.open(f'Audio/{slot:04}.wav','wb') as w:
        w.setparams((1,2,32000,n,'NONE','none'));w.writeframes(bytes(2*n))
Path('Audio/0005.wav').write_bytes(b'unsupported')
lua=LuaRuntime(unpack_returned_tuples=True)
lua.execute("package.path='./?.lua;'..package.path; a=require('pv_audio')()")
def runner(cmd,wait=.1):
    lua.execute('a.'+cmd);time.sleep(wait)
def get():
    p=Path('PalVoice.log')
    return p.read_text() if p.exists() else ''
runner('play({9999},false)',.20)
runner('play({5},false)')
runner('volume(500)');runner('play({1},false)',.16)
runner('volume(0)');runner('pause()');runner('volume(250)');runner('resume()')
runner('volume(1000)')
runner('play({2},false)')
runner('stop()')
runner('play({2},true)');runner('resume()');runner('stop()')
runner('play({3,4},false)',.65)
lua.execute('for n=1,200 do a.play({1},false);a.stop() end;a.play({2},false)')
time.sleep(.12);runner('stop()')
s=get()
(base/'work/wave.log').write_text(s)
print(s[:1150])
assert all(('npc_permille ' in s and any('npc_permille ' in line and line.endswith('code='+str(g)) for line in s.splitlines())) for g in [0,250,500,1000])
assert 'missing ' in s and 'invalid ' in s
if 'device_failed' in s:raise SystemExit('No usable waveOut device in this session.')
for verb in ('play','stop','pause','resume','done','cache'):
    assert ' '+verb+' ' in s,verb
assert 'failed' not in s and s.count('done ')>=2
playing=False
for line in s.splitlines():
    e=line.split()[1]
    if e=='play':assert not playing;playing=True
    if e in ('stop','done'):playing=False
assert not playing
print('PASS changes in flight and while paused: 50%, 0%, 25%, 100%')
print('PASS Lua 5.4 -> native x64 -> Windows waveOut, silence only; missing, invalid, switch, hold, pause/resume, cache, queued playback, 200 cancellations')
