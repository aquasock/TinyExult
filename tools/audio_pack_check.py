#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Read Exult's audio packs on the host and report their formats.

Closes the host side of GAP-006: which formats are Exult's digital music and
sound-effect packs, and do the music tracks fit MiSTer-Phosphor's fabric
Vorbis decoder profile.

    tools/audio_pack_check.py DIR [DIR ...]

DIR is an Exult data directory: it holds `music/*.ogg` (the Digital Music
pack) and, beside it, the SFX Flex packs `jmsfx.flx`, `jmsisfx.flx`,
`sqsfxbg.flx` and `sqsfxsi.flx`.  It may also be the extracted
`exult_audio.zip` itself.  Missing packs are reported, not an error.

Two independent readers, no third-party modules:

  * Ogg: pages are unframed into packets and the three Vorbis header packets
    are parsed -- identification (channels, rate, block sizes) and setup
    (codebooks, floors, residues, mappings, modes).  The per-file verdict is
    against the limits enforced in
    MiSTer-Phosphor rtl/audio/vorbis/vorbis_header_parser.sv and
    vorbis_setup_codebooks.sv / vorbis_audio_decoder.sv:
    channels must be exactly 2, rate 44100 or 48000, blocksize_0 exponent
    >= 6, blocksize_1 exponent in [blocksize_0, 11], one submap per mapping,
    codebook dimensions 1..64 with entries*dimensions <= 8192, floors,
    residues and mappings <= 8 each, no time domain transforms, mapping type
    0, no reserved bits set.

  * Flex (files/Flex.h, FLEX_HEADER_LEN 128, two uint32 per entry): each
    entry is sniffed as WAV (RIFF) or VOC (Creative Voice File), the same
    order as Pentagram::AudioSample::createAudioSample.  WAV fields come
    from the `fmt ` chunk; VOC rates from its extended-info blocks.

