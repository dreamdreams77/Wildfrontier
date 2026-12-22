// Wild Frontier quality tiers - mobile-first adaptive rendering.
// charShadows: do characters cast real shadows (every tier also has soft contact shadows under them)?
// shadowEvery: seconds between shadow map redraws; 0 = only when the sun or the scenery changes.
// res: how far the resolution may drift from pixelRatio to hold a steady frame rate.
export const TIERS={
 low:{label:'Low',pixelRatio:.9,shadowMap:768,shadows:true,post:false,ao:false,grass:.28,foliage:.42,texture:256,physical:false,pcss:false,maxFps:30,mesh:.78,charShadows:false,shadowEvery:0,res:[.7,1.35],lod:'aggressive',shadowDistance:18},
 medium:{label:'Medium',pixelRatio:1.15,shadowMap:1536,shadows:true,post:false,ao:false,grass:.58,foliage:.72,texture:512,physical:false,pcss:false,maxFps:60,charShadows:true,shadowEvery:.08,res:[.65,1.25],lod:'balanced',shadowDistance:28},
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
  tick(now=performance.now(),mayRaise=true){   // changing size costs a frame, so only sharpen while the player stands still
   if(last===null){last=now;return}const dt=now-last;last=now;if(dt<=0||dt>1000)return;frames++;acc+=dt;if(acc<1000||frames<4)return;
   const ms=acc/frames;frames=acc=0;let s=scale;
   if(ms>25){good=0;if(raised)ceiling=Math.max(min,scale-.1);raised=false;s=scale-(ms>40?.2:.1)}
   else if(ms<18.5){if(!mayRaise)good=Math.min(good,2);else if(++good>=3){good=0;raised=scale+.1<=ceiling+.001;if(raised)s=scale+.1}else if(good===2)raised=false}
   else good=0;
   s=Math.round(Math.max(min,Math.min(ceiling,s))*100)/100;if(s!==scale){scale=s;onChange(s)}
  }};
}
