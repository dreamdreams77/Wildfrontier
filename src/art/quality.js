// Wild Frontier quality tiers - mobile-first adaptive rendering.
// charShadows: do characters cast real shadows (every tier also has soft contact shadows under them)?
// shadowEvery: seconds between shadow map redraws; 0 = only when the sun or the scenery changes.
// res: how far the resolution may drift from pixelRatio to hold a steady frame rate.
export const TIERS={
 low:{label:'Low',pixelRatio:.9,shadowMap:768,shadows:true,post:false,ao:false,grass:.28,foliage:.42,texture:256,physical:false,pcss:false,maxFps:30,mesh:.78,charShadows:false,shadowEvery:0,res:[.7,1.35],lod:'aggressive',shadowDistance:18},
 medium:{label:'Medium',pixelRatio:1.15,shadowMap:1536,shadows:true,post:false,ao:false,grass:.58,foliage:.72,texture:512,physical:false,pcss:false,maxFps:60,charShadows:false,shadowEvery:0,res:[.65,1.25],lod:'balanced',shadowDistance:28},
 high:{label:'High',pixelRatio:1.5,shadowMap:2048,shadows:true,post:true,ao:true,grass:.9,foliage:.95,texture:512,physical:true,pcss:true,maxFps:60,charShadows:true,shadowEvery:0.001,res:[.7,1],lod:'quality',shadowDistance:38},
};
export function detectTier(){
 try{const q=new URLSearchParams(location.search).get('quality');if(q&&TIERS[q])return q;const saved=localStorage.getItem('wildfrontier.quality');if(saved&&TIERS[saved])return saved}catch{}
 const coarse=typeof matchMedia==='function'&&matchMedia('(pointer:coarse)').matches;
 const mem=(typeof navigator!=='undefined'&&navigator.deviceMemory)||4,cores=(typeof navigator!=='undefined'&&navigator.hardwareConcurrency)||4;
 const small=typeof innerWidth!=='undefined'&&Math.min(innerWidth,innerHeight)<700;
 if(coarse||small)return mem>=6&&cores>=8?'medium':'low';
 return cores>=8&&mem>=8?'high':'medium';
}
export function createGovernor(onChange,start,canDrop=()=>true){
 let tier=start,frames=0,acc=0,slow=0,last=performance.now(),cooldown=0;const order=['high','medium','low'];
 return {get tier(){return tier},set(t){if(TIERS[t]&&t!==tier){tier=t;slow=0;cooldown=5000;onChange(t)}},tick(now=performance.now()){
  const dt=now-last;last=now;if(dt<=0||dt>1000)return;frames++;acc+=dt;cooldown=Math.max(0,cooldown-dt);
  if(acc>=1800){const fps=frames*1000/acc;frames=0;acc=0;const target=TIERS[tier].maxFps===30?26:50;const danger=TIERS[tier].maxFps===30?20:28;
   if(fps<danger&&cooldown===0&&canDrop()){slow++;if(slow>=2){const i=order.indexOf(tier);if(i<order.length-1){tier=order[i+1];slow=0;cooldown=7000;onChange(tier,fps)}}}else if(fps>=target)slow=0;return fps}
 }};
}

