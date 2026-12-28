// RETOPOLOGÍA DE LAS ARMAS, paso 2 de 4 (tools/armas/README.md):   node tools/armas/simplificar.mjs <carpeta de exportar> <carpeta con node_modules/meshoptimizer> [error base en mm] [armas…]
// 1) Saca los triángulos que no se ven desde ningún lado (100 vistas; con y sin mira, cargador y corredera). 2) Junta los que sobran, sin mover ningún punto (usa los que
// ya están: la textura sirve igual, y correrla cuenta como error) y sin tocar los bordes entre partes. 3) CONTROL: mide punto por punto contra la original (distancia, textura
// y normal) y busca huecos desde otras 40 vistas; lo que no da se deja como estaba y se repite. 4) Versiones para lejos.
import fs from 'fs'; import path from 'path'; import { pathToFileURL } from 'url'
const [, , DIR, NM, MM = '0.35', ...solo] = process.argv
const { MeshoptSimplifier: SI, MeshoptEncoder: EN } = await import(pathToFileURL(path.join(NM, 'node_modules/meshoptimizer/index.js')).href)
await SI.ready; await EN.ready
const BASE = +MM / 1000, LEJOS = [0.0009, 0.0022, 0.0055, 0.014, 0.035]
const N_NORMAL = 0.0016, N_UV = 0.22            // cuánto vale (en m de error) una normal del todo distinta y una textura corrida entera
const TOL = 0.0005, TOL_UV = 0.0014, TOL_N = 0.6, TOL_A = 1e-6   // control: distancia (m), textura corrida (m sobre la pieza), normal (coseno); si es sólo textura o normal, desde qué superficie se nota (m²)
const ind = JSON.parse(fs.readFileSync(DIR + '/armas.json'))

