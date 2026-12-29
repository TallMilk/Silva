import fs from "node:fs";
import {getDocument} from "pdfjs-dist/legacy/build/pdf.mjs";
async function read(file){
 const doc=await getDocument({data:new Uint8Array(fs.readFileSync(file+'.pdf')),useSystemFonts:false}).promise;
 const data=[]
 for(let i=1;i<=doc.numPages;i++){
 const p=await doc.getPage(i),t=await p.getTextContent()
 data.push(t.items.map(x=>[x.str,x.transform,x.width,x.height]))
 }
 await doc.cleanup()
 return JSON.stringify(data)
}
for(const [a,b] of [['resume','plain'],['finished','plain'],['proof','baseline'],['field','field-plain']]){
 let s=await read(a),t=await read(b)
 if(s!==t)throw Error(a+' mismatch')
 console.log(a,'matches',b)
}
