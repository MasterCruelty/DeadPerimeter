// Ogg Vorbis clean-up: rewrites the comment header with an empty vendor
// string and no tags (the encoder writes its own name there) and gives
// the stream a fixed serial number, so a file holds the sound and
// nothing else and the same sound always makes the same bytes.

const CRC = new Uint32Array(256);
for (let i = 0; i < 256; i++) {
  let r = i << 24;
  for (let k = 0; k < 8; k++) r = r & 0x80000000 ? (r << 1) ^ 0x04c11db7 : r << 1;
  CRC[i] = r >>> 0;
}
const crc32 = b => {
  let c = 0;
  for (let i = 0; i < b.length; i++) c = ((c << 8) ^ CRC[((c >>> 24) ^ b[i]) & 0xff]) >>> 0;
  return c >>> 0;
};

export function readPages(buf) {
  const pages = [];
  let i = 0;
  while (i < buf.length) {
    if (buf.toString('latin1', i, i + 4) !== 'OggS') throw new Error(`bad Ogg page at ${i}`);
    const n = buf[i + 26];
    const lace = [...buf.subarray(i + 27, i + 27 + n)];
    const size = lace.reduce((a, b) => a + b, 0);
    const start = i + 27 + n;
    pages.push({ type: buf[i + 5], granule: buf.readBigInt64LE(i + 6), lace, data: buf.subarray(start, start + size) });
    i = start + size;
  }
  return pages;
}

function page(type, granule, serial, seq, lace, data) {
  const h = Buffer.alloc(27 + lace.length);
  h.write('OggS', 0, 'latin1'); h[4] = 0; h[5] = type;
  h.writeBigInt64LE(granule, 6); h.writeUInt32LE(serial, 14); h.writeUInt32LE(seq, 18);
  h.writeUInt32LE(0, 22); h[26] = lace.length;
  Buffer.from(lace).copy(h, 27);
  const p = Buffer.concat([h, data]);
  p.writeUInt32LE(crc32(p), 22);
  return p;
}

// Packets laid out on pages of at most 255 lacing values.
function paginate(packets, serial, seq0, firstType) {
  const out = [];
  let lace = [], data = [], seq = seq0, cont = false;
  const flush = (granule, done) => {
    out.push(page((cont ? 1 : 0) | (seq === 0 ? 2 : 0) | firstType, granule, serial, seq++, lace, Buffer.concat(data)));
    cont = !done; lace = []; data = [];
  };
  for (const p of packets) {
    let off = 0;
    for (;;) {
      const n = Math.min(255, p.length - off);
      lace.push(n); data.push(p.subarray(off, off + n)); off += n;
      if (n < 255) break;
      if (lace.length === 255) flush(-1n, false);
    }
    if (lace.length === 255) flush(0n, true);
  }
  if (lace.length) flush(0n, true);
  return out;
}

export function cleanVorbis(buf, serial = 0x44504131) {
  const pages = readPages(buf);
  // Gather the three header packets.
  const packets = [];
  let cur = [], pi = 0;
  for (; pi < pages.length && packets.length < 3; pi++) {
    const pg = pages[pi];
    let off = 0;
    for (const l of pg.lace) {
      cur.push(pg.data.subarray(off, off + l)); off += l;
      if (l < 255) { packets.push(Buffer.concat(cur)); cur = []; if (packets.length === 3 && off !== pg.data.length) throw new Error('audio shares the header page'); }
    }
  }
  if (packets.length < 3 || packets[1][0] !== 3) throw new Error('not a Vorbis stream');
  const comment = Buffer.from([3, 0x76, 0x6f, 0x72, 0x62, 0x69, 0x73, 0, 0, 0, 0, 0, 0, 0, 0, 1]);
  const head = [
    ...paginate([packets[0]], serial, 0, 0),
  ];
  const rest = paginate([comment, packets[2]], serial, head.length, 0);
  const out = [...head, ...rest];
  let seq = out.length;
  for (; pi < pages.length; pi++) {
    const pg = pages[pi];
    out.push(page(pg.type & ~2, pg.granule, serial, seq++, pg.lace, pg.data));
  }
  return Buffer.concat(out);
}

// What a Vorbis file says about itself: vendor string and tags.
export function vorbisTags(buf) {
  const d = Buffer.concat(readPages(buf).slice(1, 3).map(p => p.data));
  if (d[0] !== 3) return null;
  let off = 7;
  const vl = d.readUInt32LE(off); off += 4;
  const vendor = d.toString('utf8', off, off + vl); off += vl;
  const n = d.readUInt32LE(off); off += 4;
  const tags = [];
  for (let i = 0; i < n; i++) { const l = d.readUInt32LE(off); off += 4; tags.push(d.toString('utf8', off, off + l)); off += l; }
  return { vendor, tags };
}

// True when every page's checksum is right.
export function crcOk(buf) {
  let i = 0;
  while (i < buf.length) {
    const n = buf[i + 26], size = [...buf.subarray(i + 27, i + 27 + n)].reduce((a, b) => a + b, 0);
    const p = Buffer.from(buf.subarray(i, i + 27 + n + size));
    const want = p.readUInt32LE(22);
    p.writeUInt32LE(0, 22);
    if (crc32(p) !== want) return false;
    i += 27 + n + size;
  }
  return true;
}
