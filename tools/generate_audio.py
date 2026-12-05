"""Gera efeitos sonoros e música do jogo pela API da ElevenLabs.

Uso:
    python tools/generate_audio.py            # gera só o que falta
    python tools/generate_audio.py --force    # regera tudo
    python tools/generate_audio.py laser boom # regera itens específicos (ou "music")

Requer ELEVENLABS_API_KEY no .env da raiz do projeto e ffmpeg no PATH.
Os MP3 originais ficam em assets/raw/audio (fora do APK); os efeitos processados
(sem silêncio inicial, pico normalizado, OGG) vão para assets/audio/sfx.
"""
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR = os.path.join(ROOT, "assets", "raw", "audio", "sfx")
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
MUSIC_PATH = os.path.join(ROOT, "assets", "music", "music.mp3")
API = "https://api.elevenlabs.io/v1"

# nome: (prompt, duração em segundos)
SFX = {
    "paddle": ("short futuristic energy paddle bounce, soft electronic thump, sci-fi arcade game", 0.5),
    "wall": ("single crisp electronic blip, ball bouncing off an energy barrier, short clean arcade sound effect", 0.5),
    "hit": ("short glassy crystal block hit, bright ping, sci-fi arcade game", 0.5),
    "metal": ("loud metal anvil clang, hard steel impact ringing, video game sound effect", 0.7),
    "break": ("crystal glass block shattering, short sci-fi arcade break with sparkle", 0.7),
    "boom": ("short punchy sci-fi explosion, energy blast with debris", 1.2),
    "power": ("power-up pickup, rising sci-fi synth chime, positive arcade sound", 1.0),
    "launch": ("energy ball launch, quick whoosh with electronic zap", 0.6),
    "lose": ("losing a life, descending sci-fi synth with electric crackle, arcade fail sound", 1.5),
    "clear": ("level complete, short triumphant futuristic synth fanfare jingle", 3.0),
    "laser": ("short sci-fi laser blaster shot, quick pew", 0.5),
    "shield": ("energy shield impact, electric force field crack and hum", 1.0),
    "magnet": ("magnetic clamp, short electromagnetic snap lock, sci-fi", 0.5),
    "warp": ("sci-fi portal opening, swirling wormhole warp, ominous whoosh", 1.5),
    "boss_alarm": ("spaceship red alert klaxon, two pulses of a deep warning siren, boss incoming, sci-fi game", 2.0),
    "boss_charge": ("heavy energy cannon charging up, rising electric whine building tension, sci-fi", 1.4),
    "boss_beam": ("massive plasma laser beam firing, deep roaring energy blast, sci-fi boss attack", 1.2),
    "boss_shot": ("alien turret plasma shot, short deep pulsing blaster, sci-fi", 0.5),
    "boss_shield": ("hexagonal energy force field powering up, shimmering electric hum rising, sci-fi", 1.0),
    "boss_explode": ("huge spaceship destruction, long chain of heavy explosions and metal debris, epic sci-fi", 3.0),
}

MUSIC_PROMPT = (
    "Energetic futuristic synthwave track for a neon space arcade game. Driving electronic drums, "
    "pulsing analog bass, shimmering arpeggiated synths, cinematic space atmosphere. Instrumental, "
    "no vocals, steady tempo around 120 BPM, designed to loop seamlessly."
)
MUSIC_MS = 90_000


def load_key():
    with open(os.path.join(ROOT, ".env"), encoding="utf-8") as f:
        for line in f:
            if line.strip().startswith("ELEVENLABS_API_KEY="):
                return line.split("=", 1)[1].strip().strip('"').strip("'")
    sys.exit("ELEVENLABS_API_KEY não encontrada no .env")


def post(path, payload, key, out_path, timeout=300):
    req = urllib.request.Request(
        API + path,
        data=json.dumps(payload).encode(),
        headers={"xi-api-key": key, "Content-Type": "application/json", "Accept": "audio/mpeg"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            data = r.read()
    except urllib.error.HTTPError as e:
        print(f"  ERRO {e.code}: {e.read().decode(errors='replace')[:400]}")
        return False
    with open(out_path, "wb") as f:
        f.write(data)
    print(f"  ok {os.path.relpath(out_path, ROOT)} ({len(data) // 1024} KB)")
    return True


def process_sfx(src, dst):
    """Corta silêncio inicial, normaliza o pico em -1 dB e converte para OGG."""
    trim = "silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.005"
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", src, "-af", trim + ",volumedetect", "-f", "null", "-"],
                         capture_output=True, text=True).stderr
    m = re.search(r"max_volume: (-?[\d.]+) dB", out)
    gain = -1.0 - float(m.group(1)) if m else 0.0
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", src,
                    "-af", f"{trim},volume={gain:.2f}dB", "-ac", "1", "-ar", "44100",
                    "-c:a", "libvorbis", "-q:a", "6", dst], check=True)
    print(f"  processado {os.path.basename(dst)} (ganho {gain:+.1f} dB)")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    force = "--force" in sys.argv
    key = load_key()
    os.makedirs(SFX_DIR, exist_ok=True)
    os.makedirs(RAW_DIR, exist_ok=True)
    ok = True
    for name, (prompt, dur) in SFX.items():
        path = os.path.join(RAW_DIR, name + ".mp3")
        if args and name not in args:
            continue
        if os.path.exists(path) and not force and not args:
            continue
        print("sfx:", name)
        ok &= post("/sound-generation?output_format=mp3_44100_128",
                   {"text": prompt, "duration_seconds": dur, "prompt_influence": 0.5}, key, path)
    for name in SFX:
        src = os.path.join(RAW_DIR, name + ".mp3")
        dst = os.path.join(SFX_DIR, name + ".ogg")
        if os.path.exists(src) and (not args or name in args) and (force or args or not os.path.exists(dst)):
            process_sfx(src, dst)
    if (not args and (force or not os.path.exists(MUSIC_PATH))) or "music" in args:
        print("music")
        ok &= post("/music?output_format=mp3_44100_128",
                   {"prompt": MUSIC_PROMPT, "music_length_ms": MUSIC_MS}, key, MUSIC_PATH, timeout=600)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
