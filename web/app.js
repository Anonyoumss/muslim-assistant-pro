/* Muslim Assistant Pro Web — all keyless APIs */
"use strict";

const METHODS = [
  [0,"Shia Ithna-Ashari"],[1,"Univ. Islamic Sciences Karachi"],[2,"ISNA"],
  [3,"Muslim World League"],[4,"Umm al-Qura"],[5,"Egypt"],[7,"Univ. Tehran"],
  [8,"Gulf Region"],[9,"Kuwait"],[10,"Qatar"],[11,"Singapore"],[12,"France"],
  [13,"Turkey"],[14,"Russia"],[16,"Dubai"],[17,"JAKIM"],[18,"Tunisia"],[19,"Algeria"]
];
const PRAYERS = ["Fajr","Sunrise","Dhuhr","Asr","Maghrib","Isha"];
const OFFSETS = ["fajr","sunrise","dhuhr","asr","maghrib","isha"];
const WX = {0:["☀","Clear"],1:["🌤","Mainly clear"],2:["⛅","Partly cloudy"],3:["☁","Overcast"],
  45:["🌫","Fog"],48:["🌫","Fog"],51:["🌦","Drizzle"],53:["🌦","Drizzle"],55:["🌧","Drizzle"],
  61:["🌧","Rain"],63:["🌧","Rain"],65:["🌧","Heavy rain"],66:["🌨","Freezing rain"],67:["🌨","Freezing rain"],
  71:["🌨","Snow"],73:["🌨","Snow"],75:["❄","Heavy snow"],77:["❄","Snow grains"],
  80:["🌦","Showers"],81:["🌧","Showers"],82:["⛈","Heavy showers"],85:["🌨","Snow showers"],
  86:["🌨","Snow showers"],95:["⛈","Thunderstorm"],96:["⛈","Storm"],99:["⛈","Storm"]};

const DEFAULTS = {
  locationMode:"auto", lat:"", lon:"", tz:"", locationName:"My Location",
  method:3, school:0, hlam:0, ramadan:true, dstMode:"auto", timeFormat:"system",
  hijriOffset:0, notify:false, adhan:false, volume:80, sound:"bell",
  offsets:{fajr:0,sunrise:0,dhuhr:0,asr:0,maghrib:0,isha:0},
  weather:true, unit:"celsius", theme:"auto", accent:"", accentCustom:"",
  bg:"solid", bgOp:96, cards:"filled",
  showTimer:true, showWx:true, showHijri:true, showMethod:true
};
let S = {...DEFAULTS, offsets:{...DEFAULTS.offsets}};
try { Object.assign(S, JSON.parse(localStorage.getItem("pc-settings")||"{}"));
      S.offsets = {...DEFAULTS.offsets, ...(S.offsets||{})}; } catch(e){}
function save(){ localStorage.setItem("pc-settings", JSON.stringify(S)); }
window.__httpGet = httpGet;
function getSoundUrl(){
  if(S.sound==="custom"){
    const c=localStorage.getItem("pc-sound-b64");
    if(c) return c;
  }
  return "assets/bell.wav";
}
function playAdhan(){
  try{
    const a=new Audio(getSoundUrl());
    a.volume=Math.min(1,Math.max(0,(S.volume??80)/100));
    a.play().catch(()=>{});
  }catch(e){}
}

/* ---------- helpers ---------- */
const $ = id => document.getElementById(id);
const pad = n => String(n).padStart(2,"0");
const p2 = n => ("0"+n).slice(-2);
function httpGet(url){
  const c=new AbortController(); const t=setTimeout(()=>c.abort(),9000);
  return fetch(url,{signal:c.signal}).then(r=>{if(!r.ok)throw new Error("HTTP "+r.status);return r.json();})
    .finally(()=>clearTimeout(t));
}
function latinDigits(s){ return (s||"").replace(/[٠-٩۰-۹]/g, d=>"٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹".indexOf(d)%10); }

