#!/usr/bin/env node
/**
 * Monta as imagens da App Store a partir das telas reais em ./telas (pessoa fictícia).
 *
 *   PLAYWRIGHT=<pasta do playwright-core> node Design/store/app-store/gerar.mjs
 *
 * Saída: capturas (1320 × 2868), cabecalho.png (5244 × 2950) e busca.png (3840 × 2560).
 * A linguagem é a do ícone: o celular é a haste do L, a onda abraça a base e o
 * personagem laranja acompanha. A onda atravessa as capturas lado a lado.
 * Títulos em Cabinet Grotesk Black (Fontshare), lida de ~/Library/Fonts.
 */
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const { chromium } = await import(
  process.env.PLAYWRIGHT ? pathToFileURL(path.join(process.env.PLAYWRIGHT, 'index.mjs')).href : 'playwright-core');
const HERE = path.dirname(fileURLToPath(import.meta.url));
const ICON = path.resolve(HERE, '../../../ios/Runner/Lumen.icon/Assets');
const b64 = (f) => fs.readFileSync(f).toString('base64');
const tela = (n) => `data:image/png;base64,${b64(path.join(HERE, 'telas', `${n}.png`))}`;
const paths = (n) => [...fs.readFileSync(path.join(ICON, n), 'utf8').matchAll(/ d="([^"]+)"/g)].map((m) => m[1]);
const [ONDA] = paths('Ativo 6.svg');
const [CORPO] = paths('Ativo 3.svg');
const ROSTO = paths('Ativo 2.svg');
const FONTE = b64(path.join(os.homedir(), 'Library/Fonts/CabinetGrotesk-Black.otf'));

const CREME = '#F6F1DE', TEAL = '#14B8A6', FUNDO_TEAL = '#0B8377', LARANJA = '#F05A28', FERRUGEM = '#A31B00', GRAFITE = '#2B2B30';

const base = `
@font-face{font-family:Cab;src:url(data:font/otf;base64,${FONTE})}
*{box-sizing:border-box;margin:0}
body{overflow:hidden;position:relative;height:100vh;font-family:Cab;-webkit-font-smoothing:antialiased}
h1{position:absolute;font-weight:900;letter-spacing:-.025em;line-height:.96;white-space:nowrap}
svg{position:absolute;overflow:visible}
.fone{position:absolute;background:#0c0c0e;box-shadow:0 70px 130px rgba(30,20,10,.34),0 14px 34px rgba(30,20,10,.26),inset 0 0 0 4px #55555c,inset 0 0 0 9px #17171a}
.t{position:relative;width:100%;height:100%;background-size:100% 100%;overflow:hidden}
.ilha{position:absolute;left:50%;transform:translateX(-50%);background:#000}`;

const fone = ({ img, x, y, w, rot = 0 }) => {
  const pad = w * 0.028, sw = w - pad * 2, h = sw * (2868 / 1320) + pad * 2;
  return `<div class="fone" style="left:${x}px;top:${y}px;width:${w}px;height:${h}px;padding:${pad}px;border-radius:${w * 0.155}px;transform:rotate(${rot}deg)"><div class="t" style="border-radius:${w * 0.128}px;background-image:url(${tela(img)})"><div class="ilha" style="top:${sw * 0.032}px;width:${sw * 0.285}px;height:${sw * 0.084}px;border-radius:${sw}px"></div></div></div>`;
};

/** Personagem do ícone, centrado em (cx, cy), com largura w. */
const amigo = ({ cx, cy, w, rot = 0, corpo = LARANJA, rosto = FERRUGEM }) => {
  const s = w / 174.58;
  return `<svg width="1" height="1" style="left:${cx}px;top:${cy}px"><g transform="rotate(${rot}) scale(${s})">
<path d="${CORPO}" fill="${corpo}" transform="translate(-87.3 -92.5)"/>
<g fill="${rosto}" transform="translate(-10.5 -66)">${ROSTO.map((d) => `<path d="${d}"/>`).join('')}</g></g></svg>`;
};

/** Onda do ícone, com luz na borda de cima e sombra própria. */
const onda = ({ x, y, w, id = 'o' }) => {
  const s = w / 582.51;
  return `<svg width="1" height="1" style="left:${x}px;top:${y}px;filter:drop-shadow(0 ${w * .016}px ${w * .02}px rgba(6,70,62,.32))"><defs>
<linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#12A695"/><stop offset="1" stop-color="#2CCBB8"/></linearGradient>
<clipPath id="${id}c"><path d="${ONDA}"/></clipPath></defs>
<g transform="scale(${s})"><path d="${ONDA}" fill="url(#${id})"/><path d="${ONDA}" fill="none" stroke="#8FF3E4" stroke-width="3" clip-path="url(#${id}c)"/></g></svg>`;
};

