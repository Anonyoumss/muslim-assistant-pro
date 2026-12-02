/* Muslim Assistant Pro — Quran audio player (alquran.cloud, keyless) */
"use strict";

const SURAH_NAMES = [
"Al-Fatihah","Al-Baqarah","Aal-e-Imran","An-Nisa","Al-Ma'idah","Al-An'am","Al-A'raf","Al-Anfal","At-Tawbah","Yunus",
"Hud","Yusuf","Ar-Ra'd","Ibrahim","Al-Hijr","An-Nahl","Al-Isra","Al-Kahf","Maryam","Ta-Ha",
"Al-Anbiya","Al-Hajj","Al-Mu'minun","An-Nur","Al-Furqan","Ash-Shu'ara","An-Naml","Al-Qasas","Al-Ankabut","Ar-Rum",
"Luqman","As-Sajdah","Al-Ahzab","Saba","Fatir","Ya-Sin","As-Saffat","Sad","Az-Zumar","Ghafir",
"Fussilat","Ash-Shura","Az-Zukhruf","Ad-Dukhan","Al-Jathiyah","Al-Ahqaf","Muhammad","Al-Fath","Al-Hujurat","Qaf",
"Adh-Dhariyat","At-Tur","An-Najm","Al-Qamar","Ar-Rahman","Al-Waqi'ah","Al-Hadid","Al-Mujadila","Al-Hashr","Al-Mumtahanah",
"As-Saff","Al-Jumu'ah","Al-Munafiqun","At-Taghabun","At-Talaq","At-Tahrim","Al-Mulk","Al-Qalam","Al-Haqqah","Al-Ma'arij",
"Nuh","Al-Jinn","Al-Muzzammil","Al-Muddaththir","Al-Qiyamah","Al-Insan","Al-Mursalat","An-Naba","An-Nazi'at","Abasa",
"At-Takwir","Al-Infitar","Al-Mutaffifin","Al-Inshiqaq","Al-Buruj","At-Tariq","Al-A'la","Al-Ghashiyah","Al-Fajr","Al-Balad",
"Ash-Shams","Al-Layl","Ad-Duha","Ash-Sharh","At-Tin","Al-Alaq","Al-Qadr","Al-Bayyinah","Az-Zalzalah","Al-Adiyat",
"Al-Qari'ah","At-Takathur","Al-Asr","Al-Humazah","Al-Fil","Quraysh","Al-Ma'un","Al-Kawthar","Al-Kafirun","An-Nasr",
"Al-Masad","Al-Ikhlas","Al-Falaq","An-Nas"];

const QURAN_DEFAULTS = {
  reciter: "ar.alafasy",
  surah: 1,
  ayah: 1,
  autoplay_next: true,
  translation: true
};

let Q = {...QURAN_DEFAULTS};
try { Object.assign(Q, JSON.parse(localStorage.getItem("pc-quran") || "{}")); } catch (e) {}
function qsave() { localStorage.setItem("pc-quran", JSON.stringify(Q)); }

const qGet = window.__httpGet || (url => {
  const c = new AbortController(); const t = setTimeout(() => c.abort(), 9000);
  return fetch(url, { signal: c.signal }).then(r => { if (!r.ok) throw new Error("HTTP " + r.status); return r.json(); })
    .finally(() => clearTimeout(t));
});

const qstate = {
  reciters: null,
  surahData: null,   // audio edition ayahs
  textData: null,    // uthmani+translation edition ayahs
  ayah: 1,
  playing: false,
  audio: null,
  editionAudio: null
};

function qEl(id) { return document.getElementById(id); }

/* ---------- surah/ayah metadata ---------- */
const SURAH_AYAH_COUNT = [7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,54,53,89,59,37,35,38,29,18,45,60,59,37,19,52,49,62,55,78,96,29,22,24,13,14,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,29,57,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,8,3,9,5,4,7,3,6,3,5,4,5,6];

async function loadReciters(force) {
  if (qstate.reciters && !force) return qstate.reciters;
  const d = await qGet("https://api.alquran.cloud/v1/edition?format=audio&language=ar");
  const list = (d.data || []).filter(e => e.format === "audio" && e.language === "ar")
    .map(e => ({ id: e.identifier, name: e.englishName || e.name }));
  qstate.reciters = list;
  return list;
}

async function loadSurah(n) {
  const [audioEd, textEd] = await Promise.all([
    qGet(`https://api.alquran.cloud/v1/surah/${n}/${Q.reciter}`),
    qGet(`https://api.alquran.cloud/v1/surah/${n}/quran-uthmani,en.asad`)
  ]);
  qstate.surahData = audioEd.data.ayahs;
  qstate.textData = textEd.data.ayahs;
  qstate.ayah = Math.min(Q.ayah || 1, qstate.surahData.length);
  renderQuran();
}

