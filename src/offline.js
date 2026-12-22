// Offline play: a service worker keeps a copy of the whole game on the device (see tools/offline-plugin.js), and
// browsers that support it can add the game to the home screen.
export function registerOffline({toast,button}){
 const note=document.getElementById('offlineNote'),say=t=>{if(note)note.textContent=t};
 if(import.meta.env.PROD&&'serviceWorker' in navigator){
  const first=!navigator.serviceWorker.controller;
  addEventListener('load',()=>setTimeout(start,document.readyState==='complete'?0:1500));if(document.readyState==='complete')start();
  let begun=false;
  function start(){if(begun)return;begun=true;
   navigator.serviceWorker.register(import.meta.env.BASE_URL+'sw.js').then(()=>navigator.serviceWorker.ready).then(keepFonts).then(()=>{say('Ready to play offline.');if(first)toast('Wild Frontier can now be played offline.')}).catch(()=>say(''));
  }
 }
 // the fonts load before the worker takes over on a first visit: ask for them once more so they are stored too
 async function keepFonts(){
  if(!navigator.serviceWorker.controller)await Promise.race([new Promise(r=>navigator.serviceWorker.addEventListener('controllerchange',r,{once:true})),new Promise(r=>setTimeout(r,3000))]);
  const urls=performance.getEntriesByType('resource').map(e=>e.name).filter(u=>/^https:\/\/fonts\.(googleapis|gstatic)\.com\//.test(u));
  await Promise.all([...new Set(urls)].map(u=>fetch(u).catch(()=>{})));
 }
 let ask=null;
 addEventListener('beforeinstallprompt',e=>{e.preventDefault();ask=e;if(button)button.hidden=false});
 addEventListener('appinstalled',()=>{if(button)button.hidden=true});
 button?.addEventListener('click',async()=>{if(!ask)return;button.hidden=true;ask.prompt();await ask.userChoice;ask=null});
}