const W = 1320, H = 2868;
/** Faixa contínua: um período por duas capturas, na mesma altura em todas as emendas. */
const faixa = (i, cor) => {
  const pts = [`M${-W} 1180`];
  for (let k = -1; k < 7; k++) {
    const up = k % 2 === 0 ? -1 : 1;
    pts.push(`C${k * W + 440} ${1180 + up * 500} ${k * W + 880} ${1180 + up * 500} ${(k + 1) * W} 1180`);
  }
  return `<svg width="${W}" height="${H}" style="left:0;top:0"><g transform="translate(${-i * W} 0)"><path d="${pts.join(' ')}" fill="none" stroke="${cor}" stroke-width="330" stroke-linecap="round"/></g></svg>`;
};

const paineis = [
  { n: '01-inicio', img: '1-inicio', titulo: 'Seu dia inteiro<br>à vista', bg: CREME, cor: GRAFITE, faixa: TEAL, a: { cx: 1112, cy: 700, w: 300, rot: 6 } },
  { n: '02-foco', img: '5-dia', titulo: 'Um foco<br>de cada vez', bg: TEAL, cor: '#06231F', faixa: FUNDO_TEAL, a: { cx: 1112, cy: 690, w: 300, rot: -10 } },
  { n: '03-check-in', img: '2-checkin', titulo: 'Humor e foco em<br>poucos toques', bg: GRAFITE, cor: CREME, faixa: LARANJA, a: { cx: 1112, cy: 700, w: 300, rot: 8, corpo: CREME, rosto: GRAFITE } },
  { n: '04-remedios', img: '3-remedios', titulo: 'Tomou o remédio?<br>Fica anotado', bg: LARANJA, cor: '#2A0B02', faixa: FERRUGEM, a: { cx: 1112, cy: 690, w: 300, rot: -8, corpo: CREME, rosto: LARANJA } },
  { n: '05-linha-do-dia', img: '4-linha_do_dia', titulo: 'O que rolou,<br>hora a hora', bg: '#C9EBE3', cor: '#06332D', faixa: TEAL, a: { cx: 1112, cy: 700, w: 300, rot: 4 } },
  { n: '06-consulta', img: '6-pasta', titulo: 'Resumo pronto<br>para a consulta', bg: CREME, cor: GRAFITE, faixa: LARANJA, a: { cx: 1112, cy: 690, w: 300, rot: -6, corpo: TEAL, rosto: '#06332D' } },
];
const painel = (p, i) => `<style>${base}body{background:${p.bg}}</style>${faixa(i, p.faixa)}
${fone({ img: p.img, x: 130, y: 800, w: 1060 })}
<h1 style="left:96px;top:232px;font-size:136px;color:${p.cor}">${p.titulo}</h1>${amigo(p.a)}`;

const cabecalho = () => ({ w: 5244, h: 2950, html: `<style>${base}body{background:${CREME}}</style>
${fone({ img: '1-inicio', x: 1680, y: 190, w: 1130, rot: 12 })}
${onda({ x: 1030, y: 1270, w: 2640 })}
${amigo({ cx: 3800, cy: 1010, w: 860 })}` });

const busca = () => ({ w: 3840, h: 2560, html: `<style>${base}body{background:${CREME}}</style>
${fone({ img: '1-inicio', x: 2220, y: 130, w: 1000, rot: 12 })}
${onda({ x: 1760, y: 1340, w: 1900 })}
${amigo({ cx: 3420, cy: 1130, w: 480 })}
<h1 style="left:200px;top:760px;font-size:262px;color:${GRAFITE}">Rotina,<br>remédios<br>e foco, sem<br>complicar</h1>` });

const browser = await chromium.launch({ channel: 'chrome' });
async function render(html, w, h, out) {
  const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
  await page.setContent(`<!doctype html><meta charset="utf-8"><body>${html}</body>`);
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(400);
  await page.screenshot({ path: out });
  await page.close();
}
const OUT = path.join(HERE, 'capturas');
fs.mkdirSync(OUT, { recursive: true });
for (const [i, p] of paineis.entries()) await render(painel(p, i), W, H, path.join(OUT, `${p.n}.png`));
for (const [n, f] of [['cabecalho', cabecalho], ['busca', busca]]) {
  const { html, w, h } = f();
  await render(html, w, h, path.join(HERE, `${n}.png`));
}
if (process.env.FOLHA) {
  const im = (f, w) => `<img width="${w}" src="data:image/png;base64,${b64(f)}">`;
  await render(`<style>body{margin:0;background:#999}</style><div style="display:flex">${paineis.map((p) => im(path.join(OUT, `${p.n}.png`), 400)).join('')}</div><div style="display:flex;gap:10px;margin-top:10px">${im(path.join(HERE, 'cabecalho.png'), 1300)}${im(path.join(HERE, 'busca.png'), 1090)}</div>`, 2400, 1620, process.env.FOLHA);
}
await browser.close();
