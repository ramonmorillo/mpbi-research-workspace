// In-memory synthetic item bank. Future production must enforce these constraints server-side.
export const DOMAINS=['pharm','regimen','social','functional','tech'];
const clone=x=>JSON.parse(JSON.stringify(x));
const normalize=(x,version=1)=>({id:String(x.id).trim(),domain:x.domain,es:String(x.es??'').trim(),en:String(x.en??'').trim(),version,active:x.active!==false});
function validate(x){if(!/^[A-Z][A-Z0-9-]{1,23}$/.test(x.id)||!DOMAINS.includes(x.domain)||!x.es||!x.en||x.es.length>400||x.en.length>400)throw Error('INVALID_ITEM')}
function record(s,action,detail,round=null){s.log.push({at:new Date().toISOString(),action,round,detail})}
export function initBank(s,items){if(s.itemBank)return;const bank=items.map(x=>normalize(x));bank.forEach(validate);if(new Set(bank.map(x=>x.id)).size!==bank.length)throw Error('DUPLICATE_ID');s.itemBank=bank;s.itemHistory=bank.map(clone)}
export function listBank(s){return clone(s.itemBank??[])}
export function history(s,id){return clone((s.itemHistory??[]).filter(x=>x.id===id))}
export function saveItem(s,raw){
 const x=normalize(raw);validate(x);const prev=s.itemBank.find(i=>i.id===x.id);
 if(prev){if(prev.active!==x.active)throw Error('USE_ARCHIVE');if(prev.domain===x.domain&&prev.es===x.es&&prev.en===x.en)return clone(prev);x.version=prev.version+1;const i=s.itemBank.indexOf(prev);s.itemBank[i]=x}
 else {if(!x.active)throw Error('INVALID_ITEM');s.itemBank.push(x)}
 s.itemHistory.push(clone(x));record(s,'ITEM_VERSION',x.id+' v'+x.version);return clone(x)
}
export function setActive(s,id,active){const prev=s.itemBank.find(x=>x.id===id);if(!prev)throw Error('UNKNOWN_ITEM');if(typeof active!=='boolean')throw Error('INVALID_ITEM');if(prev.active===active)return clone(prev);const x={...prev,active,version:prev.version+1};s.itemBank[s.itemBank.indexOf(prev)]=x;s.itemHistory.push(clone(x));record(s,'ITEM_STATUS',id+' v'+x.version+' '+(active?'active':'archived'));return clone(x)}
export function applyBank(s,rid,ids){
 const r=s.rounds.find(x=>x.id===rid);if(!r||r.status!=='draft'||Object.keys(r.submissions).length)throw Error('ROUND_NOT_DRAFT');
 if(!Array.isArray(ids)||!ids.length||new Set(ids).size!==ids.length)throw Error('INVALID_SELECTION');
 const items=ids.map(id=>{const x=s.itemBank.find(i=>i.id===id&&i.active);if(!x)throw Error('UNKNOWN_OR_ARCHIVED');return clone(x)});
 r.items=items;record(s,'QUESTIONNAIRE_APPLIED',items.map(i=>i.id+' v'+i.version).join(';'),rid)
}