function currentAyah() {
  const i = qstate.ayah - 1;
  const a = qstate.surahData?.[i], t = qstate.textData?.[i];
  const trans = t?.editions?.find(e => e.identifier === "en.asad")?.text || "";
  return { arabic: a?.text || "", audio: a?.audio || "", trans,
           number: qstate.ayah, count: qstate.surahData?.length || 0,
           surah: Q.surah, surahName: SURAH_NAMES[Q.surah - 1] };
}

function renderQuran() {
  const a = currentAyah();
  qEl("qSurahName").textContent = `${Q.surah}. ${SURAH_NAMES[Q.surah - 1]}`;
  qEl("qAyahText").textContent = a.arabic;
  qEl("qTransText").textContent = Q.translation ? a.trans : "";
  qEl("qPos").textContent = `Ayah ${a.number} / ${a.count}`;
  qEl("qPlayLabel").textContent = qstate.playing ? "❚❚ Pause" : "▶ Play";
  qEl("qTitle").textContent = `▶ ${SURAH_NAMES[Q.surah - 1]}`;
}

function stopAudio() {
  if (qstate.audio) { qstate.audio.pause(); qstate.audio = null; }
  qstate.playing = false;
}

async function playAyah(n) {
  if (!qstate.surahData) await loadSurah(Q.surah);
  qstate.ayah = n;
  Q.ayah = n; qsave();
  const a = currentAyah();
  if (!a.audio) return;
  stopAudio();
  const audio = new Audio(a.audio);
  qstate.audio = audio;
  qstate.playing = true;
  renderQuran();
  audio.onended = () => {
    const total = qstate.surahData.length;
    if (qstate.ayah < total) {
      if (Q.autoplay_next !== false) playAyah(qstate.ayah + 1);
      else { qstate.playing = false; renderQuran(); }
    } else {
      // continue to next surah
      if (Q.surah < 114 && Q.autoplay_next !== false) {
        Q.surah++; Q.ayah = 1; qsave();
        loadSurah(Q.surah).then(() => playAyah(1));
      } else { qstate.playing = false; renderQuran(); }
    }
  };
  audio.onerror = () => { qstate.playing = false; renderQuran(); };
  try { await audio.play(); } catch (e) { qstate.playing = false; renderQuran(); }
}

function togglePlay() {
  if (!qstate.surahData) { playAyah(qstate.ayah || Q.ayah || 1); return; }
  if (qstate.playing && qstate.audio) { qstate.audio.pause(); qstate.playing = false; renderQuran(); }
  else playAyah(qstate.ayah);
}

function qSeek(dir) {
  const total = qstate.surahData?.length || SURAH_AYAH_COUNT[Q.surah - 1];
  let n = qstate.ayah + dir;
  if (n < 1) { if (Q.surah > 1) { Q.surah--; Q.ayah = SURAH_AYAH_COUNT[Q.surah-1]; qsave(); loadSurah(Q.surah).then(()=>playAyah(Q.ayah)); return; } n = 1; }
  if (n > total) { if (Q.surah < 114) { Q.surah++; Q.ayah = 1; qsave(); loadSurah(Q.surah).then(()=>playAyah(1)); return; } n = total; }
  playAyah(n);
}

