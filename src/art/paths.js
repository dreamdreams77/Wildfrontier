import * as THREE from 'three';
import { rng } from './noise.js';
import { CREEK, creekX } from './kenney-layout.js';

// The reserve's footpaths: winding clay tracks between the buildings, over both bridges and out through the safari gate.
// One distance map drives the ground shader, keeps plants off the path and lines the woodland stretches with pebbles.
const P=[
 {w:.85,stones:1,p:[[-15.5,-1.6],[-12,-2],[-8,-1.2],[-5,1.2],[-2,4.2],[1,5],[3.7,4.45]]},                 // station to the west bridgehead
 {w:.85,stones:1,p:[[12.1,2.0],[13.6,1.0],[15.2,.35],[17,.1]]},                                             // east bridgehead to the gate
 {w:.7,stones:1,p:[[-17.4,-6.2],[-16,-4],[-15.5,-1.6],[-16.4,1],[-17.6,3.4]]},                              // lodge and clinic
 {w:.7,stones:1,p:[[-16.2,12.4],[-11,12.2],[-5.4,11.2],[-2.6,8.2],[-1.6,4.6]]},                             // cabin
 {w:.65,stones:1,p:[[-2,4.2],[0,1.2],[.6,-3],[.5,-6.8]]},                                                   // north to the upper bridge
 {w:.65,stones:1,p:[[8.9,-9.2],[10.4,-6.4],[10.8,-3],[12.4,-.2],[14.2,.7]]},
 {w:.95,stones:0,p:[[17,.1],[20,.6],[22.6,2.6],[26,5.6],[31,3.2],[38,-3]]},                                 // savanna tracks
 {w:.8,stones:0,p:[[26,5.6],[24.6,1],[24,-4]]},{w:.8,stones:0,p:[[21.6,1.6],[21,6],[21,11]]},
];
export const PATHS=P.map(({w,stones,p})=>({w,stones,pts:new THREE.CatmullRomCurve3(p.map(([x,z])=>new THREE.Vector3(x,0,z)),false,'centripetal').getSpacedPoints(p.length*7).map(v=>[v.x,v.z])}));
for(const p of PATHS)p.box=[0,1].flatMap(k=>[Math.min(...p.pts.map(q=>q[k])),Math.max(...p.pts.map(q=>q[k]))]);

// metres from the edge of the nearest path (negative on it, exact up to 3.5); `skip` leaves one path out
export function pathEdge(x,z,skip=-1){
 let best=99;
 for(let k=0;k<PATHS.length;k++){if(k===skip)continue;const {w,pts,box}=PATHS[k];
  if(x<box[0]-4.5||x>box[1]+4.5||z<box[2]-4.5||z>box[3]+4.5)continue;
  for(let i=1;i<pts.length;i++){const [ax,az]=pts[i-1],[bx,bz]=pts[i],dx=bx-ax,dz=bz-az,t=Math.max(0,Math.min(1,((x-ax)*dx+(z-az)*dz)/(dx*dx+dz*dz||1)));const d=Math.hypot(x-ax-dx*t,z-az-dz*t)-w;if(d<best)best=d}}
 return best;
}
export const onPath=(x,z,room=.25)=>pathEdge(x,z)<room;
// metres from the middle of the creek, measured across the flow
export const creekDist=(x,z)=>Math.abs(z)>CREEK.half+1.5?9:Math.abs(x-creekX(z))*Math.cos(CREEK.angle);

// R: distance to the path edge, G: distance to the creek (both 0..1), over the whole ground plane
export function maskTexture(size,cx,N=256){
 const d=new Uint8Array(N*N*4);
 for(let j=0;j<N;j++)for(let i=0;i<N;i++){
  const x=cx+((i+.5)/N-.5)*size,z=((j+.5)/N-.5)*size,k=(j*N+i)*4;
  const inside=x>-22&&x<42&&Math.abs(z)<16;
  d[k]=inside?Math.max(0,Math.min(255,(pathEdge(x,z)+1)/4*255)):255;d[k+1]=Math.min(255,creekDist(x,z)/8*255);d[k+3]=255;
 }
 const t=new THREE.DataTexture(d,N,N);t.magFilter=t.minFilter=THREE.LinearFilter;t.needsUpdate=true;return t;
}
// Tiling cracked-clay pattern: 0 in the cracks, 1 on the slabs.
export function crackTexture(N=128,cells=5){
 const r=rng(12),pt=[];for(let i=0;i<cells*cells;i++)pt.push([r(),r()]);const d=new Uint8Array(N*N*4);
 for(let y=0;y<N;y++)for(let x=0;x<N;x++){const u=x/N*cells,v=y/N*cells,cx=Math.floor(u),cy=Math.floor(v);let a=9,b=9;
  for(let j=-1;j<=1;j++)for(let i=-1;i<=1;i++){const q=pt[((cy+j+cells)%cells)*cells+(cx+i+cells)%cells],e=Math.hypot(cx+i+q[0]*.8-u,cy+j+q[1]*.8-v);if(e<a){b=a;a=e}else if(e<b)b=e}
  const k=(y*N+x)*4;d[k]=d[k+1]=d[k+2]=Math.min(255,(b-a)*5*255);d[k+3]=255}
 const t=new THREE.DataTexture(d,N,N);t.wrapS=t.wrapT=THREE.RepeatWrapping;t.magFilter=THREE.LinearFilter;t.minFilter=THREE.LinearMipmapLinearFilter;t.generateMipmaps=true;t.needsUpdate=true;return t;
}

// Flat pebbles pressed into both edges of the woodland paths, one instanced draw call.
const STONE=['#8d8488','#6e6a78','#c9b79c','#a88478','#9a8a76','#d8c8ac','#7c7684'];
export function buildPebbles(){
 const r=rng(64),list=[];
 PATHS.forEach(({w,stones,pts},k)=>{if(!stones)return;
  for(const side of [-1,1]){let wait=0;
   for(let i=1;i<pts.length;i++){const [ax,az]=pts[i-1],[bx,bz]=pts[i],len=Math.hypot(bx-ax,bz-az),nx=-(bz-az)/len,nz=(bx-ax)/len;
    while(wait<len){const s=.13+r()*.13,off=w+.06+r()*.14,x=ax+(bx-ax)*wait/len+nx*side*off,z=az+(bz-az)*wait/len+nz*side*off;wait+=s*2+r()*.12;
     if(pathEdge(x,z,k)<.1||creekDist(x,z)<2.6)continue;list.push([x,z,s,Math.atan2(nx,nz)])}
    wait-=len}}});
 const g=new THREE.SphereGeometry(1,8,5);const p=g.attributes.position;for(let i=0;i<p.count;i++)if(p.getY(i)<0)p.setY(i,p.getY(i)*.4);
 const im=new THREE.InstancedMesh(g,new THREE.MeshStandardMaterial({roughness:.9}),list.length),m=new THREE.Matrix4(),q=new THREE.Quaternion(),c=new THREE.Color(),up=new THREE.Vector3(0,1,0);
 list.forEach(([x,z,s,a],i)=>{q.setFromAxisAngle(up,a+(r()-.5)*.7);m.compose(new THREE.Vector3(x,.02,z),q,new THREE.Vector3(s*(1.05+r()*.4),s*(.42+r()*.25),s*.85));im.setMatrixAt(i,m);im.setColorAt(i,c.set(STONE[(r()*STONE.length)|0]))});
 im.receiveShadow=true;im.castShadow=false;im.name='pebbles';im.computeBoundingSphere();return im;
}