function leer(id) {
  const b = fs.readFileSync(`${DIR}/${id}.bin`); const ab = b.buffer.slice(b.byteOffset, b.byteOffset + b.length); let o = 0
  const f = n => { const r = new Float32Array(ab, o, n); o += n * 4; return r }, u = n => { const r = new Int32Array(ab, o, n); o += n * 4; return r }
  return ind[id].sup.map(s => ({ v: f(s.v * 3), n: f(s.v * 3), uv: s.uv ? f(s.v * 2) : null, ix: Uint32Array.from(u(s.i)), g: u(s.i / 3) }))
}
// ---------- dibujar: qué triángulo se ve en cada punto, desde una dirección
const vista = (q, n) => { const y = 1 - 2 * (q + 0.5) / n, h = Math.sqrt(1 - y * y), a = q * 2.399963; return [Math.cos(a) * h, y, Math.sin(a) * h] }
class Foto {
  constructor(P, c, R, PX) { this.c = c; this.R = R; this.PX = PX; this.P = P; const n = P.length / 3; this.X = new Float32Array(n); this.Y = new Float32Array(n); this.D = new Float32Array(n); this.Z = new Float32Array(PX * PX); this.Q = new Int32Array(PX * PX) }
  girar(d) {
    const { P, X, Y, D, c, PX } = this, k = PX / (2 * this.R), up = Math.abs(d[1]) > 0.95 ? [1, 0, 0] : [0, 1, 0]
    let x = [up[1] * d[2] - up[2] * d[1], up[2] * d[0] - up[0] * d[2], up[0] * d[1] - up[1] * d[0]]; const l = Math.hypot(...x); x = x.map(e => e / l)
    const w = [d[1] * x[2] - d[2] * x[1], d[2] * x[0] - d[0] * x[2], d[0] * x[1] - d[1] * x[0]]
    for (let i = 0; i < X.length; i++) { const p0 = P[i * 3] - c[0][0], p1 = P[i * 3 + 1] - c[1][0], p2 = P[i * 3 + 2] - c[2][0]
      X[i] = (p0 * x[0] + p1 * x[1] + p2 * x[2]) * k + PX / 2; Y[i] = (p0 * w[0] + p1 * w[1] + p2 * w[2]) * k + PX / 2; D[i] = p0 * d[0] + p1 * d[1] + p2 * d[2] }
  }
  // sin: grupos que no se dibujan · cara 1: también los de espaldas · caja: lo de adentro se recorta (el arma sin cargador, arma_1p_clip)
  sacar(G, sin, cara, caja, vale) {
    const { P, X, Y, D, Z, Q, PX } = this; Z.fill(-9); Q.fill(-1)
    for (let t = 0; t < G.length; t++) {
      if (G[t] & sin || (vale && !vale[t])) continue
      const i = t * 3, x0 = X[i], y0 = Y[i], x1 = X[i + 1], y1 = Y[i + 1], x2 = X[i + 2], y2 = Y[i + 2]; let ar = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
      if (ar === 0 || (cara === 0 && ar > 0)) continue
      const X0 = Math.max(0, Math.ceil(Math.min(x0, x1, x2) - 0.5)), X1 = Math.min(PX - 1, Math.floor(Math.max(x0, x1, x2) - 0.5)), Y0 = Math.max(0, Math.ceil(Math.min(y0, y1, y2) - 0.5)), Y1 = Math.min(PX - 1, Math.floor(Math.max(y0, y1, y2) - 0.5))
      for (let py = Y0; py <= Y1; py++) for (let px = X0; px <= X1; px++) {
        const fx = px + 0.5, fy = py + 0.5, b1 = ((fx - x0) * (y2 - y0) - (x2 - x0) * (fy - y0)) / ar, b2 = ((x1 - x0) * (fy - y0) - (fx - x0) * (y1 - y0)) / ar
        if (b1 < 0 || b2 < 0 || b1 + b2 > 1) continue
        const z = D[i] + (D[i + 1] - D[i]) * b1 + (D[i + 2] - D[i]) * b2, o = py * PX + px
        if (z <= Z[o]) continue
        if (caja) { let dentro = true; for (let k = 0; k < 3 && dentro; k++) { const p = P[i * 3 + k] + (P[i * 3 + 3 + k] - P[i * 3 + k]) * b1 + (P[i * 3 + 6 + k] - P[i * 3 + k]) * b2; dentro = Math.abs(p - caja[0][k]) < caja[1][k] } if (dentro) continue }
        Z[o] = z; Q[o] = t } }
  }
}
const sopa = S => { const T = [], G = []; for (const s of S) { for (const i of s.ix) T.push(s.v[i * 3], s.v[i * 3 + 1], s.v[i * 3 + 2]); for (const g of s.g) G.push(g) } return [Float32Array.from(T), G] }
function casos(G, clip) {                         // [grupos que faltan, recorte]
  const hay = G.reduce((a, g) => a | g, 0), o = [[0]]; if (hay & 3) o.push([3]); if (hay & 4) o.push([4]); if (hay & 8) o.push([8]); if (o.length > 2) o.push([15]); if (clip) o.push([0, clip]); return o
}
const medidas = P => { const c = [0, 1, 2].map(k => { let a = 9, b = -9; for (let i = k; i < P.length; i += 3) { a = Math.min(a, P[i]); b = Math.max(b, P[i]) } return [(a + b) / 2, (b - a) / 2] }); return [c, Math.hypot(...c.map(q => q[1])) * 1.01] }
const px = (R, mm, mx) => Math.round(Math.min(mx, Math.max(500, 2 * R / mm)))
function visibles(P, G, clip) {
  const nt = G.length, ve = new Uint8Array(nt), [c, R] = medidas(P), F = new Foto(P, c, R, px(R, 0.0003, 1500))
  for (let q = 0; q < 100; q++) { F.girar(vista(q, 100))
    for (const [sin, caja] of casos(G, clip)) for (const cara of (caja ? [1] : (q % 2 ? [0] : [0, 1]))) { F.sacar(G, sin, cara, caja); for (let o = 0; o < F.Q.length; o++) if (F.Q[o] >= 0) ve[F.Q[o]] = 1 } }
  // los que tienen sus tres puntos en triángulos que se ven tampoco se sacan: quedarían agujeritos
  const pv = new Set(); for (let t = 0; t < nt; t++) if (ve[t]) for (let j = 0; j < 3; j++) pv.add(cp(P, t * 3 + j))
  for (let t = 0; t < nt; t++) if (!ve[t] && [0, 1, 2].every(j => pv.has(cp(P, t * 3 + j)))) ve[t] = 1
  return ve
}
// Triángulos de la original que en la nueva dejaron un hueco (se ve lo de atrás), desde otras vistas. `o`: 1 = hueco.
function huecos(P, G, P2, G2, clip, ma) {
  const [c, R] = medidas(P), PX = px(R, 0.0005, 900), A = new Foto(P, c, R, PX), B = new Foto(P2, c, R, PX); let n = 0
  for (let q = 0; q < 40; q++) { const d = vista(q, 40), dd = [d[2], d[0], d[1]]; A.girar(dd); B.girar(dd)
    for (const [sin, caja] of casos(G, clip)) { const cara = caja ? 1 : 0; A.sacar(G, sin, cara, caja); B.sacar(G2, sin, cara, caja)
      for (let y = 1; y < PX - 1; y++) for (let x = 1; x < PX - 1; x++) { const o = y * PX + x; if (A.Q[o] < 0 || Math.abs(A.Z[o] - B.Z[o]) < 0.002) continue
        let ok = false; for (let j = -1; j < 2 && !ok; j++) for (let i = -1; i < 2 && !ok; i++) ok = Math.abs(B.Z[o + j * PX + i] - A.Z[o]) < 0.003
        if (!ok) { n++; ma[A.Q[o]] = 1 } } } }
  return n
}
// ---------- simplificar una parte
const cp = (v, i) => `${v[i * 3].toFixed(6)},${v[i * 3 + 1].toFixed(6)},${v[i * 3 + 2].toFixed(6)}`
function cerrojos(S, ve) {                       // 1 = no se toca: lo comparten dos partes o dos superficies
  const de = new Map(); let t0 = 0
  S.forEach((s, k) => { for (let t = 0; t < s.g.length; t++) if (ve[t0 + t]) for (let j = 0; j < 3; j++) { const c = cp(s.v, s.ix[t * 3 + j]); let q = de.get(c); if (!q) de.set(c, q = new Set()); q.add(k * 100 + s.g[t]) } t0 += s.g.length })
  return S.map(s => { const l = new Uint8Array(s.v.length / 3); for (let i = 0; i < l.length; i++) l[i] = (de.get(cp(s.v, i))?.size > 1) ? 1 : 0; return l })
}
function menos(s, ix, lk, err, poda = true) {
  if (ix.length < 36) return ix
  const nv = s.v.length / 3, e = SI.getScale(s.v, 3), w = s.uv ? 5 : 3
  if (!s.at) { s.at = new Float32Array(nv * w); for (let i = 0; i < nv; i++) { for (let j = 0; j < 3; j++) s.at[i * w + j] = s.n[i * 3 + j]; if (s.uv) { s.at[i * w + 3] = s.uv[i * 2]; s.at[i * w + 4] = s.uv[i * 2 + 1] } } }
  const pn = N_NORMAL / e, pu = N_UV / e, [r] = SI.simplifyWithAttributes(ix, s.v, 3, s.at, w, s.uv ? [pn, pn, pn, pu, pu] : [pn, pn, pn], lk, 0, err, ['ErrorAbsolute', 'Permissive', ...(poda ? ['Prune'] : [])])
  return r.length < ix.length ? r : ix
}
// Punto más cercano de un triángulo (Ericson): deja las coordenadas baricéntricas en `ba` y devuelve la distancia al cuadrado.
const ba = [0, 0, 0]
function cerca(px, py, pz, v, a, b, c) {
  const ax = v[a], ay = v[a + 1], az = v[a + 2], abx = v[b] - ax, aby = v[b + 1] - ay, abz = v[b + 2] - az, acx = v[c] - ax, acy = v[c + 1] - ay, acz = v[c + 2] - az, apx = px - ax, apy = py - ay, apz = pz - az
  const d1 = abx * apx + aby * apy + abz * apz, d2 = acx * apx + acy * apy + acz * apz; let s = 0, t = 0
  if (d1 <= 0 && d2 <= 0) { } else {
    const ab = abx * abx + aby * aby + abz * abz, ac = acx * acx + acy * acy + acz * acz, bc = abx * acx + aby * acy + abz * acz, d3 = d1 - ab, d4 = d2 - bc, d5 = d1 - bc, d6 = d2 - ac
    if (d3 >= 0 && d4 <= d3) s = 1; else if (d6 >= 0 && d5 <= d6) t = 1; else {
      const vc = d1 * d4 - d3 * d2, vb = d5 * d2 - d1 * d6, va = d3 * d6 - d5 * d4
      if (vc <= 0 && d1 >= 0 && d3 <= 0) s = d1 / (d1 - d3); else if (vb <= 0 && d2 >= 0 && d6 <= 0) t = d2 / (d2 - d6)
      else if (va <= 0 && d4 - d3 >= 0 && d5 - d6 >= 0) { t = (d4 - d3) / ((d4 - d3) + (d5 - d6)); s = 1 - t } else { const k = 1 / (va + vb + vc); s = vb * k; t = vc * k; const q = s; s = q } } }
  ba[0] = 1 - s - t; ba[1] = s; ba[2] = t
  const x = ax + abx * s + acx * t - px, y = ay + aby * s + acy * t - py, z = az + abz * s + acz * t - pz; return x * x + y * y + z * z
}
const cara = (v, a, b, c) => { const x = [0, 1, 2].map(k => v[b * 3 + k] - v[a * 3 + k]), y = [0, 1, 2].map(k => v[c * 3 + k] - v[a * 3 + k]), n = [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]], l = Math.hypot(...n) || 1; return [n[0] / l, n[1] / l, n[2] / l, l / 2] }
// Los triángulos de `A` que la malla `B` no representa bien: algún punto sin nada cerca que mire igual y tenga la misma textura.
function mal(s, A, B, clip, si) {
  const C = 0.003, M = new Map(), v = s.v, NB = [], K = (x, y, z) => (x + 512) * 1048576 + (y + 512) * 1024 + z + 512
  for (let t = 0; t < B.length; t += 3) { NB.push(cara(v, B[t], B[t + 1], B[t + 2])); const lo = [], hi = []; for (let k = 0; k < 3; k++) { const a = [v[B[t] * 3 + k], v[B[t + 1] * 3 + k], v[B[t + 2] * 3 + k]]; lo.push(Math.floor((Math.min(...a) - TOL) / C)); hi.push(Math.floor((Math.max(...a) + TOL) / C)) }
    const n = NB[NB.length - 1], p = B[t] * 3, w = n[0] * v[p] + n[1] * v[p + 1] + n[2] * v[p + 2], mg = C * 0.87 + TOL
    for (let x = lo[0]; x <= hi[0]; x++) for (let y = lo[1]; y <= hi[1]; y++) for (let z = lo[2]; z <= hi[2]; z++) { if (Math.abs(n[0] * (x + .5) * C + n[1] * (y + .5) * C + n[2] * (z + .5) * C - w) > mg) continue; const q = K(x, y, z), l = M.get(q); if (l) l.push(t); else M.set(q, [t]) } }
  const o = [], q = [0, 0, 0], den = (x, y, z, m) => Math.max(Math.abs(x - clip[0][0]) - clip[1][0], Math.abs(y - clip[0][1]) - clip[1][1], Math.abs(z - clip[0][2]) - clip[1][2]) + m
  for (let t = 0; t < A.length; t += 3) {
    if (si && !si[t / 3]) continue
    const [a, b, c] = [A[t], A[t + 1], A[t + 2]], N = cara(v, a, b, c); if (N[3] < 5e-8) continue
    const L = Math.max(...[[a, b], [b, c], [c, a]].map(([i, j]) => Math.hypot(v[i * 3] - v[j * 3], v[i * 3 + 1] - v[j * 3 + 1], v[i * 3 + 2] - v[j * 3 + 2]))), n = Math.min(14, Math.max(2, Math.ceil(L / 0.0025)))
    let tuv = 0; if (s.uv) { const u = s.uv, auv = Math.abs((u[b * 2] - u[a * 2]) * (u[c * 2 + 1] - u[a * 2 + 1]) - (u[c * 2] - u[a * 2]) * (u[b * 2 + 1] - u[a * 2 + 1])) / 2; tuv = Math.max(Math.sqrt(auv / N[3]) * TOL_UV, 0.002) }
    let bien = true, van = 0, feos = 0
    for (let i = 0; i <= n && bien; i++) for (let j = 0; j <= n - i && bien; j++) {
      let w1 = i / n, w2 = j / n, w0 = 1 - w1 - w2; const e = 0.02; w0 = w0 * (1 - e) + e / 3; w1 = w1 * (1 - e) + e / 3; w2 = w2 * (1 - e) + e / 3
      for (let k = 0; k < 3; k++) q[k] = v[a * 3 + k] * w0 + v[b * 3 + k] * w1 + v[c * 3 + k] * w2
      const l = M.get(K(Math.floor(q[0] / C), Math.floor(q[1] / C), Math.floor(q[2] / C))); bien = false; van++; let hay = false
      const nx = [0, 1, 2].map(k => s.n[a * 3 + k] * w0 + s.n[b * 3 + k] * w1 + s.n[c * 3 + k] * w2), nl = Math.hypot(...nx) || 1
      if (l) for (const r of l) {
        const m = NB[r / 3]; if (m[0] * N[0] + m[1] * N[1] + m[2] * N[2] < 0.3) continue
        const x = B[r], y = B[r + 1], z = B[r + 2]; if (cerca(q[0], q[1], q[2], v, x * 3, y * 3, z * 3) > TOL * TOL) continue
        hay = true
        if (s.uv && Math.hypot(s.uv[x * 2] * ba[0] + s.uv[y * 2] * ba[1] + s.uv[z * 2] * ba[2] - s.uv[a * 2] * w0 - s.uv[b * 2] * w1 - s.uv[c * 2] * w2, s.uv[x * 2 + 1] * ba[0] + s.uv[y * 2 + 1] * ba[1] + s.uv[z * 2 + 1] * ba[2] - s.uv[a * 2 + 1] * w0 - s.uv[b * 2 + 1] * w1 - s.uv[c * 2 + 1] * w2) > tuv) continue
        const nr = [0, 1, 2].map(k => s.n[x * 3 + k] * ba[0] + s.n[y * 3 + k] * ba[1] + s.n[z * 3 + k] * ba[2]), nm = Math.hypot(...nr) || 1
        if ((nr[0] * nx[0] + nr[1] * nx[1] + nr[2] * nx[2]) / nl / nm < TOL_N) continue
        if (clip) { const f = k => v[x * 3 + k] * ba[0] + v[y * 3 + k] * ba[1] + v[z * 3 + k] * ba[2], d1 = den(q[0], q[1], q[2], 0), d2 = den(f(0), f(1), f(2), 0); if (d1 > 0.00002 && d2 < 0) continue }
        bien = true; break }
      if (!bien && hay) { feos++; bien = true }
    }
    if (!bien || feos / van * N[3] > TOL_A) o.push(t)
  }
  return o
}
// Junta puntos de a uno (el más barato primero) y sólo si TODA la superficie original de alrededor sigue bien representada: cada triángulo de la original deja muestras
// que se van pasando al triángulo nuevo que las cubre; si alguna queda lejos (TOL), o con otra textura u otra normal en más de TOL_A, esa junta no se hace.
function juntar(s, A, lk, clip) {
  const v = s.v, nt = A.length / 3, T = Int32Array.from(A), pid = new Map(), de = new Int32Array(v.length / 3).fill(-1), X = []
  for (const i of A) if (de[i] < 0) { const c = cp(v, i); let q = pid.get(c); if (q === undefined) { pid.set(c, q = X.length); X.push([v[i * 3], v[i * 3 + 1], v[i * 3 + 2]]) } de[i] = q }
  const np = X.length, tr = X.map(() => []), fijo = new Uint8Array(np), Q = new Float64Array(np * 11), N = new Array(nt), viva = new Uint8Array(nt).fill(1), mu = new Array(nt), M = [], feo = new Float64Array(nt), bordes = new Map()
  const E = (a, b) => a < b ? a * np + b : b * np + a, suma = (p, n, d, w) => { const o = p * 11, q = [n[0], n[1], n[2], d]; let k = 0; for (let i = 0; i < 4; i++) for (let j = i; j < 4; j++) Q[o + k++] += q[i] * q[j] * w; Q[o + 10] += w }
  for (const i of A) if (lk[i]) fijo[de[i]] = 1
  for (let t = 0; t < nt; t++) {
    const [a, b, c] = [T[t * 3], T[t * 3 + 1], T[t * 3 + 2]], pa = de[a], pb = de[b], pc = de[c], n = N[t] = cara(v, a, b, c); mu[t] = []
    if (pa === pb || pb === pc || pa === pc || n[3] < 1e-13) { viva[t] = 0; continue }
    const d = -(n[0] * X[pa][0] + n[1] * X[pa][1] + n[2] * X[pa][2])
    for (const p of [pa, pb, pc]) { tr[p].push(t); suma(p, n, d, n[3]) }
    for (const [i, j] of [[pa, pb], [pb, pc], [pc, pa]]) { const e = E(i, j); bordes.set(e, bordes.has(e) ? -1 : t) }
    const L = Math.max(...[[pa, pb], [pb, pc], [pc, pa]].map(([i, j]) => Math.hypot(X[i][0] - X[j][0], X[i][1] - X[j][1], X[i][2] - X[j][2]))), g = Math.min(16, Math.max(1, Math.ceil(L / 0.0025)))
    let tuv = 0; if (s.uv) { const u = s.uv, au = Math.abs((u[b * 2] - u[a * 2]) * (u[c * 2 + 1] - u[a * 2 + 1]) - (u[c * 2] - u[a * 2]) * (u[b * 2 + 1] - u[a * 2 + 1])) / 2; tuv = Math.max(Math.sqrt(au / n[3]) * TOL_UV, 0.002) }
    const ar = n[3] / ((g + 1) * (g + 2) / 2)
    for (let i = 0; i <= g; i++) for (let j = 0; j <= g - i; j++) { const e = 0.04, w1 = i / g * (1 - e) + e / 3, w2 = j / g * (1 - e) + e / 3, w0 = 1 - w1 - w2, m = [0, 1, 2].map(k => v[a * 3 + k] * w0 + v[b * 3 + k] * w1 + v[c * 3 + k] * w2)
      const nn = [0, 1, 2].map(k => s.n[a * 3 + k] * w0 + s.n[b * 3 + k] * w1 + s.n[c * 3 + k] * w2), nl = Math.hypot(...nn) || 1
      mu[t].push(M.length); M.push([...m, n[0], n[1], n[2], nn[0] / nl, nn[1] / nl, nn[2] / nl, s.uv ? s.uv[a * 2] * w0 + s.uv[b * 2] * w1 + s.uv[c * 2] * w2 : 0, s.uv ? s.uv[a * 2 + 1] * w0 + s.uv[b * 2 + 1] * w1 + s.uv[c * 2 + 1] * w2 : 0, tuv, ar, 0]) }
  }
  const orilla = new Uint8Array(np)
  for (const [e, t] of bordes) if (t >= 0) { const i = Math.floor(e / np), j = e % np, d = [0, 1, 2].map(k => X[j][k] - X[i][k]), n = N[t], m = [d[1] * n[2] - d[2] * n[1], d[2] * n[0] - d[0] * n[2], d[0] * n[1] - d[1] * n[0]], l = Math.hypot(...m); orilla[i] = orilla[j] = 1
    if (l > 0) { const q = m.map(x => x / l), w = -(q[0] * X[i][0] + q[1] * X[i][1] + q[2] * X[i][2]); for (const p of [i, j]) { suma(p, q, w, l * l); Q[p * 11 + 10] -= l * l } } }
  const costo = (p, q) => { const x = [...X[q], 1]; let c = 0, k = 0; for (let i = 0; i < 4; i++) for (let j = i; j < 4; j++, k++) c += (Q[p * 11 + k] + Q[q * 11 + k]) * x[i] * x[j] * (i === j ? 1 : 2); return Math.max(c, 0) / (Q[p * 11 + 10] + Q[q * 11 + 10]) + 1e-3 * ((X[p][0] - X[q][0]) ** 2 + (X[p][1] - X[q][1]) ** 2 + (X[p][2] - X[q][2]) ** 2) }
  const H = [], ver = new Int32Array(np), sube = x => { let i = H.push(x) - 1; while (i) { const p = (i - 1) >> 1; if (H[p][0] <= x[0]) break; H[i] = H[p]; i = p } H[i] = x }
  const saca = () => { const r = H[0], x = H.pop(); if (H.length) { let i = 0; for (; ;) { let c = i * 2 + 1; if (c >= H.length) break; if (c + 1 < H.length && H[c + 1][0] < H[c][0]) c++; if (H[c][0] >= x[0]) break; H[i] = H[c]; i = c } H[i] = x } return r }
  const poner = (p, q) => { if (!fijo[p]) sube([costo(p, q), p, q, ver[p], ver[q]]) }, vec = p => { const o = new Set(); for (const t of tr[p]) for (let j = 0; j < 3; j++) o.add(de[T[t * 3 + j]]); o.delete(p); return o }
  const den = (x, y, z) => Math.max(Math.abs(x - clip[0][0]) - clip[1][0], Math.abs(y - clip[0][1]) - clip[1][1], Math.abs(z - clip[0][2]) - clip[1][2])
  // ¿lo que agrega este triángulo nuevo ya estaba en la original? (que no tape una muesca ni una ranura)
  const C = 0.003, RJ = new Map(), K = (x, y, z) => (x + 512) * 1048576 + (y + 512) * 1024 + z + 512, N0 = N.slice()
  for (let t = 0; t < nt; t++) { if (!viva[t]) continue; const lo = [], hi = [], n = N[t], p = X[de[A[t * 3]]], w = n[0] * p[0] + n[1] * p[1] + n[2] * p[2], mg = C * 0.87 + TOL
    for (let k = 0; k < 3; k++) { const a = [0, 1, 2].map(j => X[de[A[t * 3 + j]]][k]); lo.push(Math.floor((Math.min(...a) - TOL) / C)); hi.push(Math.floor((Math.max(...a) + TOL) / C)) }
    for (let x = lo[0]; x <= hi[0]; x++) for (let y = lo[1]; y <= hi[1]; y++) for (let z = lo[2]; z <= hi[2]; z++) { if (Math.abs(n[0] * (x + .5) * C + n[1] * (y + .5) * C + n[2] * (z + .5) * C - w) > mg) continue; const q = K(x, y, z), l = RJ.get(q); if (l) l.push(t); else RJ.set(q, [t]) } }
  const estaba = (a, b, c, n) => {
    const L = Math.max(...[[a, b], [b, c], [c, a]].map(([i, j]) => Math.hypot(v[i * 3] - v[j * 3], v[i * 3 + 1] - v[j * 3 + 1], v[i * 3 + 2] - v[j * 3 + 2]))), g = Math.min(12, Math.max(3, Math.ceil(L / 0.002)))
    for (let i = 0; i <= g; i++) for (let j = 0; j <= g - i; j++) { const e = 0.06, w1 = i / g * (1 - e) + e / 3, w2 = j / g * (1 - e) + e / 3, w0 = 1 - w1 - w2, x = v[a * 3] * w0 + v[b * 3] * w1 + v[c * 3] * w2, y = v[a * 3 + 1] * w0 + v[b * 3 + 1] * w1 + v[c * 3 + 1] * w2, z = v[a * 3 + 2] * w0 + v[b * 3 + 2] * w1 + v[c * 3 + 2] * w2
      const l = RJ.get(K(Math.floor(x / C), Math.floor(y / C), Math.floor(z / C))); let si = false
      if (l) for (const t of l) { const m = N0[t], o = A[t * 3] * 3; if (m[0] * n[0] + m[1] * n[1] + m[2] * n[2] < 0.3 || Math.abs(m[0] * (x - v[o]) + m[1] * (y - v[o + 1]) + m[2] * (z - v[o + 2])) > TOL) continue; if (cerca(x, y, z, v, o, A[t * 3 + 1] * 3, A[t * 3 + 2] * 3) <= TOL * TOL) { si = true; break } }
      if (!si) return false }
    return true }
  const cubre = (m, x, y, z, n) => {                    // 0 = lejos o de espaldas · 1 = cerca pero con otra textura o normal · 2 = bien
    if (n[0] * m[3] + n[1] * m[4] + n[2] * m[5] < 0.3 || Math.abs(n[0] * (m[0] - v[x * 3]) + n[1] * (m[1] - v[x * 3 + 1]) + n[2] * (m[2] - v[x * 3 + 2])) > TOL || cerca(m[0], m[1], m[2], v, x * 3, y * 3, z * 3) > TOL * TOL) return 0
    const [a, b, c] = ba, f = (w, u, k) => w[x * u + k] * a + w[y * u + k] * b + w[z * u + k] * c
    if (clip && den(m[0], m[1], m[2]) > 0.00002 && den(f(v, 3, 0), f(v, 3, 1), f(v, 3, 2)) < 0) return 0
    if (s.uv && Math.hypot(f(s.uv, 2, 0) - m[9], f(s.uv, 2, 1) - m[10]) > m[11]) return 1
    const p = f(s.n, 3, 0), q = f(s.n, 3, 1), r = f(s.n, 3, 2); return (p * m[6] + q * m[7] + r * m[8]) / (Math.hypot(p, q, r) || 1) < TOL_N ? 1 : 2 }
  const probar = (p, q) => {
    const com = [], que = []; for (const t of tr[p]) (de[T[t * 3]] === q || de[T[t * 3 + 1]] === q || de[T[t * 3 + 2]] === q ? com : que).push(t)
    if (!com.length || !que.length || (orilla[p] && com.length !== 1)) return false
    const a = vec(p), b = vec(q); let n = 0; for (const x of a) if (b.has(x)) n++; if (n !== com.length) return false
    const par = new Map(); for (const t of com) { let a = 0, b = 0; for (let j = 0; j < 3; j++) { const w = T[t * 3 + j]; if (de[w] === p) a = w; else if (de[w] === q) b = w } if (!par.has(a)) par.set(a, b) }
    let dq = null; const nue = []
    for (const t of que) { const c = [T[t * 3], T[t * 3 + 1], T[t * 3 + 2]], j = c.findIndex(w => de[w] === p), w = c[j]
      if (!par.has(w)) { if (!dq) { dq = new Set(); for (const u of tr[q]) for (let i = 0; i < 3; i++) if (de[T[u * 3 + i]] === q) dq.add(T[u * 3 + i]) } let me = -1, mc = 1e9
        for (const u of dq) { const x = (s.uv ? Math.hypot(s.uv[u * 2] - s.uv[w * 2], s.uv[u * 2 + 1] - s.uv[w * 2 + 1]) * 4 : 0) + Math.hypot(s.n[u * 3] - s.n[w * 3], s.n[u * 3 + 1] - s.n[w * 3 + 1], s.n[u * 3 + 2] - s.n[w * 3 + 2]); if (x < mc) { mc = x; me = u } } par.set(w, me) }
      c[j] = par.get(w); const m = cara(v, c[0], c[1], c[2]); if (m[3] < 1e-11 || m[0] * N[t][0] + m[1] * N[t][1] + m[2] * N[t][2] < 0.3) return false
      nue.push([t, c[0], c[1], c[2], m, [], 0]) }
    const otros = []; for (const t of tr[q]) if (!com.includes(t)) otros.push([t, T[t * 3], T[t * 3 + 1], T[t * 3 + 2], N[t], [], feo[t]])
    const cand = nue.concat(otros), marca = []
    for (const t of tr[p]) for (const i of mu[t]) { const m = M[i]; let r = 0, me = null
      for (const c of cand) { const k = cubre(m, c[1], c[2], c[3], c[4]); if (k > r) { r = k; me = c; if (k === 2) break } }
      if (!r) return false
      if (r === 1) { me[6] += m[12]; if (me[6] > TOL_A) return false }
      me[5].push(i); marca.push([i, r === 1 ? 1 : 0]) }
    for (const n of nue) if (!estaba(n[1], n[2], n[3], n[4])) return false
    for (const t of com) { viva[t] = 0; mu[t] = []; for (let j = 0; j < 3; j++) { const x = de[T[t * 3 + j]]; if (x !== p) tr[x].splice(tr[x].indexOf(t), 1) } }
    for (const [t, a, b, c, m, l, f] of nue) { T[t * 3] = a; T[t * 3 + 1] = b; T[t * 3 + 2] = c; N[t] = m; mu[t] = l; feo[t] = f; tr[q].push(t) }
    for (const [t, , , , , l, f] of otros) { feo[t] = f; if (l.length) mu[t] = mu[t].concat(l) }
    tr[p] = []; for (let k = 0; k < 11; k++) Q[q * 11 + k] += Q[p * 11 + k]; ver[p]++; ver[q]++
    return true }
  let quedan = 1e9
  for (let w = 0; w < 6; w++) {
    H.length = 0; for (let p = 0; p < np; p++) for (const q of vec(p)) poner(p, q)
    while (H.length) { const [, p, q, a, b] = saca(); if (ver[p] !== a || ver[q] !== b) continue; if (probar(p, q)) for (const x of vec(q)) { poner(q, x); poner(x, q) } }
    let n = 0; for (let t = 0; t < nt; t++) n += viva[t]; if (n > quedan * 0.99) break; quedan = n
  }
  const r = []; for (let t = 0; t < nt; t++) if (viva[t]) r.push(T[t * 3], T[t * 3 + 1], T[t * 3 + 2]); return Uint32Array.from(r)
}
const orden = ix => { if (ix.length < 6) return ix; const c = Uint32Array.from(ix), [rm] = EN.reorderMesh(c, true, true); const inv = new Uint32Array(rm.length); rm.forEach((n, v) => { if (n !== 0xffffffff) inv[n] = v }); return c.map(i => inv[i]) }

