"""Medway Drive: voice every spoken story line through the owner's local Voice Studio.

Run with Voice Studio's own runtime (it has soundfile with Ogg Vorbis), from anywhere:
    & "$env:USERPROFILE\\Downloads\\VoiceStudio-1.6.0-payload\\runtime\\python.exe" -I tools\\voices\\voice_lines.py
Options:
    --list          print every line and whether it needs voicing, render nothing
    --only PREFIX   only render lines whose mission id starts with PREFIX (the manifest still lists every line)
    --port N        Voice Studio port (default: found from the listening socket of Voice Studio's python.exe)
    --no-prune      keep .ogg files whose line no longer exists

What it reads (read only):
    data/missions/*.json   "say" steps {speaker, text}; "phone_call" steps {from, lines}; "scene" steps {id}
    data/story/scenes_*.json  director cues {do: "say", who, text} and cues with "phone_call" {from, lines}
    data/story/cast.json   short names -> cast ids ("Mags" -> mags)
    tools/voices/profiles.json  cast id -> Voice Studio profile id (the ONLY profiles this tool ever uses)
Phone texts (phone_text steps, texts_*.json) are read on screen, not spoken, so they are not voiced.

Each line gets a stable id: <mission>_<where>_<hash8>, where <where> is the step index (s07), the step and call
line (s04l2) or the scene and cue index (m1_arrival_c06, m3_bay_c13l1), and hash8 is sha1 of "speaker|text".
A line whose text or speaker changes gets a new id, so it is re-voiced; unchanged lines are kept.

Rendering: POST /api/jobs {profile_id, title, text, settings: {model_id: v3, render_device: cuda}}, never more
than 10 jobs queued or running in Voice Studio at once (counting anyone else's), wait for status complete; if its
quality.json wording check flagged sentences, POST /api/jobs/<id>/retry-flagged once and use that take. Then
narration.wav is trimmed of silence, levelled, and written as Ogg Vorbis to assets/voice/<mission>/<where>_<hash8>.ogg
(the id without its mission prefix, which the folder already gives: full ids put the path past Windows' 260
characters in a deep project folder, and Godot's .import files longer still). An interrupted run is resumable:
finished lines are in the manifest, and this tool's own takes still queued or done in Voice Studio are adopted.
assets/voice/manifest.json is {id: {file, speaker, text, seconds, kind, mission, voice, profile, hash, flagged}}
(kind: say | scene | call; call lines get the phone filter at playback, nothing is baked in).

After a run that added files: Godot --headless --path . --import, then tools/voice_test.gd.
"""
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
MISSIONS = ROOT / "data" / "missions"
STORY = ROOT / "data" / "story"
PROFILES = ROOT / "tools" / "voices" / "profiles.json"
OUT = ROOT / "assets" / "voice"
MANIFEST = OUT / "manifest.json"
LOG = ROOT / "tools" / "voices" / "voice_lines.log"

MAX_ACTIVE = 10
SETTINGS = {"model_id": "v3", "render_device": "cuda"}
# Speakers who are not in the cast (taxi "Passenger", future walk-ons) borrow a minor character's voice, picked
# per mission and speaker so one passenger keeps one voice for the whole ride. Only profiles.json ids.
WALK_ON_POOL = ["len", "doreen", "pete", "ravi", "spanner", "col", "tay", "dex"]

_log_f = None


def log(*a):
    global _log_f
    msg = " ".join(str(x) for x in a)
    print(msg, flush=True)
    if _log_f is None:
        _log_f = open(LOG, "a", encoding="utf-8")
        _log_f.write("\n==== %s ====\n" % time.strftime("%Y-%m-%d %H:%M:%S"))
    _log_f.write(msg + "\n")
    _log_f.flush()


