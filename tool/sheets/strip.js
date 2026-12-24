// node tool/sheets/strip.js out cols x y w h scale prefix from to step
require('fs').mkdirSync('renders/sheets',{recursive:true});
const sharp=require('../../tool/art/node_modules/sharp');const [,,out,cols,x,y,w,h,k,pre,a,b,st]=process.argv;
(async()=>{const list=[];for(let i=+a;i<=+b;i+=+(st||1))list.push(i);const W=Math.round(w*k),H=Math.round(h*k);
const im=await Promise.all(list.map((i,n)=>sharp(`renders/shots/${pre}${String(i).padStart(2,'0')}.png`).extract({left:+x,top:+y,width:+w,height:+h}).resize(W,H).png().toBuffer().then(input=>({input,left:(n%cols)*(W+4),top:Math.floor(n/cols)*(H+4)}))));
await sharp({create:{width:cols*(W+4),height:Math.ceil(list.length/cols)*(H+4),channels:3,background:'#fff'}}).composite(im).png().toFile(`renders/sheets/${out}.png`)})();
