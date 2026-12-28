// Execute the actual browser bundle against a minimal DOM, without contacting Supabase.
// This regression catches config argument shape and module startup failures even if build succeeds.
import assert from 'node:assert/strict';
import {build} from 'esbuild';import {mkdtemp,rm} from 'node:fs/promises';import {tmpdir} from 'node:os';import {join} from 'node:path';import {pathToFileURL} from 'node:url';
class Element{constructor(tag){this.tagName=tag;this.children=[];this.textContent='';this.listeners={};this.hidden=false;this.disabled=false;this.value='';}append(...nodes){this.children.push(...nodes)}replaceChildren(...nodes){this.children=nodes}addEventListener(type,fn){this.listeners[type]=fn}setAttribute(){}}
function makeDOM(){const ids=Object.fromEntries(['language','subtitle','notice','logout','login','context','round','message'].map(x=>[x,new Element('div')]));globalThis.document={documentElement:{},getElementById:id=>ids[id],createElement:tag=>new Element(tag)};return ids;}
let network=0;globalThis.fetch=async()=>{network++;throw Error('Network disabled for startup test')};
const dir=await mkdtemp(join(tmpdir(),'mpbi-startup-'));const errors=[];const log=console.error;console.error=(...args)=>errors.push(args.join(' '));
try{
 const fixture={url:'https://hnytylarjtcoakboomws.supabase.co',key:'sb_publishable_fake_only_test_123'};
 const run=async(config,name)=>{const file=join(dir,`${name}.mjs`);await build({entryPoints:['live/app.mjs'],bundle:true,format:'esm',platform:'browser',outfile:file,define:{'__MPBI_CONFIG__':JSON.stringify(config)},minify:true});const ids=makeDOM();await import(pathToFileURL(file).href);return ids;};
 const ids=await run(fixture,'valid');const form=ids.login.children[0];assert.equal(form?.tagName,'form');assert.equal(form.children[1].children.length,5);assert.equal(form.children[3].type,'password');assert.equal(form.children[4].textContent,'Acceder');assert.match(ids.notice.textContent,/SOLO PRUEBAS/);assert.equal(errors.length,0);assert.equal(network,0);
 const bad=await run({...fixture,key:'sb_secret_not_allowed'},'invalid');assert.match(bad.notice.textContent,/No se ha podido iniciar/);assert.match(bad.message.textContent,/No introduzcas credenciales/);assert.equal(bad.login.children.length,0);assert.equal(network,0);assert.deepEqual(errors,['MPBI_STARTUP_FAILED INVALID_PILOT_CONFIG']);
 if(process.argv.includes('--built')){const published=makeDOM();await import(new URL('../dist/live/app.js',import.meta.url));assert.equal(published.login.children[0]?.tagName,'form');assert.equal(published.login.children[0].children[1].children.length,5);assert.match(published.notice.textContent,/SOLO PRUEBAS/);assert.equal(network,0);}
 console.log('Live bundled startup regression passed: valid config displays five test accounts, invalid config shows safe error, zero network calls.');
}finally{console.error=log;await rm(dir,{recursive:true,force:true});}
