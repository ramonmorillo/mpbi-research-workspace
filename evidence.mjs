// Version-scoped, synthetic research traceability. Bibliographic candidates are from the
// published MPBI article; primary full texts have not been independently reviewed here.
const clone=x=>JSON.parse(JSON.stringify(x));
const SOURCE_SEED=[
 {id:'S001',citation:'Morillo-Verdugo R et al. The Multidimensional Pharmacotherapy Burden Index (MPBI): A proposed model integrating pharmacological, functional, social, and technological dimensions. Research in Social and Administrative Pharmacy, 2026.',doi:'10.1016/j.sapharm.2026.11.011',origin:'MPBI conceptual article'},
 {id:'S002',citation:'Hilmer SN et al. A drug burden index to define the functional burden of medications in older people. Arch Intern Med. 2007;167:781–787.',doi:'10.1001/archinte.167.8.781',origin:'MPBI reference 35'},
 {id:'S003',citation:'George J et al. Development and validation of the medication regimen complexity index. Ann Pharmacother. 2004;38:1369–1376.',doi:'10.1345/aph.1D479',origin:'MPBI reference 36'},
 {id:'S004',citation:'Chew LD et al. Brief questions to identify patients with inadequate health literacy. Fam Med. 2004;36:588–594.',doi:'',origin:'MPBI reference 38'},
 {id:'S005',citation:'Mahoney FI, Barthel DW. Functional evaluation: the Barthel index. Md State Med J. 1965;14:61–65.',doi:'',origin:'MPBI reference 40'},
 {id:'S006',citation:'Norman CD, Skinner HA. eHealth literacy: essential skills for consumer health in a networked world. J Med Internet Res. 2006;8:e9.',doi:'',origin:'MPBI reference 42'},
 {id:'S007',citation:'Parmanto B et al. Development of the Telehealth Usability Questionnaire (TUQ). Int J Telerehabil. 2016;8:3–10.',doi:'',origin:'MPBI reference 43'}
];
const CANDIDATES={'PH-01':['S002'],'RC-01':['S003'],'SC-01':['S004'],'CF-01':['S005'],'TE-01':['S006','S007'],'TE-02':['S006']};
const linkStates=['candidate','reviewed','excluded'];
const actions=['retain','revise','remove','defer'];
const field=(v,max=600)=>{const x=String(v??'').trim();if(!x||x.length>max)throw Error('INVALID_TEXT');return x};
const time=()=>new Date().toISOString();
function audit(s,action,detail,round=null){s.log.push({at:time(),action,round,detail})}
function getItem(s,id,version){if(!Number.isInteger(version)||!s.itemHistory?.some(x=>x.id===id&&x.version===version))throw Error('ITEM_VERSION_NOT_FOUND')}
function source(s,id){const x=s.evidence.sources.find(i=>i.id===id);if(!x)throw Error('UNKNOWN_SOURCE');return x}
function link(s,id){const x=s.evidence.links.find(i=>i.id===id);if(!x)throw Error('UNKNOWN_LINK');return x}
function decision(s,id){const x=s.evidence.decisions.find(i=>i.id===id);if(!x)throw Error('UNKNOWN_DECISION');return x}
const latest=x=>x.events[x.events.length-1];
function nextId(list,prefix){return prefix+String(list.length+1).padStart(3,'0')}
export function initEvidence(s){
 if(s.evidence)return;
 if(!s.itemHistory)throw Error('BANK_REQUIRED');
 s.evidence={sources:SOURCE_SEED.map(x=>({...x,events:[{at:'2026-12-25T00:00:00Z',state:'candidate',note:'Bibliographic seed; primary-source review pending.'}]})),links:[],decisions:[]};
 for(const item of s.itemHistory.filter(i=>i.version===1&&CANDIDATES[i.id])){
 for(const sid of ['S001',...CANDIDATES[item.id]])s.evidence.links.push({id:nextId(s.evidence.links,'L'),itemId:item.id,itemVersion:1,sourceId:sid,events:[{at:'2026-12-25T00:00:00Z',state:'candidate',note:sid==='S001'?'Conceptual origin of the illustrative domain item; not independent validation.':'Candidate anchor cited in the conceptual article; extraction and applicability pending.',limitations:'No primary-text review or evidence grading performed.'}]})}
}
export function normalizeDoi(value){let x=String(value??'').trim().replace(/^https?:\/\/(?:dx\.)?doi\.org\//i,'').replace(/^doi:\s*/i,'').toLowerCase();if(x&&!/^10\.\d{4,9}\/[a-z0-9._;()/:+-]+$/i.test(x))throw Error('INVALID_DOI');return x}
export function addSource(s,input){const citation=field(input.citation,500),doi=normalizeDoi(input.doi);if(s.evidence.sources.some(x=>(doi&&x.doi===doi)||x.citation.toLowerCase()===citation.toLowerCase()))throw Error('DUPLICATE_SOURCE');
 const x={id:nextId(s.evidence.sources,'S'),citation,doi,origin:'Manual synthetic entry',events:[{at:time(),state:'candidate',note:'Awaiting manual review.'}]};s.evidence.sources.push(x);audit(s,'SOURCE_ADDED',x.id);return clone(x)}
export function reviewSource(s,id,state,note){const x=source(s,id);if(!linkStates.includes(state)||state==='candidate'||latest(x).state!=='candidate')throw Error('INVALID_SOURCE_TRANSITION');x.events.push({at:time(),state,note:field(note)});audit(s,'SOURCE_REVIEW',id+' '+state);return clone(x)}
export function addLink(s,input){const {itemId,itemVersion,sourceId}=input;getItem(s,itemId,itemVersion);const src=source(s,sourceId);if(latest(src).state==='excluded')throw Error('SOURCE_EXCLUDED');if(s.evidence.links.some(x=>x.itemId===itemId&&x.itemVersion===itemVersion&&x.sourceId===sourceId))throw Error('DUPLICATE_LINK');
 const x={id:nextId(s.evidence.links,'L'),itemId,itemVersion,sourceId,events:[{at:time(),state:'candidate',note:field(input.note),limitations:field(input.limitations)}]};s.evidence.links.push(x);audit(s,'EVIDENCE_LINKED',x.id+' '+itemId+' v'+itemVersion);return clone(x)}
export function reviewLink(s,id,state,note,limitations){const x=link(s,id);if(!linkStates.includes(state)||state==='candidate'||latest(x).state!=='candidate')throw Error('INVALID_LINK_TRANSITION');if(state==='reviewed'&&latest(source(s,x.sourceId)).state!=='reviewed')throw Error('SOURCE_NOT_REVIEWED');x.events.push({at:time(),state,note:field(note),limitations:field(limitations)});audit(s,'EVIDENCE_REVIEW',id+' '+state);return clone(x)}
export function proposeDecision(s,input){
 const {itemId,itemVersion,action}=input;getItem(s,itemId,itemVersion);if(!actions.includes(action))throw Error('INVALID_ACTION');
 const roundId=input.roundId??null;if(roundId!==null){const r=s.rounds.find(x=>x.id===roundId);if(!r||!['closed','released'].includes(r.status)||!r.items.some(i=>i.id===itemId&&(i.version??1)===itemVersion))throw Error('ROUND_VERSION_MISMATCH')}
 let ids=input.linkIds??[];if(!Array.isArray(ids)||new Set(ids).size!==ids.length)throw Error('INVALID_LINKS');
 const refs=ids.map(id=>{const x=link(s,id);if(x.itemId!==itemId||x.itemVersion!==itemVersion||latest(x).state==='excluded'||latest(source(s,x.sourceId)).state==='excluded')throw Error('LINK_VERSION_MISMATCH');return {id:x.id,sourceId:x.sourceId,state:latest(x).state,sourceState:latest(source(s,x.sourceId)).state,event:clone(latest(x))}});
 const x={id:nextId(s.evidence.decisions,'D'),itemId,itemVersion,action,roundId,refs,events:[{at:time(),state:'proposed',note:field(input.rationale)}]};s.evidence.decisions.push(x);audit(s,'DECISION_PROPOSED',x.id,roundId);return clone(x)
}
export function reviewDecision(s,id,state,note){const x=decision(s,id);if(!['approved','rejected'].includes(state)||latest(x).state!=='proposed')throw Error('INVALID_DECISION_TRANSITION');x.events.push({at:time(),state,note:field(note)});audit(s,'DECISION_REVIEW',id+' '+state,x.roundId);return clone(x)}
export function snapshot(s){return {format:'mpbi-evidence-trace/1',synthetic:true,sources:clone(s.evidence.sources),links:clone(s.evidence.links),decisions:clone(s.evidence.decisions),itemVersions:clone(s.itemHistory)}}
export function coverage(s){const active=s.itemBank.filter(x=>x.active);const rows=active.map(i=>{const ls=s.evidence.links.filter(x=>x.itemId===i.id&&x.itemVersion===i.version&&latest(x).state!=='excluded'&&latest(source(s,x.sourceId)).state!=='excluded');return {id:i.id,version:i.version,domain:i.domain,candidate:ls.filter(x=>latest(x).state==='candidate').length,reviewed:ls.filter(x=>latest(x).state==='reviewed'&&latest(source(s,x.sourceId)).state==='reviewed').length}});return {active:rows.length,linked:rows.filter(x=>x.candidate+x.reviewed>0).length,reviewed:rows.filter(x=>x.reviewed>0).length,rows}}
const csvcell=x=>{let v=String(x??'');if(/^[=+\-@\t\r]/.test(v)||/^\s+[=+\-@]/.test(v))v="'"+v;return '"'+v.replace(/"/g,'""')+'"'};
const csv=(head,rows)=>[head,...rows].map(r=>r.map(csvcell).join(',')).join('\r\n')+'\r\n';
export function evidenceCsv(s){return csv(['item_id','item_version','source_id','citation','doi','source_review_state','link_id','link_review_state','note','limitations'],s.evidence.links.map(x=>{const src=source(s,x.sourceId),ev=latest(x);return [x.itemId,x.itemVersion,x.sourceId,src.citation,src.doi,latest(src).state,x.id,ev.state,ev.note,ev.limitations]}))}
export function decisionCsv(s){return csv(['decision_id','item_id','item_version','round','action','state','proposal_rationale','review_rationale','evidence_link_ids'],s.evidence.decisions.map(x=>[x.id,x.itemId,x.itemVersion,x.roundId,x.action,latest(x).state,x.events[0].note,x.events[1]?.note??'',x.refs.map(y=>y.id).join(';')]))}
