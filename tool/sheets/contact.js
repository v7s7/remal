// node tool/sheets/contact.js out cols cw ch files... : a sheet of built pictures
require('fs').mkdirSync('renders/sheets',{recursive:true});
const sharp=require('../../tool/art/node_modules/sharp');const [out,cols,cw,ch,...f]=process.argv.slice(2);
(async()=>{const c=[];for(const [i,n] of f.entries()){const b=await sharp(`assets/images/${n}.webp`).resize({width:+cw-8,height:+ch-8,fit:'inside'}).png().toBuffer();c.push({input:b,left:(i%cols)*cw+4,top:Math.floor(i/cols)*ch+4})}
await sharp({create:{width:cols*cw,height:Math.ceil(f.length/cols)*ch,channels:3,background:'#c9b79a'}}).composite(c).png().toFile(`renders/sheets/${out}.png`)})()