/* ---------- modal UI ---------- */
function buildQuranModal() {
  const modal = document.createElement("div");
  modal.id = "quranModal"; modal.className = "modal"; modal.hidden = true;
  modal.innerHTML = `
  <div class="modal-card wide quran-card">
    <div class="q-head">
      <h2>Quran</h2>
      <button class="btn ghost close-modal" id="qClose">Close</button>
    </div>
    <div class="q-controls">
      <select id="qSurahSel"></select>
      <select id="qRecSel"></select>
      <label class="chk"><input type="checkbox" id="qTrans" ${Q.translation ? "checked" : ""}> Translation</label>
      <label class="chk"><input type="checkbox" id="qAuto" ${Q.autoplay_next !== false ? "checked" : ""}> Auto-continue</label>
    </div>
    <div class="q-now">
      <div id="qTitle" class="q-title">▶ —</div>
      <div id="qPos" class="q-pos"></div>
    </div>
    <div class="q-ayah">
      <div id="qAyahText" class="q-arabic"></div>
      <div id="qTransText" class="q-trans"></div>
    </div>
    <div class="q-transport">
      <button class="btn" id="qPrev">⏮</button>
      <button class="btn primary" id="qPlay">▶ Play</button>
      <button class="btn" id="qNext">⏭</button>
    </div>
    <div class="q-resume" id="qResumeRow" hidden>
      <span>Resume where you left off?</span>
      <button class="btn" id="qResume">Resume</button>
    </div>
  </div>`;
  document.body.appendChild(modal);

  const surahSel = modal.querySelector("#qSurahSel");
  SURAH_NAMES.forEach((n, i) => {
    const o = document.createElement("option");
    o.value = i + 1; o.textContent = `${i + 1}. ${n}`;
    surahSel.appendChild(o);
  });
  surahSel.value = Q.surah;
  surahSel.onchange = () => { Q.surah = +surahSel.value; Q.ayah = 1; qsave(); stopAudio(); loadSurah(Q.surah); };

  const recSel = modal.querySelector("#qRecSel");
  loadReciters().then(list => {
    recSel.innerHTML = "";
    list.forEach(r => {
      const o = document.createElement("option");
      o.value = r.id; o.textContent = r.name;
      recSel.appendChild(o);
    });
    recSel.value = Q.reciter;
  }).catch(() => { recSel.innerHTML = `<option value="${Q.reciter}">${Q.reciter}</option>`; });
  recSel.onchange = () => { Q.reciter = recSel.value; qsave(); stopAudio(); loadSurah(Q.surah); };

  modal.querySelector("#qTrans").onchange = e => { Q.translation = e.target.checked; qsave(); renderQuran(); };
  modal.querySelector("#qAuto").onchange = e => { Q.autoplay_next = e.target.checked; qsave(); };
  modal.querySelector("#qPlay").onclick = togglePlay;
  modal.querySelector("#qPrev").onclick = () => qSeek(-1);
  modal.querySelector("#qNext").onclick = () => qSeek(1);
  modal.querySelector("#qClose").onclick = () => { modal.hidden = true; };
  modal.addEventListener("click", e => { if (e.target === modal) modal.hidden = true; });
  document.querySelectorAll(".close-modal").forEach(b => b.onclick = () => { b.closest(".modal").hidden = true; });
  return modal;
}

let qmodal = null;
function openQuran() {
  if (!qmodal) qmodal = buildQuranModal();
  qmodal.hidden = false;
  // resume prompt if we have a saved position and haven't loaded this session
  const row = qmodal.querySelector("#qResumeRow");
  if (!qstate.surahData && Q.ayah > 1) row.hidden = false;
  else row.hidden = true;
  if (!qstate.surahData) loadSurah(Q.surah).catch(() => {});
  else renderQuran();
  qmodal.querySelector("#qResume").onclick = () => { row.hidden = true; playAyah(Q.ayah); };
}

/* floating mini-player bar */
function buildMiniBar() {
  const bar = document.createElement("div");
  bar.id = "qMini"; bar.hidden = true;
  bar.innerHTML = `
    <button id="qmOpen" class="qm-btn" title="Open Quran">📖</button>
    <div class="qm-info"><b id="qmTitle">—</b><span id="qmSub">—</span></div>
    <button id="qmPrev" class="qm-btn">⏮</button>
    <button id="qmPlay" class="qm-btn">▶</button>
    <button id="qmNext" class="qm-btn">⏭</button>
    <button id="qmStop" class="qm-btn" title="Stop">✕</button>`;
  document.body.appendChild(bar);
  bar.querySelector("#qmOpen").onclick = openQuran;
  bar.querySelector("#qmPlay").onclick = togglePlay;
  bar.querySelector("#qmPrev").onclick = () => qSeek(-1);
  bar.querySelector("#qmNext").onclick = () => qSeek(1);
  bar.querySelector("#qmStop").onclick = () => { stopAudio(); bar.hidden = true; };
  return bar;
}
let qbar = null;
function showMiniBar() {
  if (!qbar) qbar = buildMiniBar();
  const a = currentAyah();
  qbar.querySelector("#qmTitle").textContent = SURAH_NAMES[Q.surah - 1];
  qbar.querySelector("#qmSub").textContent = `Ayah ${a.number} / ${a.count}`;
  qbar.querySelector("#qmPlay").textContent = qstate.playing ? "❚❚" : "▶";
  qbar.hidden = false;
}
function hideMiniBar() { if (qbar) qbar.hidden = true; }

// hook renderQuran to update mini bar
const _renderQuran = renderQuran;
renderQuran = function () {
  _renderQuran();
  if (qstate.surahData || qstate.playing) showMiniBar();
};

window.MuslimQuran = { open: openQuran, toggle: togglePlay, stop: stopAudio };