The script reads only; it writes nothing.  Exit status is 0 when every Ogg
track fits, 1 when one does not, 2 on a usage or read error.
"""
import sys
import os
import struct
import glob


# ---- Ogg ---------------------------------------------------------------

def ogg_packets(data):
    """Return the packet list of an Ogg stream (Vorbis packets are small)."""
    packets = []
    cur = bytearray()
    pos = 0
    n = len(data)
    while pos + 27 <= n:
        if data[pos:pos + 4] != b'OggS':
            pos += 1
            continue
        nseg = data[pos + 26]
        seg = data[pos + 27:pos + 27 + nseg]
        body = pos + 27 + nseg
        if len(seg) != nseg:
            break
        for s in seg:
            cur += data[body:body + s]
            body += s
            if s < 255:
                packets.append(bytes(cur))
                cur = bytearray()
        pos = body
        if len(packets) >= 3:
            break
    return packets


class Bits:
    """Vorbis bit reader: LSB-first within each byte."""

    def __init__(self, data):
        self.data = data
        self.pos = 0

    def read(self, n):
        v = 0
        for i in range(n):
            byte = self.pos >> 3
            if byte >= len(self.data):
                raise EOFError("packet ended")
            bit = (self.data[byte] >> (self.pos & 7)) & 1
            v |= bit << i
            self.pos += 1
        return v


def ilog(x):
    n = 0
    while x:
        n += 1
        x >>= 1
    return n


def lookup1_values(entries, dimensions):
    if dimensions <= 0 or entries <= 0:
        return 0
    v = int(round(entries ** (1.0 / dimensions)))
    while v > 0 and v ** dimensions > entries:
        v -= 1
    while (v + 1) ** dimensions <= entries:
        v += 1
    return v


def parse_identification(b):
    version = b.read(32)
    channels = b.read(8)
    rate = b.read(32)
    br_max = b.read(32)
    br_nom = b.read(32)
    br_min = b.read(32)
    bs = b.read(8)
    framing = b.read(1)
    return {
        "version": version, "channels": channels, "rate": rate,
        "bitrate_nominal": br_nom, "blocksize_0": 1 << (bs & 0xf),
        "blocksize_1": 1 << (bs >> 4), "bs0_exp": bs & 0xf,
        "bs1_exp": bs >> 4, "framing": framing,
    }


def parse_setup(pkt, ident_channels=2):
    """Parse as much of the setup header as the profile needs."""
    b = Bits(pkt[7:])           # skip 0x05 'vorbis'
    out = {"codebooks": [], "floor_types": [], "residue_types": [],
           "submaps": [], "modes": [], "problems": []}

    nbooks = b.read(8) + 1
    for _ in range(nbooks):
        if b.read(24) != 0x564342:
            raise ValueError("codebook sync lost")
        dims = b.read(16)
        entries = b.read(24)
        ordered = b.read(1)
        if ordered:
            b.read(5)
            num = 0
            while num < entries:
                b.read(5)
                num += b.read(ilog(entries - num))
        else:
            sparse = b.read(1)
            for _ in range(entries):
                if sparse and not b.read(1):
                    continue
                b.read(5)
        lookup = b.read(4)
        mult = 0
        if lookup in (1, 2):
            b.read(32)
            b.read(32)
            value_bits = b.read(4) + 1
            b.read(1)
            mult = lookup1_values(entries, dims) if lookup == 1 else entries * dims
            for _ in range(mult):
                b.read(value_bits)
        out["codebooks"].append({"dims": dims, "entries": entries,
                                 "lookup": lookup, "multiplicands": mult})

    for _ in range(b.read(6) + 1):        # time domain transforms
        if b.read(16) != 0:
            out["problems"].append("time transform")

    nfloor = b.read(6) + 1
    for _ in range(nfloor):
        ftype = b.read(16)
        out["floor_types"].append(ftype)
        if ftype == 0:
            b.read(8); b.read(16); b.read(16)
            ampbits = b.read(6)
            if ampbits == 0:
                out["problems"].append("floor0 amplitude_bits 0")
            b.read(8)
            for _ in range(b.read(4) + 1):
                b.read(8)
        elif ftype == 1:
            parts = b.read(5)
            classes = [b.read(4) for _ in range(parts)]
            maxclass = max(classes) if classes else -1
            cdims = []
            for _ in range(maxclass + 1):
                cdim = b.read(3) + 1
                sub = b.read(2)
                if sub:
                    b.read(8)      # masterbook
                for _ in range(1 << sub):
                    b.read(8)      # subclass books
                cdims.append(cdim)
            b.read(2)              # multiplier - 1
            rangebits = b.read(4)  # one for all X values
            for c in classes:
                for _ in range(cdims[c]):
                    b.read(rangebits)
        else:
            out["problems"].append("floor type %d" % ftype)

    nres = b.read(6) + 1
    for _ in range(nres):
        rtype = b.read(16)
        out["residue_types"].append(rtype)
        b.read(24)             # begin
        b.read(24)             # end
        b.read(24)             # partition size - 1
        nclass = b.read(6) + 1
        b.read(8)              # classbook
        stages = 0
        for _ in range(nclass):
            cascade = b.read(3)      # low 3 bits of the cascade
            if b.read(1):
                cascade |= b.read(5) << 3
            stages += bin(cascade).count("1")
        for _ in range(stages):      # one book per set cascade stage
            b.read(8)

    nmap = b.read(6) + 1
    for _ in range(nmap):
        mtype = b.read(16)
        if mtype != 0:
            out["problems"].append("mapping type %d" % mtype)
        if b.read(1):
            submaps = b.read(4) + 1
        else:
            submaps = 1
        out["submaps"].append(submaps)
        if b.read(1):                    # coupling steps
            steps = b.read(8) + 1
            for _ in range(steps):
                b.read(ilog(ident_channels - 1))
                b.read(ilog(ident_channels - 1))
        if b.read(2) != 0:
            out["problems"].append("mapping reserved bits")
        if submaps > 1:
            for _ in range(ident_channels):
                b.read(4)                # channel mux list
        if mtype == 0:
            for _ in range(submaps):
                b.read(8); b.read(8); b.read(8)

    nmode = b.read(6) + 1
    for _ in range(nmode):
        blockflag = b.read(1)
        if b.read(16) != 0 or b.read(16) != 0:
            out["problems"].append("mode window/transform type")
        mapping = b.read(8)
        if mapping >= nmap:
            out["problems"].append("mode mapping out of range")
        out["modes"].append((blockflag, mapping))
    if not b.read(1):
        out["problems"].append("setup framing bit clear")

    out["floor_count"] = nfloor
    out["residue_count"] = nres
    out["mapping_count"] = nmap
    out["mode_count"] = nmode
    return out


def check_profile(ident, setup):
    """The limits the fabric decoder enforces; a list of failures."""
    bad = []
    if ident["channels"] != 2:
        bad.append("channels %d (decoder requires exactly 2)"
                   % ident["channels"])
    if ident["rate"] not in (44100, 48000):
        bad.append("rate %d (decoder requires 44100 or 48000)" % ident["rate"])
    if ident["bs0_exp"] < 6:
        bad.append("blocksize_0 2^%d (needs exponent >= 6)" % ident["bs0_exp"])
    if ident["bs1_exp"] > 11 or ident["bs1_exp"] < ident["bs0_exp"]:
        bad.append("blocksize_1 2^%d (needs %d..11)"
                   % (ident["bs1_exp"], ident["bs0_exp"]))
    if setup is None:
        bad.append("setup header unreadable")
        return bad
    if any(s != 1 for s in setup["submaps"]):
        bad.append("mapping submaps %s (decoder requires 1)"
                   % sorted(set(setup["submaps"])))
    for i, cb in enumerate(setup["codebooks"]):
        if cb["dims"] < 1 or cb["dims"] > 64:
            bad.append("codebook %d dimensions %d (needs 1..64)" % (i, cb["dims"]))
        if cb["entries"] * cb["dims"] > 8192:
            bad.append("codebook %d entries*dimensions %d (needs <= 8192)"
                       % (i, cb["entries"] * cb["dims"]))
    for name, key in (("floors", "floor_count"), ("residues", "residue_count"),
                      ("mappings", "mapping_count")):
        if setup[key] > 8:
            bad.append("%s %d (needs <= 8)" % (name, setup[key]))
    for p in setup["problems"]:
        bad.append(p)
    return bad


def read_ogg(path):
    with open(path, "rb") as f:
        data = f.read()
    pkts = ogg_packets(data)
    if not pkts or pkts[0][:7] != b"\x01vorbis":
        raise ValueError("no Vorbis identification header")
    ident = parse_identification(Bits(pkts[0][7:]))
    setup = None
    if len(pkts) >= 3 and pkts[2][:7] == b"\x05vorbis":
        try:
            setup = parse_setup(pkts[2], ident["channels"])
        except (EOFError, ValueError) as e:
            setup = None
            ident["setup_error"] = str(e)
    return ident, setup


# ---- Flex --------------------------------------------------------------

def voice_rate(buf):
    """Sample rate from a VOC file's extended-info blocks, or None."""
    if buf[:19] != b"Creative Voice File":
        return None
    off = struct.unpack_from("<H", buf, 20)[0]
    n = len(buf)
    while off + 4 <= n:
        btype = buf[off]
        blen = struct.unpack_from("<I", buf, off + 1)[0] & 0xffffff
        if btype == 0x08 and blen >= 16:
            rate = struct.unpack_from("<I", buf, off + 4 + 12)[0] >> 16
            return rate
        if btype == 0x00:
            break
        off += 1 + 3 + blen
    return None