function fmtTime(hhmm){
  if(!hhmm) return "--:--";
  const [h,m] = hhmm.split(":").map(Number);
  const d = new Date(); d.setHours(h,m,0,0);
  if(S.timeFormat==="h24") return `${pad(h)}:${pad(m)}`;
  if(S.timeFormat==="h12"){ const ap=h>=12?"PM":"AM",h12=h%12||12; return `${h12}:${pad(m)} ${ap}`; }
  return latinDigits(d.toLocaleTimeString(undefined,{hour:"numeric",minute:"2-digit"}));
}
function relText(diffMs){
  const a=Math.abs(diffMs), m=Math.floor(a/60000), h=Math.floor(m/60);
  if(diffMs>=0) return h>0?`in ${h}h ${m%60}m`:`in ${Math.max(m%60,1)}m`;
  return h>0?`${h}h ${m%60}m ago`:`${Math.max(m%60,1)}m ago`;
}
/* ---------- location ---------- */
async function detectLocation(){
  try{
    const d = await httpGet("https://ipwho.is/");
    if(d && d.success) return {lat:d.latitude, lon:d.longitude, name:`${d.city||"Detected"}${d.country?", "+d.country:""}`, src:"ip"};
  }catch(e){}
  try{
    const d = await httpGet("https://ipapi.co/json/");
    if(d && d.latitude!==undefined) return {lat:d.latitude, lon:d.longitude, name:`${d.city||"Detected"}${d.country_name?", "+d.country_name:""}`, src:"ip"};
  }catch(e){}
  return null;
}
async function gpsLocate(){
  if(!navigator.geolocation) return null;
  try{
    const st=await navigator.permissions.query({name:"geolocation"});
    if(st.state==="denied") return null;
  }catch(e){}
  return new Promise(res=>{
    navigator.geolocation.getCurrentPosition(
      p=>res({lat:p.coords.latitude, lon:p.coords.longitude, src:"gps"}),
      ()=>res(null), {timeout:6000, maximumAge:300000});
  });
}
/* Timezone helpers — prayer times are wall-clock in the *location's* tz */
function safeTz(tz){
  try{ new Intl.DateTimeFormat("en-US",{timeZone:tz}); return tz; }
  catch(e){ return Intl.DateTimeFormat().resolvedOptions().timeZone; }
}
function tzParts(date,tz){
  const p={};
  new Intl.DateTimeFormat("en-US",{timeZone:safeTz(tz),year:"numeric",month:"2-digit",
    day:"2-digit",hour:"2-digit",minute:"2-digit",second:"2-digit",hour12:false})
    .formatToParts(date).forEach(x=>{if(x.type!=="literal")p[x.type]=x.value;});
  return p;
}
function tzOffsetMs(tz,date){
  const p=tzParts(date,tz);
  const asUTC=Date.UTC(+p.year,+p.month-1,+p.day,(+p.hour)%24,+p.minute,+p.second);
  return asUTC-Math.floor(date.getTime()/1000)*1000;
}
function instantFor(tz,hhmm){
  const p=tzParts(new Date(),tz), [H,M]=hhmm.split(":").map(Number);
  const guess=Date.UTC(+p.year,+p.month-1,+p.day,H,M);
  return new Date(guess-tzOffsetMs(tz,new Date(guess)));
}
async function resolveLocation(){
  if((S.locationMode==="manual"||S.locationMode==="city") && S.lat && S.lon){
    setStatus(""); return {lat:+S.lat, lon:+S.lon, name:S.locationName||"Custom"};
  }
  setStatus("Locating…");
  let loc=null;
  if(S.locationMode!=="ip") loc = await gpsLocate();
  if(!loc && S.locationMode!=="gps") loc = await detectLocation();
  if(!loc && S.locationMode==="gps") loc = await detectLocation();
  if(!loc){ setStatus("Location failed — using Makkah fallback"); return {lat:21.4225,lon:39.8262,name:"Makkah"}; }
  // friendly name
  try{
    const rg = await httpGet(`https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=${loc.lat}&longitude=${loc.lon}&localityLanguage=en`);
    loc.name = [rg.city||rg.locality, rg.countryName].filter(Boolean).join(", ") || loc.name || "My Location";
  }catch(e){}
  $("locName").textContent = loc.name;
  setStatus("");
  return loc;
}

