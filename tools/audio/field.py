#!/usr/bin/env python3
"""The recordings behind the guns, the blows and the dead: free packs
(all CC0) from OpenGameArt.

    python3 tools/audio/field.py      # download what is missing, about 230 MB

They stay in tools/audio/.field/ (not in git), one folder per pack. An
archive whose content changed is refused."""
import functools
import hashlib
import io
import subprocess
import sys
import urllib.parse
import urllib.request
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

STORE = Path(__file__).parent / '.field'
URL = 'https://opengameart.org/sites/default/files/'
SR = 44100
AUDIO = ('.wav', '.flac', '.ogg', '.mp3')

# opengameart.org/content/<name>: (author, {file: start of its SHA-256})
PACKS = {
    'the-free-firearm-sound-library': ('Ben Jaszczak et al.', {'Prepared%20SFX%20Library.7z': 'cc1ab5a99a0a3651'}),
    'zombies-sound-pack': ('artisticdude', {'zombies.zip': '8096ceeb4dac35d9'}),
    'zombie-moans': ('Darsycho', {'darsycho__zombie-moans_0.ogg': '49b0bd7a7908f2b3'}),
    'zombie-moans-01-by-emopreben': ('EmoPreben', {'zombiemoans_-_wav.zip': '013633f44207d221'}),
    'zombie-noises-and-moans': ('ianzazz', {'zombienoises.zip': 'd2c90ad199ab9539'}),
    'zombie-skeleton-monster-voice-effects': ('ArcadeParty', {'Voice%20Effects%20Zombie-Skeleton-Monster%20Human%20Male.zip': '041ef356efc5d947'}),
    'zomby-sfx-pack': ('saturn91', {'01_zombey.mp3': 'dd6e9291f2bf3f91',
        '02_zombey.mp3': '5c2b6ebc41bc8a57',
        '03_zombey.mp3': '30b05b9f16efc2fa',
        '04_zombey_0.mp3': '4ac5cd1d52c8a812',
        '06_zombey.mp3': '38d663ff31383013',
        '07_zombey.mp3': 'b47a60596c8adc5f'}),
    'undead-moans': ('AntumDeluge', {'undead-moans.zip': '013d2327338585d9'}),
    'hungry-ghoul': ('Darsycho', {'hungry-ghoul_0.ogg': 'efe8b72a072b3892'}),
    '80-cc0-creature-sfx': ('rubberduck', {'80-CC0-creature-SFX_0.zip': '5d4002eea42f278e'}),
    '80-cc0-creture-sfx-2': ('rubberduck', {'80-CC0-creature-sfx-2.zip': '6d251aeaaaa9c2ff'}),
    '16-monster-growls': ('StarNinjas', {'monster_-_starninjas.zip': '7542446ebc69892e'}),
    'big-scary-troll-sounds': ('Darsycho', {'scrapped-troll-sounds.ogg': '90f2111887c0ad15',
        'troll-idle-noises_0.ogg': '67d1e35bca545c9c',
        'troll-roars_0.ogg': '7dc09cc3c3e424b6'}),
    'bear-growls': ('AntumDeluge', {'bear.zip': '7fbcc09b29201992'}),
    'gun-reload-sound-effects': ('BMacZero', {'clipload1.wav': '1cdc10c50a26834c',
        'clipload2.wav': 'a5441641e7e9ede2',
        'singlebullet1.wav': '422bb2b92072cf8e'}),
    'gun-reload-sounds': ('SpringySpringo', {'assaultriflereload1_0.wav': 'efb2d724d634eabe',
        'gunreload1.wav': '685cac6a184e3cc3',
        'shotguncock_0.wav': '33e007321ba83301'}),
    'handgun-reload-sound-effect': ('zer0_sol', {'reload.wav': '091399145b174ac3'}),
    'shotgun-reload-sound-effects': ('zer0_sol', {'shotgunsounds.zip': '31128a93eee729ca'}),
    '37-hitspunches': ('qubodup', {'independent_nu_ljudbank-hits_and_punches.7z': '641c65d2e1a00002'}),
    'impact': ('qubodup', {'qubodupImpact.7z': '98d72b55d6f78a32'}),
    'ripping-into-meat': ('Eldritch Grim', {'rippingintomeat_0.mp3': '709f1e5be9774d2d'}),
    '12-wet-towel-hittingfallingpunching-floor-sounds': ('qubodup', {'wet_towel_on_floor.7z': 'b688a703e36e282c'}),
    'thwack-sounds': ('AntumDeluge', {'thwack-1.0.zip': '8edb002735a01369'}),
    'swishes-sound-pack': ('artisticdude', {'swishes.zip': '7980215241b739a7'}),
    'swish-bamboo-stick-weapon-swhoshes': ('qubodup', {'swoshes.7z': '2d55b26f918a4d80'}),
    '20-sword-sound-effects-attacks-and-clashes': ('StarNinjas', {'sword_-_starninjas_1.zip': '87a1fe1cfeee5f28',
        'sword_clash_-_starninjas_0.zip': 'f363c80ea1627548'}),
    '35-wooden-crackshitsdestructions': ('qubodup', {'independent_nu_ljudbank-wood_crack_hit_destruction.7z': '2f9723be0147c32e'}),
    '75-cc0-breaking-falling-hit-sfx': ('rubberduck', {'sfx_breaking_and_falling.zip': 'e6ee04d91c5f4d30'}),
    '8-wet-squish-slurp-impacts': ('qubodup', {'independent_nu_ljudbank-wet_squish_slurp_impacts.7z': '81fba6009d1b3e48'}),
    'squish-sounds-effects': ('EZduzziteh', {'squish_01_0.mp3': 'ed0faca6a71070ab',
        'squish_02.mp3': '1ea4ec07d2af69d2',
        'squish_03.mp3': '701d979524931d77',
        'squish_04.mp3': '5577601ad97a5ddc',
        'squish_05.mp3': '2a34bd168473634e',
        'squish_06.mp3': '271d21b257e4d31d',
        'squishpop.mp3': '608865f49f3631c8',
        'squishsplat_impact.mp3': '4b347996a324cb23'}),
    'fleshy-bone-breaksnap-sfx': ('Zane Little Music', {'wet_breaks.zip': '56c1690b3f6dc231'}),
    'deep-bone-crackbreak-sfx': ('Zane Little Music', {'deep_breaks.zip': 'e32167af3ad9d27c'}),
    'metal-impact-sounds': ('BMacZero', {'bing1.wav': 'd14941ce27e6b409',
        'bong1.wav': 'a6558d186f2843ae',
        'clink1_0.wav': '0d439cd2b1f36f50',
        'clink2.wav': 'ecbf5a221f2aff32',
        'clink3.wav': 'dd07516e51e9092e',
        'thud2.wav': '5fb5c1b37a95cb67',
        'thud3.wav': '3aa636679ffdc960'}),
    'equipment-clicks-ii': ('LFA', {'equipmentclicks.wav': '42d40e4970fcee45'}),
    'equipment-clicks-iii': ('LFA', {'equipment_clicks3.wav': '1cd2612f226886a7'}),
    'punch': ('qubodup', {'qubodupPunch.7z': '757795e8778acc37'}),
}


