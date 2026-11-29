"use strict";function renderConnect(){const e=$("#s-connect"),n=S.sources,t=S.scanning,o=s=>`<div class="reel r${s}">${"<i></i>".repeat(14)}</div>`,i=n.length>0;let a,c;t?(a=`Reading ${esc(t.label)}<span class="dots"><span>.</span><span>.</span><span>.</span></span>`,c=esc(S.scanNote||"Looking for the film rolls on it.")):i&&S.usbNote?(a="Couldn't read it",c=S.usbNote):i?(a=n.length===1?"Found it":`Found ${n.length} places`,c=n.length===1?"Opening it for you.":"Choose where to develop from."):(a='Waiting for your camera<span class="dots"><span>.</span><span>.</span><span>.</span></span>',c="Plug the EOS M in with its USB cable and switch it on. A memory card in a reader works too.");const u=n.map((s,h)=>{const p=s.kind==="camera",f=p?"Connected over USB":`Memory card \xB7 ${s.rolls?fmt.n(s.rolls,"roll"):fmt.n(s.raws,"photo")}`;return`<button class="tile" data-id="${esc(s.id)}" style="animation-delay:${h*90}ms"><span class="ti">${icon(p?"camera":"card",26)}</span>
      <span><b>${esc(s.label)}</b><span>${esc(f)}</span></span><span class="go">${icon("right",22)}</span></button>`}).join("");e.innerHTML=`<div class="hero">
    ${o(1)}${o(2)}
    <div class="hero-art">
      <svg class="cable" viewBox="0 0 430 340" aria-hidden="true">
        <path d="M70 152 C 22 152 14 232 68 272 S 176 330 232 352"/>
        <path class="pulse" d="M70 152 C 22 152 14 232 68 272 S 176 330 232 352"/>
        <rect class="plug" x="48" y="143" width="24" height="18" rx="4"/>
      </svg>
      <div class="pings"><i></i><i></i><i></i></div>
      ${ART.cameraHero()}
    </div>
    <h1>${a}</h1>
    <p>${c}</p>
    ${i||t?"":`<div class="row">
      <button class="btn" id="c-folder">${icon("folder",18)} Open a folder\u2026</button>
      <button class="btn ghost" id="c-help">Not showing up?</button></div>`}
    <div class="tiles">${u}</div>
    ${S.usbNote?'<div class="usb-note">Click the camera to try again. A card in a reader always works. <button class="btn small ghost" id="c-detail">Show details</button></div>':""}
  </div>`,$$(".tile",e).forEach(s=>s.onclick=()=>openSource(s.dataset.id));const r=$("#c-folder",e);r&&(r.onclick=chooseFolder);const l=$("#c-detail",e);l&&(l.onclick=()=>openLibrary("help"));const d=$("#c-help",e);d&&(d.onclick=()=>openLibrary("help")),e.classList.toggle("scanning",!!t)}async function openSource(e){try{await post("/api/source/open",{id:e})}catch(n){toast(n.message,!0)}}async function chooseFolder(){const e=await pickPath({title:"Open a folder of photos",confirm:"Open this folder",hint:"A card, or any folder with .CR2 files in it"});if(e)try{await post("/api/source/open",{path:e})}catch(n){toast(n.message,!0)}}let autoTimer=null;function maybeAutoOpen(){if(clearTimeout(autoTimer),S.screen!=="connect"||S.scanning||S.sources.length!==1)return;const e=S.sources[0];S.tried.has(e.id)||(autoTimer=setTimeout(()=>{S.screen!=="connect"||S.scanning||S.tried.has(e.id)||S.sources.length!==1||(S.tried.add(e.id),openSource(e.id))},1300))}on("sources",e=>{const n=S.sources;S.sources=e;for(const t of[...S.tried])e.some(o=>o.id===t)||S.tried.delete(t);if(S.gotSources&&n.length===0&&e.length){const t=e.find(o=>o.kind==="camera");toast(t?`${t.label} connected`:`${e[0].label} inserted`)}S.gotSources=!0,updateChrome(),S.screen==="connect"&&(renderConnect(),maybeAutoOpen())}),on("scanning",e=>{S.scanning=e,S.scanNote="",S.usbNote="",S.screen!=="connect"&&go("connect"),renderConnect()}),on("scan_progress",e=>{S.scanNote=e.note||"";const n=$("#s-connect .hero p");n&&(n.textContent=S.scanNote)}),on("scan_error",e=>{S.scanning=null,S.usbNote=e.error,toast(e.error,!0,6e3),renderConnect()}),on("rolls",e=>{const n=!S.data||S.data.source.id!==e.source.id;S.scanning=null,S.data=e,setupSelection(n),updateChrome(),renderRolls(),refreshStatus(),S.screen==="connect"&&go("rolls")});