/* ---------- prayer times ---------- */
async function fetchPrayers(loc){
  const tz = safeTz(state.tz || S.tz || Intl.DateTimeFormat().resolvedOptions().timeZone);
  const now=new Date(), np=tzParts(now,tz);
  const ds=`${p2(np.day)}-${p2(np.month)}-${np.year}`;
  let url=`https://api.aladhan.com/v1/timings/${ds}?latitude=${loc.lat}&longitude=${loc.lon}`+
    `&method=${S.method}&school=${S.school}`;
  if(S.hlam>=1&&S.hlam<=3&&S.method!==4) url+=`&latitudeAdjustmentMethod=${S.hlam}`;
  const dst = S.dstMode==="plus"?60:S.dstMode==="minus"?-60:S.dstMode==="off"?-60:0;
  const d = await httpGet(url);
  if(!d||!d.data) throw new Error("prayer fetch failed");
  state.tz = S.tz || d.data.meta?.timezone || tz;
  const t=d.data.timings, off=S.offsets||{};
  const prayers = PRAYERS.map(k=>{
    let raw=(t[k]||"").match(/(\d{1,2}:\d{2})/);
    raw=raw?raw[1]:null;
    let mins=parseInt(off[k.toLowerCase()]||0,10)+dst;
    if(k==="Isha"&&S.ramadan&&d.data.date.hijri.month.number===9) mins+=30;
    if(raw&&mins){ const [h,m]=raw.split(":").map(Number); const tot=((h*60+m+mins)%1440+1440)%1440;
      raw=`${p2(Math.floor(tot/60))}:${p2(tot%60)}`; }
    return {key:k, name:k, time:raw};
  });
  const h=d.data.date.hijri;
  return {prayers, hijri:{day:+h.day,monthNum:h.month.number,month:h.month.en,year:h.year,days:h.month.days}};
}

let state={prayers:[],hijri:null,next:null,active:null,loc:null};
let hijriBoostCache={};

function hijriDisplay(){
  if(!state.hijri) return "";
  let {day,monthNum,month,year,days}=state.hijri;
  let d=day+(S.hijriOffset||0), m=monthNum, y=+year;
  const nextLen=c=>c===29?30:29;
  while(d>days){d-=days;m++;if(m>12){m=1;y++;}days=nextLen(days);}
  while(d<1){m--;if(m<1){m=12;y--;}days=nextLen(days);d+=days;}
  return `${d} ${month} ${y} AH`;
}

