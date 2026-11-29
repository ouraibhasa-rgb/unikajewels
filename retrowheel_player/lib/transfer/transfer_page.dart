import 'dart:convert';

/// The upload page served to a computer's browser. Self-contained (no
/// external requests). Uses a streaming SHA-256 so files of any size are
/// checked without loading them into memory (browsers disable their
/// built-in crypto on plain-HTTP pages).
String transferPageHtml(String deviceName) {
  final name = const HtmlEscape().convert(deviceName);
  return '''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Send music to $name</title>
<style>
:root{--bg:#030A18;--fg:#F3EEE4;--muted:#B9B4AA;--accent:#FF7A1A;--card:#0C1528;--line:#22304d;--bad:#ff8a80;--ok:#9be29b}
@media (prefers-color-scheme: light){:root{--bg:#F6F3EE;--fg:#141821;--muted:#4C5565;--accent:#B44D00;--card:#fff;--line:#D9D3C8;--bad:#b00020;--ok:#1b5e20}}
body{margin:0;background:var(--bg);color:var(--fg);font:16px/1.5 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
main{max-width:720px;margin:0 auto;padding:16px}
h1{font-size:1.5rem}.card{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:16px;margin:12px 0}
input[type=text]{font-size:1.4rem;letter-spacing:.3em;width:9em;padding:6px;border-radius:8px;border:1px solid var(--line);background:var(--bg);color:var(--fg)}
button,label.btn{font:inherit;background:var(--accent);color:#fff;border:0;border-radius:8px;padding:8px 14px;cursor:pointer}
button.secondary{background:transparent;color:var(--fg);border:1px solid var(--line)}
:focus-visible{outline:3px solid var(--accent);outline-offset:2px}
#drop{border:2px dashed var(--line);border-radius:12px;padding:24px;text-align:center}
#drop.over{border-color:var(--accent)}
.file{display:grid;grid-template-columns:1fr auto;gap:4px 8px;padding:8px 0;border-bottom:1px solid var(--line)}
progress{width:100%;height:10px}.muted{color:var(--muted);font-size:.9rem}.bad{color:var(--bad)}.ok{color:var(--ok)}
[hidden]{display:none!important}
</style></head><body><main>
<h1>Send music to $name</h1>
<p class="muted">This page works only while the Transfer screen is open on $name. Files travel over your local network; they are checked on arrival but the connection is not encrypted.</p>
<div class="card" id="codeCard">
<label for="code"><strong>Approval code</strong> (shown on $name)</label><br>
<input id="code" type="text" inputmode="numeric" autocomplete="one-time-code" maxlength="7" aria-describedby="codeMsg">
<button id="go">Continue</button>
<p id="codeMsg" role="status" class="muted"></p>
</div>
<div class="card" id="pick" hidden>
<div id="drop"><p>Drop music files here, or</p>
<label class="btn" for="files">Choose files</label>
<input id="files" type="file" multiple accept="audio/*,video/*,.m4b,.flac,.opus,.ape,.wv,.mka,.mkv" hidden>
<p class="muted">Up to 4 GB per file. Copy-protected (DRM) files are not supported.</p></div>
</div>
<div class="card" id="listCard" hidden><h2 style="margin-top:0">Files</h2><div id="list" aria-live="polite"></div></div>
</main>
<script>
"use strict";
const base = location.pathname.endsWith("/") ? location.pathname : location.pathname + "/";
let key = null, chunk = 4194304;
const \$ = id => document.getElementById(id);
// ---- streaming SHA-256 (FIPS 180-4) ----
const K = new Uint32Array([0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2]);
class Sha256 {
  constructor(){this.h=new Uint32Array([0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19]);this.buf=new Uint8Array(64);this.n=0;this.len=0;this.w=new Uint32Array(64);}
  block(b,o){const w=this.w,h=this.h;for(let i=0;i<16;i++)w[i]=(b[o+4*i]<<24)|(b[o+4*i+1]<<16)|(b[o+4*i+2]<<8)|b[o+4*i+3];
    for(let i=16;i<64;i++){const a=w[i-15],c=w[i-2];const s0=((a>>>7)|(a<<25))^((a>>>18)|(a<<14))^(a>>>3);const s1=((c>>>17)|(c<<15))^((c>>>19)|(c<<13))^(c>>>10);w[i]=(w[i-16]+s0+w[i-7]+s1)|0;}
    let A=h[0],B=h[1],C=h[2],D=h[3],E=h[4],F=h[5],G=h[6],H=h[7];
    for(let i=0;i<64;i++){const S1=((E>>>6)|(E<<26))^((E>>>11)|(E<<21))^((E>>>25)|(E<<7));const ch=(E&F)^(~E&G);const t1=(H+S1+ch+K[i]+w[i])|0;const S0=((A>>>2)|(A<<30))^((A>>>13)|(A<<19))^((A>>>22)|(A<<10));const mj=(A&B)^(A&C)^(B&C);const t2=(S0+mj)|0;H=G;G=F;F=E;E=(D+t1)|0;D=C;C=B;B=A;A=(t1+t2)|0;}
    h[0]+=A;h[1]+=B;h[2]+=C;h[3]+=D;h[4]+=E;h[5]+=F;h[6]+=G;h[7]+=H;}
  update(d){let i=0;this.len+=d.length;if(this.n){while(this.n<64&&i<d.length)this.buf[this.n++]=d[i++];if(this.n===64){this.block(this.buf,0);this.n=0;}}
    for(;i+64<=d.length;i+=64)this.block(d,i);while(i<d.length)this.buf[this.n++]=d[i++];}
  hex(){const bits=this.len*8;this.update(new Uint8Array([0x80]));while(this.n!==56)this.update(new Uint8Array([0]));const l=new Uint8Array(8);let hi=Math.floor(bits/4294967296),lo=bits>>>0;
    for(let i=0;i<4;i++){l[3-i]=(hi>>>(8*i))&255;l[7-i]=(lo>>>(8*i))&255;}this.update(l);return Array.from(this.h,x=>(x>>>0).toString(16).padStart(8,"0")).join("");}
}
window.Sha256 = Sha256;
// ---- protocol ----
async function call(method, path, params, body) {
  const q = new URLSearchParams(params || {}).toString();
  const r = await fetch(base + path + (q ? "?" + q : ""), {method, body, headers: key ? {"x-rw-key": key} : {"content-type":"application/json"}});
  const j = await r.json().catch(() => ({}));
  if (!r.ok) { const e = new Error(j.error || ("HTTP " + r.status)); e.status = r.status; throw e; }
  return j;
}
\$("go").onclick = async () => {
  try {
    const j = await call("POST", "approve", null, JSON.stringify({code: \$("code").value}));
    key = j.key; chunk = j.chunkBytes || chunk;
    \$("codeCard").hidden = true; \$("pick").hidden = false; \$("listCard").hidden = false;
  } catch (e) { \$("codeMsg").textContent = e.message; \$("codeMsg").className = "bad"; }
};
\$("code").addEventListener("keydown", e => { if (e.key === "Enter") \$("go").click(); });
const queue = []; let running = 0;
function addFiles(list) { for (const f of list) { const row = render(f); queue.push({f, row}); } pump(); }
function render(f) {
  const d = document.createElement("div"); d.className = "file";
  d.innerHTML = '<div><div class="name"></div><progress max="100" value="0" aria-label="progress"></progress><div class="msg muted" role="status"></div></div><div><button class="secondary">Cancel</button></div>';
  d.querySelector(".name").textContent = f.name + " (" + (f.size/1048576).toFixed(1) + " MB)";
  \$("list").appendChild(d); return d;
}
function pump() { while (running < 2 && queue.length) { const it = queue.shift(); running++; send(it).finally(() => { running--; pump(); }); } }
async function send({f, row}) {
  const bar = row.querySelector("progress"), msg = row.querySelector(".msg"), btn = row.querySelector("button");
  let cancelled = false;
  btn.onclick = async () => { cancelled = true; btn.disabled = true; try { await call("POST", "cancel", {name: f.name, size: f.size}); } catch (e) {} msg.textContent = "Cancelled"; };
  const p = {name: f.name, size: f.size};
  try {
    const st = await call("GET", "status", p);
    let off = st.offset || 0;
    const h = new Sha256();
    if (off > 0) { msg.textContent = "Resuming: checking what was already sent…";
      for (let o = 0; o < off; o += chunk) h.update(new Uint8Array(await f.slice(o, Math.min(off, o + chunk)).arrayBuffer())); }
    while (off < f.size) {
      if (cancelled) return;
      const data = new Uint8Array(await f.slice(off, Math.min(f.size, off + chunk)).arrayBuffer());
      h.update(data);
      let tries = 0;
      for (;;) {
        try { const j = await call("PUT", "upload", {...p, offset: off}, data); off = j.offset; break; }
        catch (e) { if (cancelled) return; if (e.status === 409 || ++tries > 3) throw e; msg.textContent = "Connection problem, retrying (" + tries + "/3)…"; await new Promise(r => setTimeout(r, 1500 * tries)); }
      }
      bar.value = Math.round(off / f.size * 100); msg.textContent = Math.round(off / f.size * 100) + "%";
    }
    msg.textContent = "Checking…";
    const j = await call("POST", "finish", {...p, sha256: h.hex()});
    msg.textContent = j.state === "duplicate" ? "Already on $name — skipped" : (j.savedAs && j.savedAs !== f.name ? "Saved as " + j.savedAs : "Saved");
    msg.className = "msg ok"; btn.hidden = true;
  } catch (e) { if (!cancelled) { msg.textContent = e.message; msg.className = "msg bad"; btn.hidden = true; } }
}
\$("files").onchange = e => addFiles(e.target.files);
const drop = \$("drop");
drop.addEventListener("dragover", e => { e.preventDefault(); drop.classList.add("over"); });
drop.addEventListener("dragleave", () => drop.classList.remove("over"));
drop.addEventListener("drop", e => { e.preventDefault(); drop.classList.remove("over"); addFiles(e.dataTransfer.files); });
</script></body></html>''';
}
