import {summarize} from './consensus.mjs';
import {descriptive} from './analytics.mjs';

export const CRITERIA=['relevance','clarity','feasibility'];
export const ITEMS=[
{id:'PH-01',domain:'pharm',es:'Incluir un indicador de exposición a medicamentos con carga farmacológica.',en:'Include an indicator of medication exposure contributing to pharmacological burden.'},
{id:'RC-01',domain:'regimen',es:'Medir la complejidad de administración del régimen terapéutico.',en:'Measure the administration complexity of the therapeutic regimen.'},
{id:'SC-01',domain:'social',es:'Evaluar la capacidad de gestionar el tratamiento y el apoyo disponible.',en:'Assess capacity to manage treatment and available support.'},
{id:'CF-01',domain:'functional',es:'Evaluar el impacto funcional relacionado con la farmacoterapia.',en:'Assess functional impact related to pharmacotherapy.'},
{id:'TE-01',domain:'tech',es:'Evaluar la carga relacionada con dispositivos y tecnología sanitaria.',en:'Assess the burden associated with devices and health technology.'},
{id:'TE-02',domain:'tech',es:'Distinguir la ausencia de necesidades digitales de las barreras de acceso.',en:'Distinguish lack of digital needs from access barriers.'}
];
export const CANDIDATES=Array.from({length:12},(_,i)=>'E'+String(i+1).padStart(2,'0'));
export const DEFAULT_CONFIG={accept:.8,opposition:.15,minN:5};
const deep=x=>JSON.parse(JSON.stringify(x));
const getRound=(s,id)=>{let r=s.rounds.find(x=>x.id===id);if(!r)throw Error('ROUND_NOT_FOUND');return r};
const eligible=(r,e)=>r.eligible.includes(e);
const checks=(r,e)=>{if(r.status!=='open')throw Error('ROUND_NOT_OPEN');if(!eligible(r,e))throw Error('NOT_ELIGIBLE');if(r.submissions[e]?.final)throw Error('ALREADY_SUBMITTED')};
function log(s,action,round,detail=''){s.log.push({at:new Date().toISOString(),action,round,detail})}
function round(id,items,participants,config,previous=null){return {id,status:'draft',items:deep(items),eligible:[...participants],config:deep(config),previous,submissions:{},feedback:null}}
export function createDemo(){
 const r=round(1,ITEMS,CANDIDATES,DEFAULT_CONFIG);r.status='open';
 const s={version:'0.2.0',rounds:[r],log:[]};
 const patterns=[[9,8,7,9,8,8,7,8],[8,9,8,7,8,7,5,8],[8,7,6,5,8,3,7,8],[9,9,8,7,8,9,9,7],[9,7,6,5,8,4,3,null],[8,8,8,8,8,8,8,8]];
 for(let i=0;i<8;i++){const e=CANDIDATES[i];const answers={};r.items.forEach((it,j)=>{answers[it.id]={};CRITERIA.forEach((c,k)=>{answers[it.id][c]=k===0?patterns[j][i]:patterns[(j+k)%patterns.length][i]})});r.submissions[e]={final:true,answers,submittedAt:'2026-12-25T09:00:00Z'}}
 log(s,'ROUND_OPEN',1,'synthetic seed');return s;
}
export function draftAnswer(s,id,e,item,criterion,value){
 const r=getRound(s,id);checks(r,e);if(!r.items.some(i=>i.id===item)||!CRITERIA.includes(criterion))throw Error('UNKNOWN_ITEM');
 if(value!==null&&(!Number.isInteger(value)||value<1||value>9))throw Error('INVALID_RATING');
 const sub=r.submissions[e]??={final:false,answers:{}};sub.answers[item]??={};sub.answers[item][criterion]=value;
}
export function submit(s,id,e){
 const r=getRound(s,id);checks(r,e);const sub=r.submissions[e];if(!sub||r.items.some(i=>CRITERIA.some(c=>!Object.hasOwn(sub.answers[i.id]??{},c))))throw Error('INCOMPLETE');
 sub.final=true;sub.submittedAt=new Date().toISOString();log(s,'SUBMIT',id,e);
}
export function start(s,id){const r=getRound(s,id);if(r.status!=='draft')throw Error('INVALID_TRANSITION');r.status='open';log(s,'ROUND_OPEN',id);}
export function close(s,id){const r=getRound(s,id);if(r.status!=='open')throw Error('INVALID_TRANSITION');r.status='closed';log(s,'ROUND_CLOSE',id);}
export function counts(r){let final=0,draft=0;for(const e of r.eligible){if(r.submissions[e]?.final)final++;else if(r.submissions[e])draft++}return {eligible:r.eligible.length,final,draft,pending:r.eligible.length-final-draft}}
function aggregate(r){const participants=r.eligible.filter(e=>r.submissions[e]?.final);return r.items.map(it=>({id:it.id,version:it.version??1,domain:it.domain,criteria:Object.fromEntries(CRITERIA.map(c=>{const ratings=participants.map(e=>r.submissions[e].answers[it.id]?.[c]??null);return [c,{...summarize(ratings,r.config),...descriptive(ratings)}]}))}))}
export function report(s,id){const r=getRound(s,id);if(!['closed','released'].includes(r.status))throw Error('ROUND_NOT_CLOSED');return r.feedback?deep(r.feedback):aggregate(r)}
export function release(s,id){const r=getRound(s,id);if(r.status!=='closed')throw Error('INVALID_TRANSITION');r.feedback=aggregate(r);r.status='released';log(s,'FEEDBACK_RELEASE',id);}
export function panelFeedback(s,id,e){const r=getRound(s,id);if(!eligible(r,e)||r.previous===null)return null;const p=getRound(s,r.previous);if(p.status!=='released')return null;const allowed=new Set(r.items.map(i=>i.id));return {rows:deep(p.feedback.filter(x=>allowed.has(x.id))),own:deep(p.submissions[e]?.final?p.submissions[e].answers:{})}}
export function nextRound(s,id,itemIds){const p=getRound(s,id);if(p.status!=='released'||s.rounds.some(r=>r.previous===id)||s.rounds.some(r=>['draft','open','closed'].includes(r.status)))throw Error('INVALID_TRANSITION');
 if(!Array.isArray(itemIds)||!itemIds.length||new Set(itemIds).size!==itemIds.length||itemIds.some(i=>!p.items.some(it=>it.id===i)))throw Error('INVALID_SELECTION');
 const n=Math.max(...s.rounds.map(r=>r.id))+1;const r=round(n,p.items.filter(it=>itemIds.includes(it.id)),p.eligible,p.config,p.id);s.rounds.push(r);log(s,'ROUND_CREATE',n,itemIds.join(';'));return n}
export function suggested(s,id){return report(s,id).filter(x=>CRITERIA.some(c=>!['accepted','rejected'].includes(x.criteria[c].status))||new Set(CRITERIA.map(c=>x.criteria[c].status)).size>1).map(x=>x.id)}
// Analytical export contains final submissions only. Explicit abstentions use NA. Unsubmitted assignments omitted.
export function csv(s,id){const r=getRound(s,id);if(!['closed','released'].includes(r.status))throw Error('ROUND_NOT_CLOSED');
 const header='round,panelist,item,item_version,criterion,rating,explicit_abstention,protocol_min_n,accept_threshold,opposition_threshold';
 const lines=[];for(const e of r.eligible){const sub=r.submissions[e];if(!sub?.final)continue;for(const it of r.items)for(const c of CRITERIA){const v=sub.answers[it.id][c];lines.push([id,e,it.id,it.version??1,c,v===null?'':v,v===null?1:0,r.config.minN,r.config.accept,r.config.opposition].join(','))}}
 return [header,...lines].join('\r\n')+'\r\n'}
