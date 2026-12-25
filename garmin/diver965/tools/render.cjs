// Runs the real source/DiverView.mc on a 454 x 454 canvas (types stripped, Garmin API replaced
// by a small shim) with the real bitmap fonts and RGB565 colours. Needs Playwright.
// Usage: node render.cjs <output folder>
const fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const root = path.join(__dirname, '..'), out = process.argv[2];
let src = fs.readFileSync(root + '/source/DiverView.mc', 'utf8');
src = src.replace(/^import .*$/gm, '').replace(/^class DiverView.*\{$/m, '').replace(/\}\s*$/, '')
  .replace(/\bas\s+[A-Za-z][\w.]*(<[^>]*>)?\??/g, '').replace(/private (const|var|function)/g, (_, k) => k === 'function' ? k : 'var')
  .replace(/:(\w+)\s*=>/g, '$1:').replace('(value / 1000)', 'Math.trunc(value / 1000)').replace('(i / 10)', 'Math.trunc(i / 10)');
const fonts = {};
for (const n of ['value', 'label', 'bezel']) fonts[n] = { fnt: fs.readFileSync(`${root}/resources/fonts/${n}.fnt`, 'utf8'), png: 'data:image/png;base64,' + fs.readFileSync(`${root}/resources/fonts/${n}.png`).toString('base64') };
(async () => {
  const b = await chromium.launch(), p = await b.newPage();
  p.on('pageerror', e => { console.error('ERROR', e.message); process.exitCode = 1; });
  await p.setContent('<body></body>');
  await p.addScriptTag({ content: `
Number.prototype.toNumber=function(){return Math.trunc(this)};Number.prototype.toFloat=function(){return +this};Number.prototype.format=function(){return String(this).padStart(3,'0')};
const css=c=>'#'+c.toString(16).padStart(6,'0');
class Dc{constructor(){this.cv=document.createElement('canvas');this.cv.width=this.cv.height=454;this.x=this.cv.getContext('2d',{willReadFrequently:true})}
 setAntiAlias(){}setPenWidth(w){this.x.lineWidth=w}setColor(f,b){this.f=css(f);this.b=b}clear(){this.x.fillStyle=css(this.b);this.x.fillRect(0,0,454,454)}
 fillPolygon(q){for(const v of q.flat())if(!Number.isFinite(v))throw Error('NaN point');const x=this.x;x.fillStyle=this.f;x.beginPath();q.forEach(([a,b],i)=>i?x.lineTo(a,b):x.moveTo(a,b));x.fill()}
 fillCircle(a,b,r){const x=this.x;x.fillStyle=this.f;x.beginPath();x.arc(a,b,r,0,7);x.fill()}drawCircle(a,b,r){const x=this.x;x.strokeStyle=this.f;x.beginPath();x.arc(a,b,r,0,7);x.stroke()}
 drawBitmap(a,b,d){this.x.drawImage(d.dc.cv,a,b)}
 drawText(a,b,F,s,j){const g=[...s].map(c=>{const q=F.g[c.charCodeAt(0)];if(!q)throw Error('missing glyph '+c);return q});const w=g.reduce((t,q)=>t+q.xadvance,0);
  let px=j&1?a-Math.trunc(w/2):a,py=j&4?b-Math.trunc(F.h/2):b;(window.boxes??=[]).push([s,px,py,w,F.h]);
  for(const q of g){if(q.width){const t=document.createElement('canvas');t.width=q.width;t.height=q.height;const y=t.getContext('2d');y.fillStyle=this.f;y.fillRect(0,0,q.width,q.height);
   const m=y.getImageData(0,0,q.width,q.height);for(let i=0;i<m.data.length;i+=4){const X=q.x+(i/4)%q.width,Y=q.y+((i/4)/q.width|0);m.data[i+3]=F.d[(Y*F.w+X)*4]}y.putImageData(m,0,0);this.x.drawImage(t,px+q.xoffset,py+q.yoffset)}px+=q.xadvance}}}
class BB{constructor(){this.dc=new Dc()}getDc(){return this.dc}}
const Graphics={COLOR_BLACK:0,COLOR_TRANSPARENT:-1,TEXT_JUSTIFY_CENTER:1,TEXT_JUSTIFY_VCENTER:4,TEXT_JUSTIFY_LEFT:0,FONT_XTINY:0,BufferedBitmap:BB,createBufferedBitmap:()=>({get:()=>new BB()})};
const WatchFace={initialize(){}},Rez={Fonts:{Value:'value',Label:'label',Bezel:'bezel'}},LOADED={},WatchUi={loadResource:n=>LOADED[n],requestUpdate(){}};
const S={hour:10,min:8,sec:36,steps:8426,calories:1874,battery:86},System={getSystemStats:()=>S,getClockTime:()=>S,getDisplayMode:()=>1,DISPLAY_MODE_OFF:2,println:console.log},ActivityMonitor={getInfo:()=>S};
async function loadFonts(f){for(const n in f){const im=new Image();im.src=f[n].png;await im.decode();const c=document.createElement('canvas');c.width=im.width;c.height=im.height;const x=c.getContext('2d');x.drawImage(im,0,0);
 const g={};for(const l of f[n].fnt.split('\\n'))if(l.startsWith('char ')){const o=Object.fromEntries(l.slice(5).split(' ').map(t=>t.split('=').map((v,i)=>i?+v:v)));g[o.id]=o}
 LOADED[n]={g,w:im.width,h:+/lineHeight=(\\d+)/.exec(f[n].fnt)[1],d:x.getImageData(0,0,im.width,im.height).data}}onLayout()}
const to565=d=>{for(let i=0;i<d.length;i+=4){let r=d[i]>>3,g=d[i+1]>>2,b=d[i+2]>>3;d[i]=r<<3|r>>2;d[i+1]=g<<2|g>>4;d[i+2]=b<<3|b>>2}return d};
function frame(o,aod){Object.assign(S,o);aod?onEnterSleep():onExitSleep();const dc=new Dc();window.boxes=[];onUpdate(dc);const m=dc.x.getImageData(0,0,454,454);to565(m.data);dc.x.putImageData(m,0,0);return dc}
${src}` });
  await p.evaluate(f => loadFonts(f), fonts);
  const base = { hour: 10, min: 8, sec: 36, steps: 8426, calories: 1874, battery: 86 };
  const shots = { '1008': [base], '2359': [{ hour: 23, min: 59, sec: 20, steps: 24310, calories: 3412 }], 'missing': [{ ...base, steps: null, calories: null }], 'battery-100': [{ ...base, battery: 100 }], 'battery-60': [{ ...base, battery: 60 }], 'battery-10': [{ ...base, battery: 10 }], 'battery-0': [{ ...base, battery: 0 }], 'always-on': [base, true] };
  for (const [n, [s, aod]] of Object.entries(shots)) {
    const r = await p.evaluate(([s, a]) => { const d = frame(s, a); return [d.cv.toDataURL(), boxes]; }, [s, !!aod]);
    fs.writeFileSync(`${out}/${n}.png`, Buffer.from(r[0].split(',')[1], 'base64'));
    if (n === '2359') console.log('text boxes [text,x,y,w,h]:', JSON.stringify(r[1].filter(t => t[0].length > 1)));
  }
  console.log('always-on, 720 minutes:', await p.evaluate(() => {
    const N = 454 * 454, run = new Uint16Array(N), max = new Uint16Array(N); let circ = 0, w = 0, wl = 0, sum = 0, outside = 0;
    const R = i => Math.hypot(i % 454 + .5 - 227, (i / 454 | 0) + .5 - 227); const rad = Array.from({ length: N }, (_, i) => R(i)); for (const r of rad) if (r <= 227) circ++;
    for (let t = 0; t < 720; t++) { const d = frame({ hour: t / 60 | 0, min: t % 60 }, true).x.getImageData(0, 0, 454, 454).data; let n = 0, l = 0;
      for (let i = 0; i < N; i++) { const q = i * 4; if (d[q] | d[q + 1] | d[q + 2]) { n++; l += (.2126 * d[q] + .7152 * d[q + 1] + .0722 * d[q + 2]) / 255; if (++run[i] > max[i]) max[i] = run[i]; if (rad[i] > 225) outside++; } else run[i] = 0; }
      w = Math.max(w, n / circ * 100); wl = Math.max(wl, l / circ * 100); sum += n / circ * 100; }
    let m = 0, o3 = 0; for (const v of max) { m = Math.max(m, v); if (v > 3) o3++; }
    return { worstPixelsPct: +w.toFixed(2), avgPixelsPct: +(sum / 720).toFixed(2), worstLuminancePct: +wl.toFixed(2), longestLitMinutes: m, pixelsOver3min: o3, pixelsOutsideScreen: outside };
  }));
  await b.close();
})();