// Dynamic resolution: sharpen while there is time to spare, soften before the game starts to stutter. A step up that has
// to be undone lowers the ceiling, so the picture settles instead of flickering between two sizes.
export function createResolution(onChange,[min,max]=[.7,1.2]){
 let scale=1,frames=0,acc=0,good=0,ceiling=max,raised=false,last=null;
 return {get scale(){return scale},atMin:()=>scale<=min+.001,limits([a,b]){min=a;max=ceiling=b;const s=Math.max(a,Math.min(b,scale));if(s!==scale){scale=s;onChange(s)}},pause(){last=null;frames=acc=0},
  soften(){if(scale<=min+.001)return false;good=0;raised=false;scale=ceiling=Math.max(min,Math.round((scale-.1)*100)/100);onChange(scale);return true},
  tick(now=performance.now(),mayRaise=true,ideal=1000/60){   // changing size costs a frame, so only sharpen while the player stands still
   if(last===null){last=now;return}const dt=now-last;last=now;if(dt<=0||dt>1000)return;frames++;acc+=dt;if(acc<1000||frames<4)return;
   const ms=acc/frames;frames=acc=0;let s=scale;
   if(ms>ideal*1.5){good=0;if(raised)ceiling=Math.max(min,scale-.1);raised=false;s=scale-(ms>ideal*2.4?.2:.1)}
   else if(ms<ideal*1.11){if(!mayRaise)good=Math.min(good,2);else if(++good>=3){good=0;raised=scale+.1<=ceiling+.001;if(raised)s=scale+.1}else if(good===2)raised=false}
   else good=0;
   s=Math.round(Math.max(min,Math.min(ceiling,s))*100)/100;if(s!==scale){scale=s;onChange(s)}
  }};
}

// Even pacing. A phone that cannot quite draw every refresh of its screen shows some frames for one refresh and some for
// two or three, which looks jerky however high the average is. So: aim for about 60 a second at most, and keep to a beat.
// On a quick screen (90 Hz) every second refresh is still smooth, so take that as soon as a few frames come late. On a
// 60 Hz screen that would mean 30 a second, so first soften the picture (`soften`, true if it could) and only settle for
// the slower beat when many frames are late. Phones switch between 60 and 90 Hz by themselves: each rate keeps its own
// beat. While the player stands still it now and then tries the quicker beat again.
export function createPacer(soften=()=>false){
 let last=null,drawn=null,refresh=1000/60,seen=[],late=0,count=0,bad=0,wait=20000,still=0,share=0,gaps=[];
 const beats={};
 const rate=()=>refresh<9?120:refresh<13?90:60,base=()=>refresh<9?2:1;
 const slowest=()=>Math.max(1,Math.floor(34.5/refresh)),every=()=>Math.max(base(),Math.min(beats[rate()]||base(),slowest()));
 const reset=()=>{late=count=0},slower=()=>{const e=every();if(e>=slowest())return false;beats[rate()]=e+1;wait=Math.min(wait*2,300000);bad=0;reset();return true};
 return {get every(){return every()},get refresh(){return refresh},ideal:()=>Math.max(1000/60,every()*refresh),pause(){last=drawn=null;reset()},
  // what the player gets to see: refreshes and frames a second, and how many frames in a hundred break the beat
  report(){const g=gaps.slice().sort((a,b)=>a-b),m=g[g.length>>1]||0;return {screen:Math.round(1000/refresh),fps:m?Math.round(1000*g.length/g.reduce((a,b)=>a+b,0)):0,every:every(),uneven:g.length?Math.round(100*g.filter(x=>Math.abs(x-m)>refresh*.5).length/g.length):0,worst:Math.round(g.at(-1)||0)}},
  // call on every refresh; true when this one should be drawn
  due(now,moving=false){
   if(last!==null){const d=now-last;if(d>4&&d<250)seen.push(d);
    if(seen.length>=40){const v=seen.sort((a,b)=>a-b)[8],was=rate();seen=[];refresh=v<=24?v:1000/60;if(rate()!==was){bad=0;reset()}}
    if(!moving)still+=Math.min(d,250);else still=0}
   last=now;if(drawn===null){drawn=now;return true}
   const gap=now-drawn,e=every();if(gap<(e-.5)*refresh)return false;drawn=now;
   if(gap<250){count++;if(gap>(e+.5)*refresh)late++;if(moving){gaps.push(gap);if(gaps.length>300)gaps.shift()}}
   if(count>=60){share=late/count;reset();
    const quick=(e+1)*refresh<24;
    if(share>(quick?.06:.12)){if(++bad>=2){bad=0;if(quick)slower();else if(!soften()&&share>.2)slower()}}else bad=0}
   if(e>base()&&still>wait){still=0;beats[rate()]=e-1;reset()}
   return true}
 }}
