"""Copy a raw evidence pack to a committable folder with this PC's identifiers replaced.

A first, script-sized version of plan 01's V1 scrub tool.

    python -I scripts/scrub-fixtures.py fixtures/raw/2026-12-18 fixtures/2026-12-18 fixtures/raw/scrub-ids.json

- The ids file comes from collect-scrub-ids.ps1 and stays in fixtures/raw/ (gitignored).
- Each text file keeps its encoding (UTF-16 with BOM, UTF-8 with or without BOM, or ANSI)
  and its line endings. Binary files such as EVTX logs are skipped and listed.
- Replacements are consistent across files: the same MAC always becomes the same placeholder.
- Exits non-zero if any identifier from the ids file is still present in the output.
"""
import json
import os
import re
import sys

SKIP_EXT = {'.evtx', '.etl', '.dmp', '.zip', '.exe', '.sys', '.dll'}


def read(path):
    b = open(path, 'rb').read()
    if b[:2] == b'\xff\xfe':
        return b[2:].decode('utf-16-le'), 'utf-16-le', b'\xff\xfe'
    if b[:3] == b'\xef\xbb\xbf':
        return b[3:].decode('utf-8'), 'utf-8', b'\xef\xbb\xbf'
    try:
        return b.decode('utf-8'), 'utf-8', b''
    except UnicodeDecodeError:
        return b.decode('cp1252', 'replace'), 'cp1252', b''


def build_rules(ids):
    lit = []  # (literal, placeholder)

    def add(v, ph):
        v = str(v or '').strip()
        if len(v) >= 4:
            lit.append((v, ph))

    add(ids.get('user'), 'USER')
    add(ids.get('computer'), 'THISPC')
    add(ids.get('bios_serial'), 'BIOS-SERIAL')
    add(ids.get('board_serial'), 'BOARD-SERIAL')
    add(ids.get('system_uuid'), '00000000-0000-0000-0000-000000000000')
    add(ids.get('product_id'), 'PRODUCT-ID')
    add(ids.get('registered_owner'), 'OWNER')
    for i, v in enumerate(ids.get('disk_serials') or [], 1):
        add(v, f'DISK{i}-SERIAL')
    for i, v in enumerate(ids.get('mem_serials') or [], 1):
        add(v, f'DIMM{i}-SERIAL')
    for i, v in enumerate(ids.get('ips') or [], 1):
        add(v, f'192.0.2.{i}' if '.' in str(v) else f'2001:db8::{i}')
    for i, v in enumerate(ids.get('vol_serials') or [], 1):
        add(v, f'VOLSER{i}')
    for g in ids.get('gpu') or []:
        parts = [p.strip() for p in str(g).split(',')]
        if parts:
            add(parts[0], 'GPU-00000000-0000-0000-0000-000000000000')
        if len(parts) > 1:
            add(parts[1], 'GPU-SERIAL')
    for i, m in enumerate(ids.get('macs') or [], 1):
        add(str(m).replace(':', '').replace('-', ''), f'02000000{i:04X}')
    lit.sort(key=lambda x: -len(x[0]))  # longest first
    # Leftovers a human or agent review found in the scrubbed output (crash-report IDs, NVMe EUI64,
    # volume GUIDs, other account names): [["exact text", "placeholder"], ...] in the ids file, kept
    # with it in fixtures/raw/. They are matched against the output of the rules above, so they run
    # last: a version-1 GUID, for example, embeds the MAC address and only looks like this after the
    # MAC rule has run.
    extra = [(str(v), str(ph)) for v, ph in ids.get('extra') or [] if len(str(v).strip()) >= 8]
    return lit + sorted(extra, key=lambda x: -len(x[0]))


MAC_RX = re.compile(r'\b(?:[0-9A-Fa-f]{2}([:-])){5}[0-9A-Fa-f]{2}\b')
SID_RX = re.compile(r'S-1-5-21-\d+-\d+-\d+(?=-\d+|\b)')
EMAIL_RX = re.compile(r'[\w.+-]+@[\w-]+\.[A-Za-z][\w.-]*')
# Browser auto-start entries carry a hash of the profile path, which contains the user name.
AUTOLAUNCH_RX = re.compile(r'(AutoLaunch_)[0-9A-Fa-f]{32}')


def scrub(text, lit, macmap):
    def mac(m):
        key = re.sub(r'[:-]', '', m.group(0)).upper()
        if key not in macmap:
            macmap[key] = f'02-00-00-00-{len(macmap) // 256:02X}-{len(macmap) % 256:02X}'
        return macmap[key].replace('-', m.group(1))
    text = MAC_RX.sub(mac, text)
    text = SID_RX.sub('S-1-5-21-0-0-0', text)
    text = EMAIL_RX.sub('owner@example.com', text)
    text = AUTOLAUNCH_RX.sub(r'\1PROFILE-HASH', text)
    for v, ph in lit:
        text = re.sub(re.escape(v), lambda _m, ph=ph: ph, text, flags=re.I)  # placeholder used literally
    return text


def main(src, dst, ids_path):
    ids = json.load(open(ids_path, encoding='utf-8-sig'))
    lit = build_rules(ids)
    macmap, skipped, written, leaks = {}, [], 0, []
    for dp, _, files in os.walk(src):
        for f in sorted(files):
            p = os.path.join(dp, f)
            rel = os.path.relpath(p, src)
            if os.path.splitext(f)[1].lower() in SKIP_EXT or f.lower() == 'scrub-ids.json':
                skipped.append(rel)
                continue
            text, enc, bom = read(p)
            out = scrub(text, lit, macmap)
            q = os.path.join(dst, rel)
            os.makedirs(os.path.dirname(q), exist_ok=True)
            with open(q, 'wb') as fh:
                fh.write(bom + out.encode(enc, 'replace'))
            written += 1
            low = out.lower()
            leaks += [(rel, ph) for v, ph in lit if v.lower() in low]
    print(f'written {written} files to {dst}; {len(macmap)} distinct MACs replaced')
    for s in skipped:
        print('skipped (binary or ids file):', s)
    if leaks:
        for rel, ph in leaks:
            print('LEAK', rel, ph)
        sys.exit(1)
    print('no identifier from the ids file remains')


if __name__ == '__main__':
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])
