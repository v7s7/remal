// node tool/sheets/shotsheet.js out cols width shotNames... : many screenshots on one picture
require('fs').mkdirSync('renders/sheets',{recursive:true});
const sharp=require('../../tool/art/node_modules/sharp');const [out,cols,cw,...f]=process.argv.slice(2);
(async()=>{const c=[];let ch=0;for(const [i,n] of f.entries()){const {data,info}=await sharp(`renders/shots/${n}.png`).resize({width:+cw-6}).png().toBuffer({resolveWithObject:true});ch=Math.max(ch,info.height+6);c.push([data,i])}
await sharp({create:{width:cols*cw,height:Math.ceil(f.length/cols)*ch,channels:3,background:'#222'}}).composite(c.map(([input,i])=>({input,left:(i%cols)*cw+3,top:Math.floor(i/cols)*ch+3}))).png().toFile(`renders/sheets/${out}.png`)})()
