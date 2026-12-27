#!/usr/bin/env node
// Publish only the selected static giveaway assets, never internal prompts or motion experiments.
const fs=require('node:fs');
const path=require('node:path');
const crypto=require('node:crypto');
const assert=require('node:assert/strict');
const sharp=require('../site/node_modules/sharp');
const root=path.resolve(__dirname,'..');
const pack=path.join(root,'Artwork/wallpaper-pack-2026-10-28');
const target=path.join(root,'site/public/wallpapers');
(async()=>{
const input=JSON.parse(fs.readFileSync(path.join(pack,'validation.json'),'utf8'));
assert.equal(input.count,24);assert.equal(input.catalogEntries,12);
for(const folder of ['images','previews'])fs.mkdirSync(path.join(target,folder),{recursive:true});
const names=[...new Set(input.images.map(e=>e.slug))];
const entries=[];
for(const slug of names){
assert.ok(!['locket','photo-print'].includes(slug));
const pair=input.images.filter(e=>e.slug===slug);assert.equal(pair.length,2);
const entry={slug,name:pair[0].name};
for(const e of pair){
const name=slug+'-'+e.mode;
const source=path.join(pack,'Lucky-Dangle-Wallpapers',e.relativePath);
const download='/wallpapers/images/'+name+'.jpg';
fs.copyFileSync(source,path.join(root,'site/public',download));
for(const width of [360,720])await sharp(source).resize({width}).webp({quality:82}).toFile(path.join(target,'previews',name+'-'+width+'.webp'));
entry[e.mode]={download,preview:'/wallpapers/previews/'+name+'-360.webp',previewLarge:'/wallpapers/previews/'+name+'-720.webp',bytes:e.bytes,sha256:e.sha256};
}
entries.push(entry);
}
const zip=fs.readFileSync(path.join(pack,'Lucky-Dangle-Wallpapers.zip'));
fs.writeFileSync(path.join(target,'lucky-dangle-wallpapers.zip'),zip);
const data={width:1440,height:3120,count:24,pack:{href:'/wallpapers/lucky-dangle-wallpapers.zip',bytes:zip.length,sha256:crypto.createHash('sha256').update(zip).digest('hex')},charms:entries};
fs.writeFileSync(path.join(root,'site/src/data/wallpapers.json'),JSON.stringify(data,null,2)+'\n');
console.log(JSON.stringify({charms:entries.length,wallpapers:input.count,previews:entries.length*4,zipBytes:zip.length}));
})().catch(e=>{console.error(e);process.exitCode=1});