def load_json(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


# ---------------------------------------------------------------- lines

def cast_aliases():
    alias = {}
    cast = load_json(STORY / "cast.json").get("cast", {})
    for cid, c in cast.items():
        alias[cid.lower()] = cid
        for k in ("short", "name"):
            v = str(c.get(k, "")).strip().strip('"').lower()
            if v and v not in alias:
                alias[v] = cid
    return alias


def norm_speaker(s, alias):
    s = str(s or "").strip()
    return alias.get(s.lower(), s.lower().replace(" ", "_") or "unknown")


def text_hash(speaker, text):
    return hashlib.sha1(("%s|%s" % (speaker, text)).encode("utf-8")).hexdigest()[:8]


def safe(s):
    return re.sub(r"[^a-z0-9_]+", "_", str(s).lower()).strip("_")


def call_lines(lines, caller):
    """A call line is a String (the caller), {"who", "text"} or [who, text] (same as phone.gd parse_line)."""
    out = []
    for l in lines or []:
        if isinstance(l, dict):
            out.append((str(l.get("who", caller)), str(l.get("text", ""))))
        elif isinstance(l, list) and len(l) >= 2:
            out.append((str(l[0]), str(l[1])))
        else:
            out.append((caller, str(l)))
    return out


def collect():
    """Every spoken line, in story order: list of dicts {id, mission, kind, speaker, raw_speaker, text, hash}."""
    alias = cast_aliases()
    lines = []

    def add(mission, kind, where, speaker, text):
        text = str(text or "").strip()
        if not text:
            return
        sp = norm_speaker(speaker, alias)
        h = text_hash(sp, text)
        lines.append({"id": "%s_%s_%s" % (safe(mission), safe(where), h), "mission": safe(mission), "kind": kind,
                      "short": "%s_%s" % (safe(where), h),
                      "speaker": sp, "raw_speaker": str(speaker), "text": text, "hash": h})

    scene_owner = {}
    for p in sorted(MISSIONS.glob("*.json")):
        m = load_json(p)
        mid = str(m.get("id") or p.stem)
        for i, s in enumerate(m.get("steps", [])):
            t = s.get("type")
            if t == "say":
                add(mid, "say", "s%02d" % i, s.get("speaker", ""), s.get("text", ""))
            elif t == "phone_call":
                for j, (who, tx) in enumerate(call_lines(s.get("lines"), str(s.get("from", "")))):
                    add(mid, "call", "s%02dl%d" % (i, j), who, tx)
            elif t == "scene" and s.get("id"):
                scene_owner.setdefault(str(s["id"]), mid)
    for p in sorted(STORY.glob("scenes_*.json")):
        for sid, sc in load_json(p).get("scenes", {}).items():
            owner = scene_owner.get(sid, "scenes")
            for k, c in enumerate(sc.get("cues", [])):
                if c.get("do") == "say":
                    add(owner, "scene", "%s_c%02d" % (sid, k), c.get("who", ""), c.get("text", ""))
                pc = c.get("phone_call")
                if isinstance(pc, dict):
                    for j, (who, tx) in enumerate(call_lines(pc.get("lines"), str(pc.get("from", "")))):
                        add(owner, "call", "%s_c%02dl%d" % (sid, k, j), who, tx)
    seen = set()
    for l in lines:
        if l["id"] in seen:
            raise SystemExit("duplicate line id " + l["id"])
        seen.add(l["id"])
    return lines


_walk_ons = None


def pick_voice(line, profiles):
    global _walk_ons
    sp = line["speaker"]
    if sp in profiles:
        return sp
    if _walk_ons is None:
        p = ROOT / "tools" / "voices" / "walk_ons.json"
        _walk_ons = load_json(p).get("voices", {}) if p.exists() else {}
    v = _walk_ons.get("%s|%s" % (line["mission"], sp))
    if v in profiles:
        return v
    h = int(hashlib.sha1(("%s|%s" % (line["mission"], sp)).encode()).hexdigest(), 16)
    return WALK_ON_POOL[h % len(WALK_ON_POOL)]


# ---------------------------------------------------------------- Voice Studio

def find_port():
    ps = ("$p = Get-Process python -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "
          "'*VoiceStudio-1.6.0-payload\\runtime\\python.exe' }; foreach ($x in $p) { Get-NetTCPConnection "
          "-OwningProcess $x.Id -State Listen -ErrorAction SilentlyContinue | ForEach-Object { $_.LocalPort } }")
    r = subprocess.run(["powershell", "-NoProfile", "-NonInteractive", "-Command", ps], capture_output=True, text=True)
    for tok in r.stdout.split():
        if tok.isdigit():
            port = int(tok)
            try:
                if Studio(port).get("/api/health").get("app") == "voice-studio":
                    return port
            except Exception:
                pass
    raise SystemExit("Voice Studio is not running (no listening socket found for its python.exe)")


class Studio:
    def __init__(self, port):
        self.base = "http://127.0.0.1:%d" % port

    def _req(self, method, path, body=None, raw=False, timeout=60):
        data = None if body is None else json.dumps(body).encode("utf-8")
        req = urllib.request.Request(self.base + path, data=data, method=method)
        if data is not None:
            req.add_header("Content-Type", "application/json")
        with urllib.request.urlopen(req, timeout=timeout) as r:
            b = r.read()
        return b if raw else json.loads(b.decode("utf-8"))

    def get(self, path, raw=False):
        return self._req("GET", path, raw=raw)

    def post(self, path, body=None):
        return self._req("POST", path, body if body is not None else {})


def http_detail(e):
    try:
        return "%d %s" % (e.code, e.read().decode("utf-8", "replace")[:300])
    except Exception:
        return str(e)


# ---------------------------------------------------------------- audio

def to_ogg(wav_bytes, dest):
    import io
    data, sr = sf.read(io.BytesIO(wav_bytes), dtype="float32", always_2d=True)
    x = data.mean(axis=1)
    if x.size == 0:
        raise ValueError("empty audio")
    # trim leading / trailing silence (-45 dB of peak), keep a little air
    peak = float(np.max(np.abs(x))) or 1.0
    win = max(1, int(sr * 0.01))
    env = np.sqrt(np.convolve(x * x, np.ones(win) / win, mode="same"))
    loud = np.nonzero(env > peak * 10 ** (-45 / 20))[0]
    if loud.size:
        a = max(0, loud[0] - int(sr * 0.06))
        b = min(x.size, loud[-1] + int(sr * 0.12))
        x = x[a:b]
    # level: speech RMS to about -20 dBFS, peak no higher than -1 dBFS
    rms = float(np.sqrt(np.mean(x * x))) or 1e-6
    g = min(10 ** (-20 / 20) / rms, 10 ** (-1 / 20) / (float(np.max(np.abs(x))) or 1e-6))
    x = np.clip(x * g, -1.0, 1.0)
    # 5 ms fades so the clip never clicks
    f = min(x.size // 2, int(sr * 0.005))
    if f > 0:
        ramp = np.linspace(0.0, 1.0, f, dtype=np.float32)
        x[:f] *= ramp
        x[-f:] *= ramp[::-1]
    buf = io.BytesIO()
    # in blocks: libsndfile's Vorbis encoder overflows the stack on one big write (about 10 s at 48 kHz)
    with sf.SoundFile(buf, "w", sr, 1, format="OGG", subtype="VORBIS") as f:
        for i in range(0, x.size, 8192):
            f.write(x[i:i + 8192])
    os.makedirs(lp(dest.parent), exist_ok=True)
    tmp = Path(str(dest) + ".part")
    with open(lp(tmp), "wb") as f:
        f.write(buf.getvalue())
    os.replace(lp(tmp), lp(dest))
    return round(x.size / sr, 3)


def lp(p):
    """Windows long-path form (the project can sit deep in a user folder; MAX_PATH is 260 without it)."""
    s = str(Path(p).resolve())
    return "\\\\?\\" + s if os.name == "nt" and not s.startswith("\\\\?\\") else s


# ---------------------------------------------------------------- main

def write_manifest(man):
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = MANIFEST.with_suffix(".tmp")
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        json.dump(dict(sorted(man.items())), f, indent=1, ensure_ascii=False)
        f.write("\n")
    os.replace(tmp, MANIFEST)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--only", default="")
    ap.add_argument("--port", type=int, default=0)
    ap.add_argument("--no-prune", action="store_true")
    args = ap.parse_args()

    profiles = load_json(PROFILES)
    lines = collect()
    old = load_json(MANIFEST) if MANIFEST.exists() else {}
    man = {}
    todo = []
    by_hash = {}
    for e in old.values():
        by_hash.setdefault((e.get("hash"), e.get("profile")), e)
    for l in lines:
        voice = pick_voice(l, profiles)
        rel = "%s/%s.ogg" % (l["mission"], l["short"])
        o = old.get(l["id"])
        if o and o.get("profile") == profiles[voice]:
            if o.get("file") != rel and os.path.exists(lp(OUT / o.get("file", "-"))):
                os.makedirs(lp((OUT / rel).parent), exist_ok=True)
                os.replace(lp(OUT / o["file"]), lp(OUT / rel))      # older, longer file name
                o["file"] = rel
            if os.path.exists(lp(OUT / rel)):
                man[l["id"]] = o
                continue
        # same words, same voice, but the line moved (a step inserted before it): reuse the audio
        src = by_hash.get((l["hash"], profiles[voice]))
        if src and not args.list and os.path.exists(lp(OUT / src["file"])):
            os.makedirs(lp((OUT / rel).parent), exist_ok=True)
            shutil.copyfile(lp(OUT / src["file"]), lp(OUT / rel))
            e = dict(src)
            e.update(file=rel, mission=l["mission"], kind=l["kind"])
            man[l["id"]] = e
            log("  reused audio of", src["file"], "for", l["id"])
            continue
        l["voice"] = voice
        l["file"] = rel
        if args.only and not l["mission"].startswith(args.only):
            continue
        todo.append(l)
    log("lines %d, already voiced %d, to render %d" % (len(lines), len(man), len(todo)))
    if args.list:
        for l in lines:
            mark = "RENDER" if any(t["id"] == l["id"] for t in todo) else "ok    "
            print(mark, l["id"], "[%s -> %s]" % (l["speaker"], pick_voice(l, profiles)), l["text"])
        return 0

    if not args.no_prune:
        live = {"%s/%s.ogg" % (l["mission"], l["short"]) for l in lines}
        for d in os.listdir(lp(OUT)) if os.path.isdir(lp(OUT)) else []:
            sub = OUT / d
            if not os.path.isdir(lp(sub)):
                continue
            for n in os.listdir(lp(sub)):
                if (n.endswith(".ogg") or n.endswith(".part")) and "%s/%s" % (d, n) not in live:
                    os.remove(lp(sub / n))
                    if os.path.exists(lp(sub / (n + ".import"))):
                        os.remove(lp(sub / (n + ".import")))
                    log("pruned", "%s/%s" % (d, n))
    write_manifest(man)
    if not todo:
        log("nothing to render")
        return 0

    st = Studio(args.port or find_port())
    log("Voice Studio at", st.base)
    pending = []
    active = {}       # job id -> [line, retried_flagged, attempts]
    # adopt this tool's own takes that are still queued / running / done but not collected (an interrupted run)
    try:
        prior = sorted(st.get("/api/state").get("jobs", []), key=lambda j: j.get("created", 0), reverse=True)
    except Exception:
        prior = []
    since = time.time() - 6 * 3600
    for l in todo:
        title = ("Medway Drive line " + l["id"])[:100]
        got = None
        for j in prior:
            if j.get("created", 0) < since or j.get("text") != l["text"] or j.get("profile_id") != profiles[l["voice"]]:
                continue
            if j.get("status") not in ("queued", "running", "complete"):
                continue
            if j.get("title") == title + " · wording retry":
                got = (j["id"], True)
                break
            if j.get("title") == title and got is None:
                got = (j["id"], False)
        if got:
            active[got[0]] = [l, got[1], 1]
            log("  adopting take", got[0], "for", l["id"], "(retry)" if got[1] else "")
        else:
            pending.append(l)
    failed = []
    t0 = time.time()
    done_n = 0
    while pending or active:
        try:
            state = st.get("/api/state")
        except Exception as e:
            log("state poll failed:", e)
            time.sleep(3)
            continue
        jobs = {j["id"]: j for j in state.get("jobs", [])}
        busy = sum(1 for j in state.get("jobs", []) if j.get("status") in ("queued", "running"))
        # finished jobs
        for jid in list(active):
            j = jobs.get(jid)
            if j is None:
                continue
            line, retried, attempts = active[jid]
            s = j.get("status")
            if s in ("queued", "running"):
                continue
            del active[jid]
            if s == "complete":
                flagged = j.get("wording_review") or []
                if flagged and not retried:
                    try:
                        nj = st.post("/api/jobs/%s/retry-flagged" % jid)
                        active[nj["id"]] = [line, True, attempts]
                        busy += 1
                        log("  flagged %s sentence(s) %s, re-rendering once" % (line["id"], [i + 1 for i in flagged]))
                        continue
                    except urllib.error.HTTPError as e:
                        log("  retry-flagged refused for", line["id"], http_detail(e), "- keeping first take")
                try:
                    wav = st.get("/api/jobs/%s/files/narration.wav" % jid, raw=True)
                    secs = to_ogg(wav, OUT / line["file"])
                except Exception as e:
                    log("  convert failed", line["id"], e)
                    failed.append(line)
                    continue
                man[line["id"]] = {"file": line["file"], "speaker": line["speaker"], "text": line["text"],
                                   "seconds": secs, "kind": line["kind"], "mission": line["mission"],
                                   "voice": line["voice"], "profile": profiles[line["voice"]], "hash": line["hash"],
                                   "flagged": bool(flagged)}   # still flagged after the retry, or retry refused
                write_manifest(man)
                done_n += 1
                el = time.time() - t0
                log("ok %d/%d %s (%s, %.1fs audio, %.0fs elapsed)" % (done_n, len(todo), line["id"], line["voice"], secs, el))
            else:
                log("  job %s for %s ended %s: %s" % (jid, line["id"], s, j.get("message", "")))
                if attempts < 2:
                    pending.insert(0, line)
                    line["_attempts"] = attempts + 1
                else:
                    failed.append(line)
        # submit
        while pending and busy < MAX_ACTIVE:
            line = pending[0]
            body = {"profile_id": profiles[line["voice"]], "title": ("Medway Drive line " + line["id"])[:100],
                    "text": line["text"], "settings": dict(SETTINGS)}
            try:
                j = st.post("/api/jobs", body)
            except urllib.error.HTTPError as e:
                if e.code == 429:
                    break
                log("  submit refused for", line["id"], http_detail(e))
                pending.pop(0)
                failed.append(line)
                continue
            pending.pop(0)
            active[j["id"]] = [line, False, line.get("_attempts", 1)]
            busy += 1
        time.sleep(1.5)

    log("rendered %d, failed %d, %.0fs" % (done_n, len(failed), time.time() - t0))
    for l in failed:
        log("FAILED", l["id"], l["text"])
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