def read_flex(path):
    with open(path, "rb") as f:
        data = f.read()
    if len(data) < 128:
        raise ValueError("shorter than a flex header")
    if struct.unpack_from("<I", data, 80)[0] != 0xffff1a00:
        raise ValueError("not a flex file")
    count = struct.unpack_from("<I", data, 84)[0]
    entries = []
    for i in range(count):
        off, size = struct.unpack_from("<II", data, 128 + 8 * i)
        entries.append((off, size))
    return entries, data


def describe_entry(buf):
    if buf[:4] == b"RIFF":
        if buf[8:12] != b"WAVE":
            return {"kind": "RIFF/" + buf[8:12].decode("latin-1", "replace")}
        off = 12
        fmt = None
        while off + 8 <= len(buf):
            cid = buf[off:off + 4]
            csz = struct.unpack_from("<I", buf, off + 4)[0]
            if cid == b"fmt ":
                layout, ch, rate = struct.unpack_from("<HHI", buf, off + 8)
                bits = struct.unpack_from("<H", buf, off + 8 + 14)[0]
                fmt = {"kind": "WAV", "layout": layout, "channels": ch,
                       "rate": rate, "bits": bits}
                break
            off += 8 + csz + (csz & 1)
        return fmt or {"kind": "WAV without fmt chunk"}
    if buf[:19] == b"Creative Voice File":
        return {"kind": "VOC", "rate": voice_rate(buf)}
    return {"kind": "other:" + buf[:4].hex()}


