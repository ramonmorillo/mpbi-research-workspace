import assert from 'node:assert/strict';
class Element {
 constructor(tag){this.tagName=tag;this.children=[];this.textContent='';this.listeners={};this.hidden=false;this.disabled=false;this.value='';}
 append(...nodes){this.children.push(...nodes)} replaceChildren(){this.children=[]} addEventListener(type,fn){this.listeners[type]=fn} click(){if(!this.disabled)this.listeners.click?.()} change(value){this.value=value;this.listeners.change?.()}
}
const ids=Object.fromEntries(['language','subtitle','notice','back','logout','session','content','message'].map(x=>[x,new Element('div')]));
globalThis.document={documentElement:{},getElementById:id=>ids[id],createElement:tag=>new Element(tag)};
await import('../pilot/pilot.mjs');
const walk=function*(e){yield e;for(const c of e.children)yield* walk(c)};
const all=()=>Object.values(ids).flatMap(e=>[...walk(e)]);
const find=(text,tag)=>all().find(e=>e.textContent===text&&(!tag||e.tagName===tag));
async function until(fn){for(let i=0;i<100;i++){const result=fn();if(result)return result;await new Promise(r=>setTimeout(r,1));}throw Error('DOM shim timeout')}
const click=async text=>(await until(()=>{const e=find(text,'button');return e&&!e.disabled&&e})).click();
const change=async(id,value)=>(await until(()=>all().find(e=>e.id===id&&!e.disabled))).change(value);
await click('Experto');await change('relevance','9');await change('clarity','abstain');await change('feasibility','8');await click('Enviar respuesta definitiva');await until(()=>find('Respuesta definitiva','p'));
await until(()=>!ids.logout.disabled);ids.logout.click();await click('Coordinación');await until(()=>find('Finalizados: 1','p'));await click('Transición: closed');await click('Transición: released');await until(()=>find('Estado: released','p'));
await until(()=>!ids.logout.disabled);ids.logout.click();await click('Análisis');await click('Consultar exportación ficticia');const out=await until(()=>all().find(e=>e.tagName==='pre'));assert.equal(JSON.parse(out.textContent).length,3);ids.language.click();await until(()=>find('Role-based access pilot'));await until(()=>!ids.logout.disabled);ids.logout.click();await click('Recruiter');await until(()=>find('Recruitment reserved: cannot view responses or send invitations.'));console.log('Pilot UI DOM-shim flow passed (not a browser render).');
