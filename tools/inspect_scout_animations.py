#!/usr/bin/env python3
"""Inspect animation descriptors and sequences in the Scout Source MDL archive."""
import json
import struct
import zipfile
from pathlib import Path

ARCHIVE = Path("assets/scout_source/Scout.zip")
MEMBER = "Animations/scout_animations.mdl"
OUT = Path("scout-animation-inspection")
OUT.mkdir(exist_ok=True)

def i32(data, off):
    return struct.unpack_from("<i", data, off)[0]

def u16(data, off):
    return struct.unpack_from("<H", data, off)[0]

def f32(data, off):
    return struct.unpack_from("<f", data, off)[0]

def cstr(data, off):
    if off < 0 or off >= len(data):
        return ""
    end = data.find(b"\\0", off)
    if end < 0:
        end = len(data)
    return data[off:end].decode("ascii", errors="replace")

with zipfile.ZipFile(ARCHIVE) as zf:
    data = zf.read(MEMBER)

if len(data) < 400 or data[:4] != b"IDST":
    raise SystemExit("Animation MDL is missing, truncated, or has no IDST signature")

version = i32(data, 4)
checksum = i32(data, 8)
declared_length = i32(data, 76)
if declared_length != len(data):
    raise SystemExit(f"MDL length mismatch: header={declared_length}, actual={len(data)}")

num_bones, bone_index = i32(data, 156), i32(data, 160)
num_anims, anim_index = i32(data, 180), i32(data, 184)
num_seqs, seq_index = i32(data, 188), i32(data, 192)

ANIM_SIZE = 100
SEQ_SIZE = 212
for label, count, offset, size in (
    ("bones", num_bones, bone_index, 216),
    ("animations", num_anims, anim_index, ANIM_SIZE),
    ("sequences", num_seqs, seq_index, SEQ_SIZE),
):
    if count < 0 or count > 100000 or offset < 0 or offset + count * size > len(data):
        raise SystemExit(f"Invalid {label} table: count={count}, offset={offset}, record_size={size}")

animations = []
for n in range(num_anims):
    o = anim_index + n * ANIM_SIZE
    name_rel = i32(data, o + 4)
    fps = f32(data, o + 8)
    frames = i32(data, o + 16)
    animblock = i32(data, o + 52)
    animdata_rel = i32(data, o + 56)
    num_ik = i32(data, o + 60)
    section_index = i32(data, o + 80)
    section_frames = i32(data, o + 84)
    animations.append({
        "index": n,
        "name": cstr(data, o + name_rel),
        "fps": fps,
        "frames": frames,
        "duration_seconds": round(max(0, frames - 1) / fps, 4) if fps > 0 else None,
        "animblock": animblock,
        "animdata_offset_relative_to_descriptor": animdata_rel,
        "num_ik_rules": num_ik,
        "section_index": section_index,
        "section_frames": section_frames,
    })

sequences = []
for n in range(num_seqs):
    o = seq_index + n * SEQ_SIZE
    label_rel = i32(data, o + 4)
    activity_rel = i32(data, o + 8)
    num_blends = i32(data, o + 56)
    blend_rel = i32(data, o + 60)
    groups = [i32(data, o + 68), i32(data, o + 72)]
    blend_indices = []
    if 0 < num_blends <= 4096 and blend_rel > 0 and o + blend_rel + num_blends * 2 <= len(data):
        blend_indices = [u16(data, o + blend_rel + j * 2) for j in range(num_blends)]
    sequences.append({
        "index": n,
        "label": cstr(data, o + label_rel),
        "activity_name": cstr(data, o + activity_rel),
        "flags": i32(data, o + 12),
        "activity_id": i32(data, o + 16),
        "num_events": i32(data, o + 24),
        "num_blends": num_blends,
        "blend_group_size": groups,
        "blend_animation_indices": blend_indices,
    })

report = {
    "archive": str(ARCHIVE),
    "member": MEMBER,
    "file_size": len(data),
    "magic": data[:4].decode("ascii"),
    "mdl_version": version,
    "checksum": checksum,
    "declared_length": declared_length,
    "bone_count": num_bones,
    "animation_count": num_anims,
    "sequence_count": num_seqs,
    "animations": animations,
    "sequences": sequences,
}
(OUT / "scout_animation_report.json").write_text(json.dumps(report, indent=2) + "\\n")
lines = [
    "# Scout animation MDL inspection",
    "",
    f"- MDL version: {version}",
    f"- File size: {len(data):,} bytes",
    f"- Checksum: {checksum}",
    f"- Bones: {num_bones}",
    f"- Animation descriptors: {num_anims}",
    f"- Sequence descriptors: {num_seqs}",
    "",
    "## Animation descriptors",
]
for a in animations:
    lines.append(f"- **{a['name']}** — {a['frames']} frames at {a['fps']} FPS; duration {a['duration_seconds']} s; animblock {a['animblock']}; anim data offset {a['animdata_offset_relative_to_descriptor']}.")
lines += ["", "## Sequences"]
for q in sequences:
    lines.append(f"- **{q['label']}** — activity '{q['activity_name']}'; blends {q['num_blends']}; animation indices {q['blend_animation_indices']}.")
(OUT / "README.md").write_text("\\n".join(lines) + "\\n")
print("\\n".join(lines))