const tot = [0, 0, 0]
for (const id of (solo.length ? solo : Object.keys(ind))) {
  const S = leer(id), clip = ind[id].clip, [P, G] = sopa(S), ve = visibles(P, G, clip), fijo = S.map(s => new Uint8Array(s.v.length / 3)); let sal, a = 0, b, c, lods, nh, nm
  for (let vuelta = 0; vuelta < 3; vuelta++) {
    const lk = cerrojos(S, ve); let t0 = 0; a = b = c = nm = 0; sal = []; lods = LEJOS.map(() => 0); const T2 = [], G2 = []
    S.forEach((s, k) => {
      const gs = [...new Set(s.g)].sort((x, y) => x - y), out = { grupos: [], lods: LEJOS.map(() => []), gl: LEJOS.map(() => []) }; let ix = []
      const por = new Map(); for (let i = 0; i < s.ix.length; i++) { const q = s.ix[i], l = por.get(q); if (l) l.push(i - i % 3); else por.set(q, [i - i % 3]) }
      for (const g of gs) {
        const q = []; for (let t = 0; t < s.g.length; t++) if (s.g[t] === g && ve[t0 + t]) q.push(s.ix[t * 3], s.ix[t * 3 + 1], s.ix[t * 3 + 2])
        b += q.length / 3; const A = Uint32Array.from(q); let r = A
        r = juntar(s, A, lk[k].map((x, i) => x | fijo[k][i]), clip); nm += mal(s, r, A, clip).length
        r = orden(r); out.grupos.push([g, ix.length, r.length]); ix = ix.concat([...r]); for (const i of r) T2.push(s.v[i * 3], s.v[i * 3 + 1], s.v[i * 3 + 2]); for (let i = 0; i < r.length; i += 3) G2.push(g)
        LEJOS.forEach((e, j) => { r = menos(s, r, e < 0.004 ? lk[k] : null, e); out.gl[j].push([g, out.lods[j].length, r.length]); out.lods[j] = out.lods[j].concat([...orden(r)]) })
      }
      a += s.g.length; t0 += s.g.length; c += ix.length / 3; out.ix = ix; out.lods.forEach((l, j) => lods[j] += l.length / 3); sal.push(out)
    })
    const ma = new Uint8Array(G.length); nh = huecos(P, G, Float32Array.from(T2), G2, clip, ma); if (nh < 60 || vuelta === 2) break
    t0 = 0; S.forEach((s, k) => { for (let t = 0; t < s.g.length; t++) if (ma[t0 + t]) { ve[t0 + t] = 1; for (let j = 0; j < 3; j++) fijo[k][s.ix[t * 3 + j]] = 1 } t0 += s.g.length })
  }
  fs.writeFileSync(`${DIR}/${id}.json`, JSON.stringify({ sup: sal, lejos: LEJOS }))
  tot[0] += a; tot[1] += b; tot[2] += c
  console.log(`${id.padEnd(24)} ${String(a).padStart(6)} → a la vista ${String(b).padStart(6)} → ${String(c).padStart(6)} (${Math.round(c / a * 100)} %)   lejos ${lods.join(' · ')}   de más ${nm} · huecos ${nh}`)
}
console.log('TOTAL', tot.join(' → '))
