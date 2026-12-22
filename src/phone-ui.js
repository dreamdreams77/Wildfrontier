// Phone layout: five big buttons along the bottom, and one "More" sheet holding everything used less often.
// The desktop controls are moved into the sheet rather than copied, so their ids, listeners and state stay the same.
const PHONE='(max-width:760px),(pointer:coarse) and (max-height:500px)';   // same rule as style.css: narrow screens, and phones held sideways
let phone=null;export const isPhone=()=>(phone||(phone=matchMedia(PHONE))).matches;
const TIER_NAMES=[['low','SMOOTH'],['medium','BALANCED'],['high','DETAILED']];

export function mountPhoneUI({world,files,onReserve}){
 const $=id=>document.getElementById(id),mq=matchMedia(PHONE),more=$('moreBtn');
 const sheet=document.createElement('section');sheet.id='moreSheet';sheet.hidden=true;sheet.setAttribute('role','dialog');sheet.setAttribute('aria-label','More');
 sheet.innerHTML='<header><h2>More</h2><button data-more="close" aria-label="Close">×</button></header><div class="more-grid"></div>'
  +'<div class="more-row"><span>Game speed</span><div class="more-speed"></div></div>'
  +'<div class="more-row"><span>Graphics</span><div class="speed-ctl more-tier">'+TIER_NAMES.map(([k,l])=>'<button data-tier="'+k+'">'+l+'</button>').join('')+'</div></div>'
  +'<div class="more-row"><span>Your game</span><div class="speed-ctl"><button data-file="save">SAVE FILE</button><button data-file="load">LOAD FILE</button></div></div>'
  +'<button id="installBtn" hidden>Add to home screen</button><p id="offlineNote" class="s-muted"></p><p id="smoothNote" class="s-muted"></p>';
 $('app').appendChild(sheet);
 const shut=document.createElement('button');shut.id='closeRail';shut.textContent='×';shut.setAttribute('aria-label','Close reserve page');shut.addEventListener('click',()=>document.body.classList.remove('rail-open'));document.querySelector('.left-rail').prepend(shut);
 const grid=sheet.querySelector('.more-grid');
 const reserve=document.createElement('button');reserve.className='quick-btn alt';reserve.id='reserveBtn';reserve.innerHTML='🌲 <span class="lbl">RESERVE</span>';
 // remember where each control lives on wide screens so rotating to landscape or resizing puts it back
 const moved=[['journalBtn',grid],['mapBtn',grid],['soundBtn',grid],['speedCtl',sheet.querySelector('.more-speed')]].map(([id,to])=>{const el=$(id),slot=document.createComment(id);el.before(slot);return {el,slot,to}});
 const setOpen=on=>{sheet.hidden=!on;more.setAttribute('aria-expanded',String(on));if(on){mark();const s=world.smoothness();$('smoothNote').textContent=s.fps?'Walking: '+s.fps+' frames a second on a '+s.screen+' Hz screen, '+s.uneven+'% uneven, longest '+s.worst+' ms, '+s.tier+' '+s.sharp+'%.':'Walk around for a minute, then open this again to see how smoothly the game runs.'}};
 const mark=()=>sheet.querySelectorAll('[data-tier]').forEach(b=>b.classList.toggle('on',b.dataset.tier===world.tier));
 function layout(){
  const phone=mq.matches;document.body.classList.toggle('phone',phone);if(!phone)setOpen(false);
  for(const m of moved)phone?m.to.appendChild(m.el):m.slot.after(m.el);
  if(phone)grid.appendChild(reserve);else reserve.remove();
 }
 mq.addEventListener('change',layout);layout();
 more.addEventListener('click',()=>setOpen(sheet.hidden));
 reserve.addEventListener('click',()=>{document.body.classList.toggle('rail-open');onReserve()});
 sheet.addEventListener('click',e=>{
  const t=e.target.closest('[data-tier]');if(t){world.setQuality(t.dataset.tier);mark();return}
  const f=e.target.closest('[data-file]');if(f){setOpen(false);f.dataset.file==='save'?files.exportGame():files.importGame();return}
  if(e.target.closest('[data-more],#journalBtn,#mapBtn,#reserveBtn'))setOpen(false);
 });
 // any other main button, or a tap on the world, puts the sheet and the reserve page away
 document.querySelector('.quickbar').addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;if(b!==more)setOpen(false);document.body.classList.remove('rail-open')});
 $('world').addEventListener('pointerdown',()=>{setOpen(false);if(mq.matches)document.body.classList.remove('rail-open')});
 return {close:()=>setOpen(false)};
}