function updateClock(){
  const now=new Date(), nowMs=now.getTime();
  $("dayName").textContent=now.toLocaleDateString(undefined,{weekday:"long"});
  $("gregDate").textContent=now.toLocaleDateString(undefined,{day:"numeric",month:"long",year:"numeric"});
  $("hijriDate").textContent=hijriDisplay();
  $("methodName").textContent=METHODS.find(m=>m[0]===S.method)?.[1]||"";
  if(!state.prayers.length){ tickCountdown(); return; }

  const items=state.prayers.map(p=>{
    const tz=safeTz(state.tz||Intl.DateTimeFormat().resolvedOptions().timeZone);
    const d=p.time?instantFor(tz,p.time):null;
    let it={...p,dateObj:d,status:"past",rel:""};
    if(d){const diff=d.getTime()-nowMs;
      if(diff>0){it.status="upcoming";it.rel=relText(diff);}
      else it.rel=relText(diff);}
    return it;
  });
  let nextIdx=-1,activeIdx=-1;
  items.forEach((it,i)=>{ if(it.status==="upcoming"&&nextIdx===-1)nextIdx=i; if(it.status!=="upcoming")activeIdx=i; });
  if(nextIdx===-1){ // tomorrow Fajr
    const f=items.find(i=>i.key==="Fajr");
    if(f&&f.dateObj){f.dateObj=new Date(f.dateObj.getTime()+864e5);f.tomorrow=true;
      f.rel=relText(f.dateObj.getTime()-nowMs);nextIdx=items.indexOf(f);}
  }else if(nextIdx>0){items[nextIdx-1].status="active";items[nextIdx-1].rel="Now";}
  if(nextIdx!==-1)items[nextIdx].status="next";
  state.items=items; state.next=nextIdx!==-1?items[nextIdx]:null;
  state.active=activeIdx!==-1?items[activeIdx]:null;
  render(); tickCountdown(); maybeNotify();
}

function tickCountdown(){
  const np=state.next;
  if(!np||!np.dateObj){$("countChip").textContent="--:--:--";$("countLong").textContent="";return;}
  const diff=np.dateObj.getTime()-Date.now();
  if(diff<0){updateClock();return;}
  const h=Math.floor(diff/36e5),m=Math.floor(diff%36e5/6e4),s=Math.floor(diff%6e4/1e3);
  $("countChip").textContent=`${pad(h)}:${pad(m)}:${pad(s)}`;
  $("countLong").textContent=`${h}h ${pad(m)}m ${pad(s)}s left${np.tomorrow?" · tomorrow":""}`;
}

function render(){
  const chip=$("heroChip");
  chip.textContent=state.active?`ACTIVE · ${state.active.name.toUpperCase()}`:"NEXT PRAYER";
  $("nextName").textContent=state.next?state.next.name:"—";
  $("nextTime").textContent=state.next?fmtTime(state.next.time):"";
  const el=$("schedule"); el.innerHTML="";
  (state.items||[]).forEach(p=>{
    const row=document.createElement("div");
    row.className="prayer "+(p.status==="next"?"next":p.status);
    row.innerHTML=`<div class="badge">${p.name[0]}</div>
      <div class="pname">${p.name}</div>
      <div class="prel">${p.rel||""}</div>
      <div class="ptime">${fmtTime(p.time)}</div>`;
    el.appendChild(row);
  });
}

/* ---------- weather ---------- */
async function fetchWeather(loc){
  if(S.weather===false)return;
  const unit=S.unit==="fahrenheit"?"fahrenheit":"celsius";
  const d=await httpGet(`https://api.open-meteo.com/v1/forecast?latitude=${loc.lat}&longitude=${loc.lon}`+
    `&current=temperature_2m,apparent_temperature,weather_code`+
    `&daily=temperature_2m_max,temperature_2m_min&temperature_unit=${unit}&timezone=auto`);
  const c=d.current,[ic,lb]=WX[c.weather_code]||["🌡","—"];
  $("wxIcon").textContent=ic;
  $("wxTemp").textContent=Math.round(c.temperature_2m)+"°";
  $("wxPill").title=`${lb} · feels ${Math.round(c.apparent_temperature)}° · H${Math.round(d.daily.temperature_2m_max[0])}° L${Math.round(d.daily.temperature_2m_min[0])}°`;
}

/* ---------- notifications ---------- */
let notified=new Set();
async function maybeNotify(){
  if(!S.notify&&!S.adhan)return;
  if(!state.items)return;
  const now=Date.now(),key=new Date().toDateString();
  for(const p of state.items){
    if(!p.dateObj)continue;
    const k=key+p.key;
    const t=p.dateObj.getTime();
    if(now>=t&&now<t+120e3&&!notified.has(k)){
      notified.add(k);
      if(S.notify&&"Notification"in window&&Notification.permission==="granted")
        new Notification("It's time for "+p.name,{body:fmtTime(p.time)});
      if(S.adhan)playAdhan();
    }
  }
}
async function requestNotif(){
  if(S.notify&&"Notification"in window&&Notification.permission==="default")
    Notification.requestPermission();
}

