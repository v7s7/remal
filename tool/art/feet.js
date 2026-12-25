// The middles of the two feet in the picture of a hero's legs, for `_feet` in
// lib/game/hero.dart:   cd tool/art && node feet.js
const sharp=require('sharp'),fs=require('fs');
const parts=Object.fromEntries([...fs.readFileSync('../../lib/core/art_data.g.dart','utf8').matchAll(/'(\w+)_low1': \(([-\d.]+), ([-\d.]+), ([-\d.]+), ([-\d.]+)\)/g)].map(m=>[m[1],m.slice(2).map(Number)]));
(async()=>{for(const id in parts){const [l,t,w,h]=parts[id],{data,info}=await sharp(`../../assets/images/h_${id}_0_low1.webp`).ensureAlpha().raw().toBuffer({resolveWithObject:true}),k=info.width/w;
 const from=Math.round(info.height-7*info.height/h),col=[];for(let x=0;x<info.width;x++){let n=0;for(let y=from;y<info.height;y++)if(data[(y*info.width+x)*4+3]>128)n++;col.push(n)}
 const runs=[];let a=-1;for(let x=0;x<=info.width;x++){if(col[x]>0&&a<0)a=x;if(!(col[x]>0)&&a>=0){if((x-a)/k>5)runs.push([a,x]);a=-1}}
 console.log(id,runs.map(([p,q])=>(l+(p+q)/2/k).toFixed(1)).join('  '))}})();
