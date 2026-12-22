// Save files: the whole game (sanctuary and journal, photos included) as one JSON file the player keeps. A file is only
// ever read as data, checked before anything is replaced, and the game it replaces is kept as a backup.
export const SAVE_KEYS={sanctuary:'wildfrontier.sanctuary.v1',journal:'wildfrontier.journal.v1'};
export const MAX_SAVE_BYTES=20e6;
const isObj=v=>v&&typeof v==='object'&&!Array.isArray(v);
const parse=t=>{try{return JSON.parse(t)}catch{return null}};

// Names and notes from a file end up in the page, so characters that could form markup are swapped for look-alikes.
const plain=s=>s.replace(/</g,'‹').replace(/>/g,'›').replace(/"/g,'”');
const clean=v=>typeof v==='string'?plain(v):Array.isArray(v)?v.map(clean):isObj(v)?Object.fromEntries(Object.entries(v).map(([k,x])=>[plain(k),clean(x)])):v;

export function makeSaveFile(store,now=new Date()){
 const sanctuary=parse(store.getItem(SAVE_KEYS.sanctuary));if(!isObj(sanctuary))return null;
 const day=sanctuary.state&&sanctuary.state.day||1,pad=n=>String(n).padStart(2,'0');
 return {name:'wild-frontier-day-'+day+'-'+now.getFullYear()+'-'+pad(now.getMonth()+1)+'-'+pad(now.getDate())+'.json',
  text:JSON.stringify({game:'wild-frontier',format:1,savedAt:now.toISOString(),sanctuary,journal:parse(store.getItem(SAVE_KEYS.journal))})};
}
// `canLoad(sanctuary)` tries the save on a throwaway game, so a damaged file is refused before anything changes.
export function readSaveFile(text,canLoad=()=>true){
 const d=clean(parse(text)),bad=message=>({ok:false,message});
 if(!isObj(d)||d.game!=='wild-frontier')return bad('That is not a Wild Frontier save file.');
 if(d.format!==1)return bad('That file comes from a newer version of the game. Refresh the page and try again.');
 let ok=false;try{ok=isObj(d.sanctuary)&&!!canLoad(parse(JSON.stringify(d.sanctuary)))}catch{}
 if(!ok)return bad('That save file is damaged and cannot be loaded. Your game is unchanged.');
 const at=new Date(d.savedAt),day=Number(d.sanctuary.state&&d.sanctuary.state.day);
 return {ok:true,sanctuary:d.sanctuary,journal:isObj(d.journal)?d.journal:null,animals:d.sanctuary.animals.length,day:Number.isFinite(day)?Math.round(day):1,when:Number.isNaN(at.getTime())?'an unknown date':at.toLocaleDateString()};
}
// All or nothing: if the device runs out of storage half way, the previous game is put back.
export function applySaveFile(store,file){
 const old=Object.values(SAVE_KEYS).map(k=>[k,store.getItem(k)]);
 const put=(k,v)=>v===null||v===undefined?store.removeItem(k):store.setItem(k,v);
 try{store.setItem(SAVE_KEYS.sanctuary+'.backup',old[0][1]||'')}catch{}   // best effort
 try{put(SAVE_KEYS.sanctuary,JSON.stringify(file.sanctuary));put(SAVE_KEYS.journal,file.journal?JSON.stringify(file.journal):null);return true}
 catch{for(const [k] of old)store.removeItem(k);for(const [k,v] of old)try{put(k,v)}catch{}return false}
}