/* ---------- boot ---------- */
async function boot(){
  applyTheme(); applyAccent(); applyAppearance(); buildMethodSelect(); buildOffsets(); bindUI();
  matchMedia("(prefers-color-scheme: light)").addEventListener?.("change",()=>{if(S.theme==="auto")applyTheme();});
  setInterval(updateClock,1000); setInterval(()=>refresh(false),30*60e3);
  await refresh(true);
}
async function refresh(first){
  try{
    const loc=await resolveLocation(); state.loc=loc;
    const r=await fetchPrayers(loc); state.prayers=r.prayers; state.hijri=r.hijri;
    updateClock(); fetchWeather(loc).catch(()=>{});
    setStatus("");
  }catch(e){ setStatus("Offline — cached data may be stale"); updateClock(); }
}
function setStatus(t){$("status").textContent=t;$("status").hidden=!t;}

/* ---------- UI bindings ---------- */
function applyTheme(){
  let t=S.theme;
  if(t==="auto")t=matchMedia("(prefers-color-scheme: light)").matches?"light":"dark";
  if(t==="light")document.documentElement.setAttribute("data-theme","light");
  else document.documentElement.removeAttribute("data-theme");
}
function applyAccent(){
  const c = S.accent==="custom" ? (S.accentCustom||"") : S.accent;
  if(c)document.documentElement.style.setProperty("--primary",c);
  else document.documentElement.style.removeProperty("--primary");
}
function applyAppearance(){
  const r=document.documentElement;
  r.setAttribute("data-bg",S.bg||"solid");
  r.style.setProperty("--bg-op",(S.bgOp??96)+"%");
  document.body.dataset.cards=S.cards||"filled";
  const app=$("app");
  app.dataset.hideTimer=S.showTimer===false?"":"";
  app.dataset.hideWx=S.showWx===false?"":"";
  app.dataset.hideHijri=S.showHijri===false?"":"";
  app.dataset.hideMethod=S.showMethod===false?"":"";
}
function buildMethodSelect(){
  $("sMethod").innerHTML=METHODS.map(m=>`<option value="${m[0]}"${m[0]===S.method?" selected":""}>${m[1]}</option>`).join("");
}
function buildOffsets(){
  $("offsets").innerHTML=OFFSETS.map(k=>
    `<label>${k[0].toUpperCase()+k.slice(1)}<input type="number" min="-60" max="60" value="${S.offsets[k]||0}" data-off="${k}"></label>`).join("");
}
function bindUI(){
  $("locBtn").onclick=async()=>{state.loc=await resolveLocation();refresh(true);};
  $("refreshBtn").onclick=()=>refresh(true);
  $("menuBtn").onclick=()=>{$("menu").hidden=!$("menu").hidden;};
  document.addEventListener("click",e=>{if(!e.target.closest("#menu,#menuBtn"))$("menu").hidden=true;});
  document.querySelectorAll("#menu [data-act]").forEach(b=>b.onclick=()=>{
    $("menu").hidden=true;
    if(b.dataset.act==="converter")$("convModal").hidden=false;
    if(b.dataset.act==="refresh")refresh(true);
    if(b.dataset.act==="settings")openSettings();
    if(b.dataset.act==="quran"&&window.MuslimQuran)window.MuslimQuran.open();
  });
  document.querySelectorAll(".close-modal").forEach(b=>b.onclick=()=>{
    b.closest(".modal").hidden=true;});
  document.querySelectorAll(".modal").forEach(m=>m.addEventListener("click",e=>{
    if(e.target===m)m.hidden=true;}));
  $("gBtn").onclick=()=>{
    const v=$("gIn").value.trim();if(!v)return;
    httpGet(`https://api.aladhan.com/v1/gToH/${v}`).then(d=>{
      $("gOut").textContent=d?.data?.hijri?`${d.data.hijri.day} ${d.data.hijri.month.en} ${d.data.hijri.year} AH`:"Failed";
    }).catch(()=>$("gOut").textContent="Failed");};
  $("hBtn").onclick=()=>{
    const v=$("hIn").value.trim();if(!v)return;
    httpGet(`https://api.aladhan.com/v1/hToG/${v}`).then(d=>{
      $("hOut").textContent=d?.data?.gregorian?.date||"Failed";
    }).catch(()=>$("hOut").textContent="Failed");};
  $("sCity").oninput=async e=>{
    const q=e.target.value.trim();const box=$("cityResults");box.innerHTML="";
    if(q.length<2)return;
    try{const d=await httpGet(`https://geocoding-api.open-meteo.com/v1/search?name=${encodeURIComponent(q)}&count=8&language=en&format=json`);
      (d.results||[]).forEach(r=>{const b=document.createElement("button");
        b.textContent=`${r.name}${r.admin1?", "+r.admin1:""}${r.country?" — "+r.country:""}`;
        b.onclick=()=>{S.locationMode="manual";S.lat=r.latitude;S.lon=r.longitude;
          if(r.timezone)S.tz=r.timezone;S.locationName=r.name+(r.country?", "+r.country:"");
          $("sLat").value=r.latitude;$("sLon").value=r.longitude;
          save();box.innerHTML="";refresh(true);};
        box.appendChild(b);});}catch(e){}};
  // settings field bindings
  const bind=(id,key)=>$(id)&&($(id).onchange=()=>{S[key]=$(id).value;save();refresh(true);});
  bind("sLocMode","locationMode");
  $("sMethod").onchange=e=>{S.method=+e.target.value;save();refresh(true);};
  $("sSchool").onchange=e=>{S.school=+e.target.value;save();refresh(true);};
  $("sHlam").onchange=e=>{S.hlam=+e.target.value;save();refresh(true);};
  $("sRamadan").onchange=e=>{S.ramadan=e.target.checked;save();refresh(true);};
  $("sFmt").onchange=e=>{S.timeFormat=e.target.value;save();updateClock();};
  $("sHijri").onchange=e=>{S.hijriOffset=+e.target.value;save();updateClock();};
  $("sNotify").onchange=e=>{S.notify=e.target.checked;save();requestNotif();};
  $("sAdhan").onchange=e=>{S.adhan=e.target.checked;save();};
  $("sWx").onchange=e=>{S.weather=e.target.value==="1";save();refresh(true);};
  $("sUnit").onchange=e=>{S.unit=e.target.value;save();refresh(true);};
  $("sTheme").onchange=e=>{S.theme=e.target.value;save();applyTheme();};
  $("sAccent").onchange=e=>{S.accent=e.target.value;save();applyAccent();};
  $("sLat").onchange=e=>{S.lat=e.target.value;save();};
  $("sLon").onchange=e=>{S.lon=e.target.value;save();};
  $("sTz").onchange=e=>{S.tz=e.target.value;save();};
  $("sLocationName");
  $("offsets").addEventListener("change",e=>{const k=e.target.dataset?.off;if(k){S.offsets[k]=+e.target.value;save();refresh(true);}});
  // ── new bindings ──
  $("sUseGps")&&( $("sUseGps").onclick=async()=>{
    setStatus("Getting GPS…");
    const loc=await gpsLocate();
    if(!loc){setStatus("GPS unavailable");return;}
    S.locationMode="gps";S.lat=loc.lat;S.lon=loc.lon;S.locationName="GPS";
    $("sLat").value=loc.lat;$("sLon").value=loc.lon;save();setStatus("");refresh(true);
  });
  $("sUseIp")&&( $("sUseIp").onclick=async()=>{
    setStatus("Detecting IP location…");
    const loc=await detectLocation();
    if(!loc){setStatus("IP lookup failed");return;}
    S.locationMode="ip";S.lat=loc.lat;S.lon=loc.lon;S.locationName=loc.name;
    $("sLat").value=loc.lat;$("sLon").value=loc.lon;save();setStatus("");refresh(true);
  });
  $("sVol")&&($("sVol").oninput=e=>{S.volume=+e.target.value;save();});
  $("sSound")&&($("sSound").onchange=e=>{
    S.sound=e.target.value;save();
    $("sSoundRow").hidden=S.sound!=="custom";
  });
  $("sSoundFile")&&($("sSoundFile").onchange=e=>{
    const f=e.target.files&&e.target.files[0];if(!f)return;
    if(f.size>1500000){setStatus("Sound too large (max ~1.5MB)");return;}
    const rd=new FileReader();
    rd.onload=()=>{localStorage.setItem("pc-sound-b64",rd.result);setStatus("");};
    rd.readAsDataURL(f);
  });
  $("sTestSound")&&($("sTestSound").onclick=()=>playAdhan());
  $("sBg")&&($("sBg").onchange=e=>{S.bg=e.target.value;save();applyAppearance();});
  $("sBgOp")&&($("sBgOp").oninput=e=>{S.bgOp=+e.target.value;save();applyAppearance();});
  $("sCards")&&($("sCards").onchange=e=>{S.cards=e.target.value;save();applyAppearance();});
  const tg=(id,key)=>$(id)&&($(id).onchange=e=>{S[key]=e.target.checked;save();applyAppearance();});
  tg("sShowTimer","showTimer");tg("sShowWx","showWx");tg("sShowHijri","showHijri");tg("sShowMethod","showMethod");
  $("sAccent")&&($("sAccent").onchange=e=>{
    S.accent=e.target.value;
    $("sAccentCustom").hidden=S.accent!=="custom";
    save();applyAccent();
  });
  $("sAccentCustom")&&($("sAccentCustom").oninput=e=>{S.accentCustom=e.target.value;save();applyAccent();});
}
function openSettings(){
  $("setModal").hidden=false;
  if(!S.tz)$("sTz").placeholder=state.tz||Intl.DateTimeFormat().resolvedOptions().timeZone||"auto";
  $("sMethod").value=S.method;$("sLocMode").value=S.locationMode;$("sLat").value=S.lat;$("sLon").value=S.lon;
  $("sTz").value=S.tz;$("sSchool").value=S.school;$("sHlam").value=S.hlam;
  $("sRamadan").checked=S.ramadan;$("sFmt").value=S.timeFormat;
  $("sHijri").value=S.hijriOffset;$("sNotify").checked=S.notify;
  $("sAdhan").checked=S.adhan;$("sWx").value=S.weather?"1":"0";
  $("sUnit").value=S.unit;$("sTheme").value=S.theme;$("sAccent").value=S.accent==="custom"?"custom":(S.accent||"");
  $("sVol").value=S.volume;$("sSound").value=S.sound||"bell";
  $("sSoundRow").hidden=(S.sound||"bell")!=="custom";
  $("sBg").value=S.bg||"solid";$("sBgOp").value=S.bgOp??96;$("sCards").value=S.cards||"filled";
  $("sAccentCustom").hidden=S.accent!=="custom";$("sAccentCustom").value=S.accentCustom||"#6750A4";
  $("sShowTimer").checked=S.showTimer!==false;$("sShowWx").checked=S.showWx!==false;
  $("sShowHijri").checked=S.showHijri!==false;$("sShowMethod").checked=S.showMethod!==false;
}
if("serviceWorker"in navigator)navigator.serviceWorker.register("sw.js").catch(()=>{});
boot();
