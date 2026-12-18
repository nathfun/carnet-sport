'use strict';
/* Onglet Moi : mon corps, apparence, réglages. */
{
const C = () => window.CARNET;
const VIEWS = window.VIEWS = window.VIEWS || {}, AFTER = window.AFTER = window.AFTER || {};
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const fr = (v, d = 0) => Number(v).toLocaleString('fr-FR', { minimumFractionDigits: d, maximumFractionDigits: d });
const dFr = t => new Date(t).toLocaleDateString('fr-FR', { day: 'numeric', month: 'long' });
let meSub = 'profil', range = 'mois';
const MEAS = [['bras', 'Tour de bras'], ['taille', 'Tour de taille'], ['cuisses', 'Tour de cuisses'], ['poitrine', 'Tour de poitrine']];
const THEMES = [['verre','Verre','Sombre, cartes en verre, flamme orange'],['athlete','Athlète','Noir profond, gros chiffres'],['clair','Clair','Crème et blanc, très lisible'],['chrono', 'Le Chrono', 'Clair, net, graphique'], ['aurore', "L'Aurore", 'Dégradés rose et violet'], ['terre', 'La Salle', 'Blanc et rouge, noir en mode sombre'], ['profondeurs', 'Les Profondeurs', 'Sombre, profond, calme']];

function weightChart(ws,unit='kg') {
  const now = Date.now(), from = range === 'mois' ? now - 31 * 864e5 : range === 'annee' ? now - 366 * 864e5 : 0;
  const pts = ws.filter(w => w.t >= from);
  if (pts.length < 2) return `<div class="wchart empty">${pts.length ? 'Encore une pesée pour voir la courbe' : 'Pas de pesée sur cette période'}</div>`;
  const W = 600, H = 190, px = 30, py = 22, t0 = pts[0].t, t1 = pts.at(-1).t, mn = Math.min(...pts.map(p => p.kg)) - .4, mx = Math.max(...pts.map(p => p.kg)) + .4;
  const x = t => px + (t1 === t0 ? .5 : (t - t0) / (t1 - t0)) * (W - 2 * px), y = v => H - py - (v - mn) / (mx - mn) * (H - 2 * py);
  const d = pts.map((p, i) => (i ? 'L' : 'M') + x(p.t).toFixed(1) + ',' + y(p.kg).toFixed(1)).join('');
  const area = d + `L${x(t1).toFixed(1)},${H - py}L${x(t0).toFixed(1)},${H - py}Z`;
  const last = pts.at(-1);
  return `<svg class="wchart" viewBox="0 0 ${W} ${H}" preserveAspectRatio="none" role="img" aria-label="Évolution en ${unit}"><defs><linearGradient id="wg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="var(--acc)" stop-opacity=".25"/><stop offset="1" stop-color="var(--acc)" stop-opacity="0"/></linearGradient></defs>
    ${[0, .5, 1].map(k => `<line x1="${px}" x2="${W - px}" y1="${py + k * (H - 2 * py)}" y2="${py + k * (H - 2 * py)}" stroke="currentColor" opacity=".08"/>`).join('')}
    <path d="${area}" fill="url(#wg)"/><path class="draw" d="${d}" fill="none" stroke="var(--acc)" stroke-width="3" stroke-linejoin="round" vector-effect="non-scaling-stroke"/>
    ${pts.map(p => `<circle cx="${x(p.t)}" cy="${y(p.kg)}" r="4" fill="var(--card)" stroke="var(--acc)" stroke-width="2" vector-effect="non-scaling-stroke"/>`).join('')}
    <text x="${px}" y="14" font-size="13" fill="currentColor" opacity=".55">${fr(mx - .4, 1)} ${unit}</text><text x="${px}" y="${H - 4}" font-size="13" fill="currentColor" opacity=".55">${fr(mn + .4, 1)} ${unit}</text></svg>
    <p class="tiny">Dernière mesure · ${fr(last.kg, 1)} ${unit} le ${dFr(last.t)}</p>`;
}
function vCorps() {
  const S = C().S(), B = C().body(), ws = [...(S.body.weights || [])].sort((a, b) => a.t - b.t), last = ws.at(-1);
  const month = new Date(); month.setDate(1); month.setHours(0, 0, 0, 0);
  const firstM = ws.find(w => w.t >= month.getTime()), first = ws[0];
  const delta = (a, b) => a && b && a !== b ? `${b.kg - a.kg >= 0 ? '+' : '−'}${fr(Math.abs(b.kg - a.kg), 1)} kg` : '';
  const ms = S.body.meas || [], lastM = k => { for (let i = ms.length - 1; i >= 0; i--) if (ms[i][k]) return ms[i]; return null; };
  const imc = last ? last.kg / Math.pow(B.h / 100, 2) : 0;
  return `<p class="sub2">Ton poids sert au calcul des calories et des records en « × ton poids ».</p><button class="p wide" data-m="newmeas">+ Nouvelle mesure</button>
  <div class="corps-grid">
    <div class="tcard"><div class="eyebrow">Poids</div>
      ${last ? `<div class="bignum">${fr(last.kg, 1)}<small>kg</small></div><p class="tiny">Pesée du ${dFr(last.t)}</p>
      <div class="chipsrow">${firstM && firstM !== last ? `<span class="okchip">${delta(firstM, last)} depuis le 1er ${month.toLocaleDateString('fr-FR', { month: 'long' })}</span>` : ''}${first && first !== last ? `<span class="chip2">${delta(first, last)} depuis le début</span>` : ''}</div>
      <div class="seg" style="margin:12px 0 6px">${[['mois', 'Mois'], ['annee', 'Année'], ['tout', 'Tout']].map(([k, l]) => `<button class="${range === k ? 'sel' : ''}" data-m="range" data-v="${k}">${l}</button>`).join('')}</div>${weightChart(ws)}`
      : `<p class="tiny">Aucune pesée pour l'instant.</p><button data-m="newmeas">+ Noter mon poids</button>`}
    </div>
    <div class="side2">
      <div class="tcard"><div class="eyebrow">Taille</div><div class="row"><div class="unit" style="width:130px"><input inputmode="numeric" data-b="h" value="${esc(B.h)}" aria-label="Taille"><span>cm</span></div></div>${imc ? `<p class="tiny">IMC ${fr(imc, 1)}</p>` : ''}</div>
      <div class="tcard"><div class="eyebrow">Âge</div><div class="row"><div class="unit" style="width:130px"><input inputmode="numeric" data-b="birth" value="${esc(S.body.birth)}" aria-label="Année de naissance"><span>naissance</span></div></div><p class="tiny">${B.age} ans</p></div>
    </div>
  </div>
  <div class="tcard"><div class="eyebrow">Mensurations</div><p class="tiny">Mètre ruban, le matin, au même endroit.</p>
    <div class="meas4">${MEAS.map(([k, l]) => { const m = lastM(k); return `<div class="mini"><small>${l}</small><b>${m ? fr(m[k], 1) + ' cm' : '—'}</b>${m ? `<span class="tiny">${dFr(m.t)}</span>` : ''}</div>`; }).join('')}</div></div>
  ${MEAS.map(([k,label])=>{
    const series=ms.filter(m=>m[k]).map(m=>({t:m.t,kg:m[k]})).sort((a,b)=>a.t-b.t);
    return series.length>1?`<details class="tcard"><summary>${label}</summary>${weightChart(series,'cm')}</details>`:'';
  }).join('')}
  <div class="tcard"><div class="between"><div class="eyebrow" style="margin:0">Photos avant / après</div><label class="btn sm">+ Photo<input type="file" accept="image/*" hidden data-bodyph="1"></label></div>
    <p class="tiny">Une photo par mois, même endroit, même lumière, même tenue. Elles restent sur ton téléphone.</p><div id="bphotos"><p class="tiny">Chargement…</p></div></div>
  ${ws.length ? `<details class="tcard"><summary>Toutes mes mesures</summary>${[...ws].reverse().map(w => `<div class="between small" style="padding:6px 0;border-top:1px solid var(--line)"><span>${dFr(w.t)}</span><b>${fr(w.kg, 1)} kg</b><button class="sm ghost" data-m="delw" data-t2="${w.t}">Retirer</button></div>`).join('')}</details>` : ''}`;
}
const dayK = t => new Date(t).toDateString();
function measDays() {
  const S = C().S(), days = new Map();
  for (const w of S.body.weights || []) { const k = dayK(w.t); days.set(k, { ...(days.get(k) || { t: w.t }), kg: w.kg }); }
  for (const m of S.body.meas || []) { const k = dayK(m.t), d = days.get(k) || { t: m.t }; d.m = { ...(d.m || {}), ...m }; days.set(k, d); }
  return [...days.values()].sort((a, b) => b.t - a.t);
}
function measHistory() {
  const L = measDays(); if (!L.length) return '';
  return `<details class="tcard"><summary>Historique des mesures <span class="tiny">· toucher pour corriger</span></summary><div class="mh-list">${L.map(d => {
    const parts = MEAS.filter(([k]) => d.m && d.m[k]).map(([k, l]) => `${l.replace('Tour de ', '')} ${fr(d.m[k], 1)}`);
    return `<button class="mh-row" data-m="editmeas" data-t2="${d.t}"><span><b>${dFr(d.t)}</b><small>${parts.join(' · ') || 'Poids seul'}</small></span><span class="mh-v">${d.kg ? fr(d.kg, 1) + ' kg' : '—'}</span><span class="mer-go">›</span></button>`;
  }).join('')}</div></details>`;
}
function measSheet(t0) {
  const B = C().body(), d = t0 ? measDays().find(x => dayK(x.t) === dayK(t0)) || { t: t0 } : null;
  const iso = t => { const x = new Date(t); return new Date(x.getTime() - x.getTimezoneOffset() * 6e4).toISOString().slice(0, 10); };
  const v = x => x ? fr(x, 1) : '';
  C().sheet(`<h2>${d ? 'Corriger la mesure' : 'Nouvelle mesure'}</h2><label class="lbl">Date<input type="date" id="md" value="${iso(d ? d.t : Date.now())}"></label>
    <label class="lbl">Poids<div class="unit"><input inputmode="decimal" id="mw" value="${d ? v(d.kg) : (B.w ? fr(B.w, 1) : '')}"><span>kg</span></div></label>
    <div class="trio meas2">${MEAS.map(([k, l]) => `<label class="lbl">${l.replace('Tour de ', '')}<div class="unit"><input inputmode="decimal" id="m_${k}" value="${d && d.m ? v(d.m[k]) : ''}"><span>cm</span></div></label>`).join('')}</div>
    <p class="tiny">${d ? 'Vide un champ pour l\'effacer.' : 'Remplis seulement ce que tu as mesuré.'}</p>
    <button class="p wide" style="margin-top:10px" data-m="savemeas" ${d ? `data-orig="${d.t}"` : ''}>Enregistrer</button>
    ${d ? `<button class="wide danger-t" style="margin-top:8px" data-m="delmeas" data-t2="${d.t}">Supprimer cette mesure</button>` : ''}
    <button class="ghost wide" style="margin-top:8px" data-close>Fermer</button>`);
}
function dropDay(S, t) {
  const k = dayK(t);
  S.body.weights = (S.body.weights || []).filter(w => dayK(w.t) !== k);
  S.body.meas = (S.body.meas || []).filter(m => dayK(m.t) !== k);
}
function vApparence() {
  const st = C().S().set;
  return `<p class="sub2">L'allure de ton app. Le choix est gardé sur ce téléphone et dans tes exports.</p>
  <div class="themes">${THEMES.map(([k, n, d]) => `<button class="thcard th-${k} ${st.theme === k ? 'sel' : ''}" data-m="theme" data-v="${k}"><div class="thprev"><i></i><i></i><em></em><b></b><b></b><b></b></div><strong>${n}</strong>${k === 'chrono' ? '<span class="def">Par défaut</span>' : ''}<small>${d}</small></button>`).join('')}</div>
  <div class="tcard"><h3>Jour et nuit</h3><label class="checkrow"><input type="checkbox" data-m="auto" ${st.autoNight ? 'checked' : ''}> Suivre le mode sombre de l'iPhone</label>
    <p class="tiny">Quand l'iPhone passe en sombre, l'app passe au thème de nuit choisi dessous.</p>
    <div class="pills">${[['same', 'Mon thème, en nuit'], ['profondeurs', 'Les Profondeurs']].map(([k, l]) => `<button class="${(st.night || 'same') === k ? 'sel' : ''}" data-m="night" data-v="${k}">${l}</button>`).join('')}</div></div>
  <div class="tcard"><h3>Mode salle</h3><div class="pills">${[['theme', 'Aux couleurs du thème'], ['dark', 'Sombre classique']].map(([k, l]) => `<button class="${(st.gym || 'dark') === k ? 'sel' : ''}" data-m="gym" data-v="${k}">${l}</button>`).join('')}</div>
    <p class="tiny">Pour l'écran pendant la séance. « Sombre classique » garde le noir, plus lisible et plus économe en batterie.</p></div>`;
}
VIEWS.bodyProgress=vCorps;
/* Moi = le profil + le vrai suivi de l'évolution (photos, poids, mensurations, succès).
   Les réglages et l'apparence ont leur propre page, ouverte depuis l'accueil. */
function vSucces() {
  const S = C().S(), all = window.BADGES2 || [], won = all.filter(b => S.badges[b.id]).sort((a, b) => S.badges[b.id] - S.badges[a.id]).slice(0, 2);
  const next = all.find(b => !S.badges[b.id]);
  if (!won.length && !next) return '';
  return `<div class="tcard"><div class="between"><div class="eyebrow" style="margin:0">Succès récents</div><button class="sm ghost" data-m="allbadges">Tous ›</button></div>
    <div class="evo-badges">${won.map(b => `<div><span>${b.i}</span>${esc(b.n)}</div>`).join('')}${next ? `<div class="todo"><span>${next.i}</span>Prochain : ${esc(next.n)}</div>` : ''}</div></div>`;
}
function vEvolution() {
  const S = C().S(), B = C().body(), ws = [...(S.body.weights || [])].sort((a, b) => a.t - b.t), last = ws.at(-1), first = ws[0];
  const ms = S.body.meas || [], lastM = k => { for (let i = ms.length - 1; i >= 0; i--) if (ms[i][k]) return ms[i]; return null; };
  const firstM = k => ms.find(m => m[k]);
  const imc = last ? last.kg / Math.pow(B.h / 100, 2) : 0;
  const delta = (a, b, u) => a && b && a !== b ? `<span class="okchip">${b - a >= 0 ? '+' : '−'}${fr(Math.abs(b - a), 1)} ${u}</span>` : '';
  return `<h2 class="evo-h">Mon évolution</h2>
  <div class="tcard today evo-photos"><div class="between"><div class="eyebrow" style="margin:0">Photos de progrès</div><span class="ev-next" id="evNext"></span></div>
    <div id="bphotos"><p class="tiny">Chargement…</p></div>
    <input id="bpfile" type="file" accept="image/*" hidden data-bodyph="1"></div>
  <div class="tcard"><div class="between"><div class="eyebrow" style="margin:0">Poids</div><button class="sm" data-m="newmeas">+ Pesée</button></div>
    ${last ? `<div class="bignum">${fr(last.kg, 1)}<small>kg</small> ${delta(first && first.kg, last.kg, 'kg')}</div>
    <div class="seg" style="margin:12px 0 6px">${[['mois', 'Mois'], ['annee', 'Année'], ['tout', 'Tout']].map(([k, l]) => `<button class="${range === k ? 'sel' : ''}" data-m="range" data-v="${k}">${l}</button>`).join('')}</div>${weightChart(ws)}`
    : `<p class="tiny">Aucune pesée pour l'instant.</p>`}
  </div>
  <div class="tcard"><div class="between"><div class="eyebrow" style="margin:0">Mensurations</div><button class="sm" data-m="newmeas">+ Mesure</button></div>
    <div class="meas4">${MEAS.map(([k, l]) => { const m = lastM(k), f = firstM(k); return `<div class="mini"><small>${l.replace('Tour de ', '')}</small><b>${m ? fr(m[k], 1) + ' cm' : '—'}</b>${m ? delta(f && f[k], m[k], 'cm') : ''}</div>`; }).join('')}</div>
    ${MEAS.map(([k, label]) => { const series = ms.filter(m => m[k]).map(m => ({ t: m.t, kg: m[k] })).sort((a, b) => a.t - b.t); return series.length > 1 ? `<details><summary>${label}</summary>${weightChart(series, 'cm')}</details>` : ''; }).join('')}</div>
  <div class="tcard"><div class="eyebrow">Mes infos</div><div class="evo-info">
    <label><small>Taille</small><div class="unit"><input inputmode="numeric" data-b="h" value="${esc(B.h)}" aria-label="Taille"><span>cm</span></div></label>
    <label><small>Naissance</small><div class="unit"><input inputmode="numeric" data-b="birth" value="${esc(S.body.birth)}" aria-label="Année de naissance"></div></label>
    <div><small>IMC</small><b>${imc ? fr(imc, 1) : '—'}</b></div></div></div>
  ${vSucces()}
  ${measHistory()}`;
}
VIEWS.me = () => {
  setTimeout(() => window.SOCIAL && window.SOCIAL.refreshMe(), 0);
  return `${window.SOCIAL ? window.SOCIAL.profileCard() : '<h1>Moi</h1>'}${vEvolution()}`;
};
let setSub = 'reglages';
VIEWS.settings = () => {
  const tabs = [['reglages', 'Réglages'], ['apparence', 'Apparence']];
  return `<button class="section-back" data-act="goto" data-v="home">‹ Accueil</button><h1>Réglages</h1>
  <div class="seg" style="margin:10px 0 14px">${tabs.map(([k, l]) => `<button class="${setSub === k ? 'sel' : ''}" data-m="ssub" data-v="${k}">${l}</button>`).join('')}</div>
  ${setSub === 'apparence' ? vApparence() : C().settingsHtml()}`;
};
VIEWS.meGoto = k => { if (k === 'reglages' || k === 'apparence') setSub = k; };
VIEWS.settingsGoto = k => { setSub = k || 'reglages'; };

/* thème appliqué à la racine */
window.applyTheme = () => {
  const st = (window.CARNET && C().S().set) || {}, dark = st.autoNight && matchMedia('(prefers-color-scheme: dark)').matches;
  // nouveau style par défaut : Verre (une seule fois, les autres thèmes restent au choix)
  if (window.CARNET && st && !st.themeV3) { st.themeV3 = 1; st.theme = 'verre'; C().save(); }
  if (st.theme === 'studio') st.theme = 'verre';
  const base = st.theme || 'verre', darkTh = ['verre', 'athlete'].includes(base);
  const th = dark && !darkTh ? (st.night && st.night !== 'same' ? st.night : base) : base;
  document.documentElement.dataset.th = th;
  document.documentElement.dataset.studio = '0';
  document.documentElement.dataset.night = (darkTh || (dark && th !== 'profondeurs')) && th !== 'clair' ? '1' : '';
  document.documentElement.dataset.gym = st.gym || 'dark';
  const m = document.querySelector('meta[name=theme-color]'); if (m) m.content = getComputedStyle(document.documentElement).getPropertyValue('--bg').trim() || '#ededef';
};
try { matchMedia('(prefers-color-scheme: dark)').addEventListener('change', () => window.applyTheme()); } catch (e) { }

document.addEventListener('click', e => {
  const b = e.target.closest('[data-m]'); if (!b || !window.CARNET) return;
  const S = C().S(), v = b.dataset.v;
  switch (b.dataset.m) {
    case 'sub': meSub = v; break;
    case 'ssub': setSub = v; break;
    case 'allbadges': C().go('succes'); return;
    case 'range': range = v; break;
    case 'newmeas': measSheet(); return;
    case 'savemeas': {
      const t = new Date($v('md') + 'T08:00').getTime() || Date.now(), kg = num($v('mw'));
      const m = { t }; let any = false; for (const [k] of MEAS) { const x = num($v('m_' + k)); if (x) { m[k] = x; any = true; } }
      const orig = +b.dataset.orig || 0;
      if (!kg && !any && !orig) { C().toast('Entre au moins une valeur'); return; }
      if (orig) dropDay(S, orig);
      else {
        if (kg) S.body.weights = (S.body.weights || []).filter(w => dayK(w.t) !== dayK(t));
        if (any) S.body.meas = (S.body.meas || []).filter(x => dayK(x.t) !== dayK(t));
      }
      if (kg) { S.body.weights = S.body.weights || []; S.body.weights.push({ t, kg }); S.body.weights.sort((a, b) => a.t - b.t); }
      if (any) { S.body.meas = S.body.meas || []; S.body.meas.push(m); S.body.meas.sort((a, b) => a.t - b.t); }
      C().closeSheet(); C().toast(orig ? (kg || any ? 'Mesure corrigée' : 'Mesure supprimée') : 'Mesure enregistrée'); break;
    }
    case 'editmeas': measSheet(+b.dataset.t2); return;
    case 'delmeas': if (!b.dataset.sure) { b.dataset.sure = 1; b.textContent = 'Toucher encore pour supprimer'; return; } dropDay(S, +b.dataset.t2); C().closeSheet(); C().toast('Mesure supprimée'); break;
    case 'delw': S.body.weights = (S.body.weights || []).filter(w => w.t !== +b.dataset.t2); break;
    case 'theme': S.set.studioDefault=false; S.set.theme = v; break;
    case 'night': S.set.night = v; break;
    case 'gym': S.set.gym = v; break;
    default: return;
  }
  C().save(); window.applyTheme(); C().render();
});
document.addEventListener('change', e => {
  const t = e.target; if (!window.CARNET) return;
  if (t.dataset.b) { const S = C().S(), n = parseInt(t.value); if (t.dataset.b === 'h' && n > 100 && n < 250) S.body.h = n; if (t.dataset.b === 'birth' && n > 1920 && n < new Date().getFullYear() - 5) S.body.birth = n; C().save(); C().render(); }
  if (t.dataset.m === 'auto') { C().S().set.autoNight = t.checked; C().save(); window.applyTheme(); C().render(); }
});
const $v = id => (document.getElementById(id) || {}).value || '';
const num = v => parseFloat(String(v || '').replace(',', '.')) || 0;
async function pose(previous) {
  const c=C();
  if (!navigator.mediaDevices?.getUserMedia) { c.toast('Caméra indisponible ici. Utilise + Photo.'); return; }
  let stream;
  try { stream=await navigator.mediaDevices.getUserMedia({video:{facingMode:'user'},audio:false}); }
  catch (_) { c.toast('Caméra indisponible. Utilise + Photo.'); return; }
  c.sheet(`<h2>Reprendre ma pose</h2><div style="position:relative;max-height:55vh;aspect-ratio:3/4;margin:auto;overflow:hidden">
    <video id="poseCamera" autoplay muted playsinline style="width:100%;height:100%;object-fit:cover"></video>
    <img alt="" style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover;opacity:.34" src="${previous}"></div>
    <p class="tiny">Seule la nouvelle photo sera enregistrée.</p>
    <button id="poseShoot" class="p wide">Prendre la photo</button><button data-close class="wide">Annuler</button>`);
  const v=document.getElementById('poseCamera');
  const stop=()=>{stream.getTracks().forEach(t=>t.stop()); observer.disconnect(); window.removeEventListener('pagehide',stop);};
  const observer=new MutationObserver(()=>{if(!v.isConnected)stop();});
  observer.observe(document.getElementById('sheetBody'),{childList:true});
  window.addEventListener('pagehide',stop,{once:true});
  v.srcObject=stream;
  document.getElementById('poseShoot').onclick=()=>{
    if(!v.videoWidth) return;
    const canvas=document.createElement('canvas'), w=Math.min(v.videoWidth,v.videoHeight*.75),h=w/.75;
    canvas.width=w; canvas.height=h;
    canvas.getContext('2d').drawImage(v,(v.videoWidth-w)/2,(v.videoHeight-h)/2,w,h,0,0,w,h);
    stop(); c.closeSheet();
    canvas.toBlob(async blob=>{
      if(!blob) return;
      const ok=await c.media.tx(st=>st.add({ex:'body',private:true,blob,type:blob.type,t:Date.now()}));
      if(ok){cmpI=null;c.render();}
    },'image/jpeg',.9);
  };
}
async function clip(box) {
  const images=Array.from(box.querySelectorAll('.bacmp img')).reverse();
  if(images.length!==2 || !window.MediaRecorder || !HTMLCanvasElement.prototype.captureStream) {
    C().toast('Export vidéo indisponible sur cet appareil.');return;
  }
  await Promise.all(images.map(i=>i.decode()));
  const canvas=document.createElement('canvas');canvas.width=720;canvas.height=960;
  const ctx=canvas.getContext('2d'),chunks=[], stream=canvas.captureStream(24);
  const type=['video/mp4','video/webm'].find(t=>MediaRecorder.isTypeSupported(t));
  const rec=new MediaRecorder(stream,type?{mimeType:type}:{});
  rec.ondataavailable=ev=>{if(ev.data.size)chunks.push(ev.data);};
  rec.onstop=()=>{
    stream.getTracks().forEach(t=>t.stop());
    const blob=new Blob(chunks,{type:rec.mimeType});
    if(!blob.size){C().toast('Échec de la création de la vidéo');return;}
    const link=document.createElement('a');
    link.download='progression.'+(rec.mimeType.includes('mp4')?'mp4':'webm');
    link.href=URL.createObjectURL(blob); link.className='btn wide'; link.textContent='Enregistrer la vidéo';
    box.append(link);
  };
  rec.start();
  for(let n=0;n<96;n++){
    ctx.fillStyle='#111'; ctx.fillRect(0,0,720,960);
    const x=Math.min(1,Math.max(0,(n-30)/36));
    images.forEach((img,i)=>{
      const scale=Math.min(720/img.naturalWidth,960/img.naturalHeight);
      const w=img.naturalWidth*scale,h=img.naturalHeight*scale;
      ctx.save();
      if(i){ctx.beginPath();ctx.rect(0,0,720*x,960);ctx.clip();ctx.fillRect(0,0,720,960);}
      ctx.drawImage(img,(720-w)/2,(960-h)/2,w,h);ctx.restore();
    });
    await new Promise(resolve=>setTimeout(resolve,42));
  }
  rec.stop();
}

let cmpI = null, beforeI=0;
const photoURLs=new Map();
function cleanupPhotos(){
  for(const u of photoURLs.values()) URL.revokeObjectURL(u);
  photoURLs.clear();
}
window.addEventListener('pagehide',cleanupPhotos);
new MutationObserver(()=>{if(!document.getElementById('bphotos'))cleanupPhotos();})
  .observe(document.getElementById('app'),{childList:true});
AFTER.me = async () => {
  const box = document.getElementById('bphotos'); if (!box || !C().media) return;
  await C().media.ready(); const L = (await C().media.list('body')).sort((a, b) => (a.t || a.k) - (b.t || b.k));
  const nx = document.getElementById('evNext');
  if (nx) { const lastT = L.length ? (L.at(-1).t || 0) : 0, days = lastT ? Math.ceil((lastT + 30 * 864e5 - Date.now()) / 864e5) : 0; nx.textContent = !L.length ? '' : days > 0 ? `prochaine dans ${days} j` : 'c\'est le moment d\'en prendre une'; }
  const row = document.createElement('div'); row.className = 'row'; row.style.marginTop = '12px';
  const add = document.createElement('button'); add.className = 'grow'; add.textContent = '+ Photo';
  add.onclick = () => { C().sheet(`<h2>Nouvelle photo</h2><p class="tiny">Une par mois, même endroit, même lumière, même tenue. Elles restent privées, sur ton téléphone.</p><div class="photo-pick"><button class="p wide" data-m="bpguide">Photo guidée<small>La caméra affiche ta dernière photo en transparence</small></button><button class="wide" data-m="bpimport">Importer depuis mes photos</button></div>`); };
  if (!L.length) { box.innerHTML = '<p class="tiny">Pas encore de photo. Ta première servira de point de départ : une par mois suffit.</p>'; add.className = 'p grow'; row.append(add); box.append(row); return; }
  const url = m => { if(!photoURLs.has(m.k))photoURLs.set(m.k,URL.createObjectURL(m.blob));return photoURLs.get(m.k); }, d = m => new Date(m.t || Date.now()).toLocaleDateString('fr-FR', { day: 'numeric', month: 'short', year: '2-digit' });
  lastPhoto = url(L.at(-1));
  box.innerHTML = `<div class="bph">${L.map((x, i) => `<figure class="${i === L.length - 1 ? 'sel' : ''}"><img src="${url(x)}" alt="Photo du ${d(x)}"><figcaption>${d(x)}</figcaption><button data-bpdel="${x.k}" aria-label="Supprimer la photo">✕</button></figure>`).join('')}</div>`;
  if (L.length > 1) { const cmp = document.createElement('button'); cmp.className = 'p grow'; cmp.textContent = 'Comparer'; cmp.onclick = () => { cmpA = null; cmpB = null; C().go('compare'); }; row.append(cmp); }
  row.append(add); box.append(row);
};
let lastPhoto = null;
document.addEventListener('click', e => {
  const b = e.target.closest('[data-m=bpguide],[data-m=bpimport]'); if (!b) return;
  C().closeSheet();
  if (b.dataset.m === 'bpguide') pose(lastPhoto); else document.getElementById('bpfile')?.click();
});

/* ---------- Comparer deux dates : photos + écarts ---------- */
let cmpA = null, cmpB = null, cmpMode = 'curseur';
VIEWS.compare = () => `<div class="between"><button class="section-back" data-act="goto" data-v="me">‹ Moi</button></div><h1>Comparer</h1><div id="cmpbox"><p class="tiny">Chargement…</p></div>`;
function nearest(list, t, key) { let best = null; for (const x of list) if (x[key] != null && (!best || Math.abs(x.t - t) < Math.abs(best.t - t))) best = x; return best; }
AFTER.compare = async () => {
  const box = document.getElementById('cmpbox'); if (!box || !C().media) return;
  await C().media.ready(); const L = (await C().media.list('body')).sort((a, b) => (a.t || a.k) - (b.t || b.k));
  if (L.length < 2) { box.innerHTML = '<p class="tiny">Il faut au moins deux photos pour comparer. Ajoute-en depuis Moi.</p>'; return; }
  const ia = cmpA ?? 0, ib = cmpB ?? L.length - 1, a = L[ia], b = L[ib];
  const url = x => { if (!photoURLs.has(x.k)) photoURLs.set(x.k, URL.createObjectURL(x.blob)); return photoURLs.get(x.k); };
  const d = x => new Date(x.t || Date.now()).toLocaleDateString('fr-FR', { day: 'numeric', month: 'short', year: '2-digit' });
  const S = C().S(), ta = a.t || 0, tb = b.t || 0, ws = S.body.weights || [], ms = S.body.meas || [];
  const diff = (va, vb, u) => va != null && vb != null ? `${vb - va >= 0 ? '+' : '−'}${fr(Math.abs(vb - va), 1)} ${u}` : '—';
  const wa = nearest(ws, ta, 'kg'), wb = nearest(ws, tb, 'kg'), ba = nearest(ms, ta, 'bras'), bb = nearest(ms, tb, 'bras');
  const between = S.log.filter(l => l.start > Math.min(ta, tb) && l.start <= Math.max(ta, tb)).length;
  const opts = sel => L.map((x, i) => `<option value="${i}" ${i === sel ? 'selected' : ''}>${d(x)}</option>`).join('');
  const photos = cmpMode === 'cote'
    ? `<div class="cmp-side"><figure><img src="${url(a)}" alt="Avant"><figcaption>${d(a)}</figcaption></figure><figure><img src="${url(b)}" alt="Après"><figcaption>${d(b)}</figcaption></figure></div>`
    : `<div class="bacmp" style="--x:50%"><img src="${url(b)}" alt="Après"><div class="ba-before"><img src="${url(a)}" alt="Avant"></div><span class="ba-l">${d(a)}</span><span class="ba-r">${d(b)}</span><i class="ba-h"></i><input type="range" min="0" max="100" value="50" aria-label="Comparer avant et après" data-bacmp="1"></div>`;
  box.innerHTML = `<div class="cmp-dates"><label><small>Avant</small><select id="cmpFrom">${opts(ia)}</select></label><label><small>Après</small><select id="cmpTo">${opts(ib)}</select></label></div>
    ${photos}
    <div class="seg" style="margin:12px 0">${[['curseur', 'Curseur'], ['cote', 'Côte à côte']].map(([k, l]) => `<button class="${cmpMode === k ? 'sel' : ''}" data-cmpm="${k}">${l}</button>`).join('')}<button data-cmpm="video">Vidéo</button></div>
    <div class="tcard evo-info"><div><b class="okc">${diff(wa && wa.kg, wb && wb.kg, 'kg')}</b><small>poids</small></div><div><b class="okc">${diff(ba && ba.bras, bb && bb.bras, 'cm')}</b><small>tour de bras</small></div><div><b style="color:var(--acc-ink)">${between}</b><small>séances entre</small></div></div>
    <p class="tiny">Poids et mesures : les relevés les plus proches de chaque photo.</p>`;
};
document.addEventListener('change', e => {
  if (e.target.id === 'cmpFrom') cmpA = +e.target.value; else if (e.target.id === 'cmpTo') cmpB = +e.target.value; else return;
  AFTER.compare();
});
document.addEventListener('click', async e => {
  const b = e.target.closest('[data-cmpm]'); if (!b) return;
  if (b.dataset.cmpm === 'video') {
    if (cmpMode !== 'curseur') { cmpMode = 'curseur'; await AFTER.compare(); }
    const box = document.getElementById('cmpbox'), btn = box.querySelector('[data-cmpm=video]');
    btn.disabled = true; btn.textContent = 'Création…';
    try { await clip(box); } catch (_) { C().toast('Export indisponible'); } finally { btn.disabled = false; btn.textContent = 'Vidéo'; }
    return;
  }
  cmpMode = b.dataset.cmpm; AFTER.compare();
});
document.addEventListener('change',e=>{
  if(e.target.id==='compareFrom') beforeI=+e.target.value;
  else if(e.target.id==='compareTo') cmpI=+e.target.value;
  else return;
  AFTER.me();
});
document.addEventListener('input', e => { if (e.target.dataset.bacmp) e.target.parentElement.style.setProperty('--x', e.target.value + '%'); });
document.addEventListener('change', async e => { const t = e.target; if (!t.dataset.bodyph || !t.files[0] || !window.CARNET) return; await C().media.ready(); await C().media.tx(st => st.add({ ex: 'body', private:true, blob: t.files[0], type: t.files[0].type, t: Date.now() })); C().toast('Photo ajoutée'); cmpI = null; C().render(); });
document.addEventListener('click', async e => { const s = e.target.closest('[data-bpsel]'), d = e.target.closest('[data-bpdel]'); if (s) { cmpI = +s.dataset.bpsel; AFTER.me(); } if (d) { if (!d.dataset.sure) { d.dataset.sure = 1; d.textContent = 'Sûr ?'; return; } await C().media.tx(st => st.delete(+d.dataset.bpdel)); cmpI = null; AFTER.me(); } });
}