# ---- report ------------------------------------------------------------

def main(argv):
    dirs = argv[1:]
    if not dirs:
        print(__doc__)
        return 2
    fails = 0
    for root in dirs:
        if not os.path.isdir(root):
            print("%s: not a directory" % root, file=sys.stderr)
            return 2

        oggs = sorted(glob.glob(os.path.join(root, "music", "*.ogg")))
        if not oggs:
            oggs = sorted(glob.glob(os.path.join(root, "*.ogg")))
        print("== %s: %d Ogg track(s)" % (root, len(oggs)))
        rates = {}
        for p in oggs:
            name = os.path.basename(p)
            try:
                ident, setup = read_ogg(p)
            except (OSError, ValueError, EOFError) as e:
                print("  %-14s unreadable: %s" % (name, e))
                fails += 1
                continue
            bad = check_profile(ident, setup)
            key = (ident["channels"], ident["rate"],
                   ident["blocksize_0"], ident["blocksize_1"])
            rates[key] = rates.get(key, 0) + 1
            detail = "%d ch, %d Hz, blocks %d/%d" % (
                ident["channels"], ident["rate"],
                ident["blocksize_0"], ident["blocksize_1"])
            if setup is not None:
                detail += ", %d books, %d floor(s) %s, %d residue(s) %s, %d map(s), %d mode(s)" % (
                    len(setup["codebooks"]), setup["floor_count"],
                    setup["floor_types"], setup["residue_count"],
                    setup["residue_types"], setup["mapping_count"],
                    setup["mode_count"])
            if bad:
                fails += 1
                print("  %-14s FAIL  %s" % (name, detail))
                for x in bad:
                    print("  %-14s       %s" % ("", x))
            else:
                print("  %-14s fits  %s" % (name, detail))
        if rates:
            print("  -- identification headers seen:")
            for (ch, rate, b0, b1), n in sorted(rates.items()):
                print("     %d ch %d Hz blocks %d/%d: %d track(s)" % (ch, rate, b0, b1, n))

        for flx in ("sqsfxbg.flx", "sqsfxsi.flx", "jmsfx.flx", "jmsisfx.flx"):
            path = os.path.join(root, flx)
            if not os.path.exists(path):
                print("== %s: absent" % flx)
                continue
            try:
                entries, data = read_flex(path)
            except (OSError, ValueError) as e:
                print("== %s: unreadable: %s" % (flx, e))
                continue
            seen = {}
            for off, size in entries:
                d = describe_entry(data[off:off + size])
                k = (d.get("kind"), d.get("channels"), d.get("rate"),
                     d.get("bits"), d.get("layout"))
                seen[k] = seen.get(k, 0) + 1
            print("== %s: %d entries, %d bytes" % (flx, len(entries), len(data)))
            for (kind, ch, rate, bits, layout), n in sorted(
                    seen.items(), key=lambda kv: -kv[1]):
                if kind == "WAV":
                    extra = ", %d ch, %d Hz, %d bit, layout %d" % (ch, rate, bits, layout)
                elif kind == "VOC":
                    extra = "" if rate is None else (", %d Hz" % rate)
                else:
                    extra = ""
                print("   %-6s x%-4d %s%s" % (kind, n, "", extra))

    return 0 if fails == 0 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