def unpack(name, data):
    """Audio files of an archive (or the file itself): (name, bytes)."""
    if name.endswith('.zip'):
        z = zipfile.ZipFile(io.BytesIO(data))
        files = [(n, z.read(n)) for n in z.namelist()]
    elif name.endswith('.7z'):
        import tempfile

        import py7zr
        with tempfile.TemporaryDirectory() as t:
            with py7zr.SevenZipFile(io.BytesIO(data)) as z:
                z.extractall(t)
            files = [(str(p), p.read_bytes()) for p in Path(t).rglob('*') if p.is_file()]
    else:
        files = [(name, data)]
    return [(Path(n).name, b) for n, b in files if n.lower().endswith(AUDIO) and '__MACOSX' not in n and not Path(n).name.startswith('.')]


def fetch(pack):
    d = STORE / pack
    if (d / '.done').exists():
        return
    d.mkdir(parents=True, exist_ok=True)
    for f, sha in PACKS[pack][1].items():
        with urllib.request.urlopen(URL + f, timeout=900) as r:
            data = r.read()
        if not hashlib.sha256(data).hexdigest().startswith(sha):
            sys.exit(f'{pack}: {f} is not the file it was')
        for n, b in unpack(urllib.parse.unquote(f), data):
            (d / n).write_bytes(b)
    (d / '.done').touch()
    print(pack)


def ready():
    todo = [p for p in PACKS if not (STORE / p / '.done').exists()]
    if todo:
        print(f'downloading {len(todo)} packs')
        with ThreadPoolExecutor(4) as p:
            list(p.map(fetch, todo))


@functools.lru_cache(400)
def load(ref, a=0.0, b=None):
    """Samples of `pack/file` (from a to b seconds), mono."""
    f = STORE / ref
    if not f.exists():
        sys.exit(f'{f} is missing: run tools/audio/field.py')
    cut = ['-ss', str(a)] + (['-t', str(b - a)] if b else [])
    x = subprocess.run(['ffmpeg', '-v', 'error', *cut, '-i', str(f), '-map', '0:a:0', '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    y = np.frombuffer(x, '<f4').astype(float)
    y.setflags(write=False)
    return y


if __name__ == '__main__':
    ready()
