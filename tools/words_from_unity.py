"""Adds the texts of the Unity version that are missing in sd_words.gd and takes over changed translations.
python tools/words_from_unity.py <Unity Assets/CharacterBuilder> <addon folder> [old Korean text to drop ...]"""
import re, sys
from pathlib import Path
words = (Path(sys.argv[1]) / "Scripts/UI/Words.cs").read_text(encoding="utf-8-sig")
out = Path(sys.argv[2]) / "scripts/sd_words.gd"; s = out.read_text(encoding="utf-8")
theirs = [l.strip() for l in words.splitlines() if re.fullmatch(r"[^|]+(\|[^|]+){3}", l.strip()) and "//" not in l]
drop = set(sys.argv[3:]); lines = s.split("\n"); at = {l.split("|")[0]: i for i, l in enumerate(lines) if l.count("|") == 3}
end = len(lines) - 1 - lines[::-1].index('"""'); new = []
for l in theirs:
    k = l.split("|")[0]
    if k in drop: continue
    if k not in at: new.append(l)
    elif lines[at[k]] != l: print("differs:", lines[at[k]], "<->", l)
lines[end:end] = new
lines = [l for l in lines if l.split("|")[0] not in drop or l.count("|") != 3]
out.write_text("\n".join(lines), encoding="utf-8", newline="\n"); print("added", len(new))
