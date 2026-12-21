# Makes one reference clip per story character from Piper's licensed British voices, then checks each
# clip's pitch so every character comes out the intended gender. Run with Voice Studio's runtime python (-I):
#   python -I tools/voices/make_refs.py <project root>
# Output: tools/voices/refs/<character>.wav and tools/voices/refs/report.json
import json, subprocess, sys
from pathlib import Path
import numpy as np, soundfile as sf, librosa

ROOT = Path(sys.argv[1])
PIPER = ROOT / "third_party/tts/piper/piper/piper.exe"
VOICES = ROOT / "third_party/tts/voices"
OUT = ROOT / "tools/voices/refs"; OUT.mkdir(parents=True, exist_ok=True)

# character: (voice file stem, speaker name or index, expected gender, note)
CAST = {
    "sam":        ("en_GB-vctk-medium", "p274", "m", "Essex, estuary"),
    "kit":        ("en_GB-vctk-medium", "p243", "m", "London"),
    "mags":       ("en_GB-southern_english_female-low", 0, "f", "southern, older"),
    "havisham":   ("en_GB-cori-high", 0, "f", "RP, the villain"),
    "brice":      ("en_GB-vctk-medium", "p258", "m", "southern England, big man"),
    "hitchhiker": ("en_GB-vctk-medium", "p228", "f", "southern England, soft"),
    "boz":        ("en_GB-vctk-medium", "p227", "m", "Cumbria, storyteller"),
    "tay":        ("en_GB-vctk-medium", "p240", "f", "southern England, young"),
    "dex":        ("en_GB-vctk-medium", "p226", "m", "Surrey"),
    "pete":       ("en_GB-vctk-medium", "p259", "m", "Nottingham"),
    "len":        ("en_GB-northern_english_male-medium", 0, "m", "northern, older"),
    "col":        ("en_GB-vctk-medium", "p278", "m", "Cheshire, big"),
    "spanner":    ("en_GB-vctk-medium", "p279", "m", "Leicester"),
    "doreen":     ("en_GB-vctk-medium", "p244", "f", "Manchester, nan"),
    "ravi":       ("en_GB-aru-medium", 3, "m", "aru speaker"),
    "lantern_boys": ("en_GB-vctk-medium", "p254", "m", "Surrey, crew"),
    "brook_end":  ("en_GB-vctk-medium", "p270", "m", "Yorkshire, crew"),
    "unknown":    ("en_GB-vctk-medium", "p237", "m", "Fife, withheld caller"),
}
TEXT = ("Right, listen. I've lived round here most of my life, and I can tell you the Medway towns never sit still. "
        "The river comes in, the river goes out, and somebody always wants something moved before the tide turns. "
        "So keep your head down, keep your eyes open, and don't go telling anyone what you saw tonight.")

def speaker_index(stem, spk):
    if isinstance(spk, int): return spk
    cfg = json.loads((VOICES / f"{stem}.onnx.json").read_text(encoding="utf-8"))
    return cfg["speaker_id_map"][spk]

report = {}
for name, (stem, spk, gender, note) in CAST.items():
    wav = OUT / f"{name}.wav"
    idx = speaker_index(stem, spk)
    subprocess.run([str(PIPER), "--model", str(VOICES / f"{stem}.onnx"), "--speaker", str(idx),
                    "--length_scale", "1.05", "--output_file", str(wav)], input=TEXT.encode(), check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    y, sr = librosa.load(wav, sr=16000)
    f0, voiced, _ = librosa.pyin(y, fmin=60, fmax=400, sr=sr)
    med = float(np.nanmedian(f0)) if np.any(voiced) else 0.0
    got = "m" if med < 160 else "f"
    report[name] = {"voice": stem, "speaker": spk, "speaker_index": idx, "note": note, "seconds": round(len(y) / sr, 1),
                    "median_pitch_hz": round(med, 1), "expected": gender, "measured": got, "ok": got == gender}
    print(f"{name:13s} {stem:38s} {str(spk):5s} {report[name]['seconds']:5.1f}s pitch {med:6.1f} Hz "
          f"{'OK' if got == gender else 'GENDER MISMATCH'}")
(OUT / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print("DONE")
