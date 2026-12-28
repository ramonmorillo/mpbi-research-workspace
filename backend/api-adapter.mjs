// Inactive integration boundary. No credentials, external dependency, automatic network calls,
// storage, or import from the offline app. Inject an approved supabase-js client in a future test.
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const id=x=>{if(typeof x!=='string'||!uuid.test(x))throw Error('INVALID_ID');return x};
const text=(x,max=600)=>{if(typeof x!=='string'||!x.trim()||x.trim().length>max)throw Error('INVALID_TEXT');return x.trim()};
const code=x=>{if(typeof x!=='string'||!/^[A-Z][A-Z0-9-]{1,23}$/.test(x))throw Error('INVALID_ITEM_CODE');return x};
const ver=x=>{if(!Number.isInteger(x)||x<=0)throw Error('INVALID_VERSION');return x};
const one=(x,list)=>{if(!list.includes(x))throw Error('INVALID_ENUM');return x};
export function createApiAdapter(client){
 if(!client||typeof client.auth?.getUser!=='function'||typeof client.schema!=='function')throw Error('INVALID_CLIENT');
 async function call(name,args={}){
  // getUser validates the session via Auth; database still independently authorizes every RPC.
  const {data,error}=await client.auth.getUser();if(error||!data?.user?.id||data.user.is_anonymous===true)throw Error('AUTH_REQUIRED');
  const r=await client.schema('mpbi_api').rpc(name,args);
  if(r.error){const err=Error('RPC_FAILED');err.code=typeof r.error.code==='string'?r.error.code:'UNKNOWN';throw err;}
  return r.data;
 }
 const sr=(study,round)=>({p_study:id(study),p_round:id(round)});
 return Object.freeze({
  context:async()=>{const r=await call('workspace_context');if(!Array.isArray(r)||r.some(x=>x.synthetic!==true))throw Error('NON_SYNTHETIC_OR_INVALID_CONTEXT');return r},
  panelRound:(study,round)=>call('panel_round',sr(study,round)),
  coordinatorRound:(study,round)=>call('coordinator_round',sr(study,round)),
  analystExport:(study,round)=>call('analyst_export',sr(study,round)),
  saveAnswer:(study,round,item,criterion,rating,abstain=false)=>{
   if(typeof abstain!=='boolean'||(abstain?rating!==null:(!Number.isInteger(rating)||rating<1||rating>9)))throw Error('INVALID_RATING');
   return call('save_answer',{...sr(study,round),p_item:code(item),p_criterion:one(criterion,['relevance','clarity','feasibility']),p_rating:rating,p_abstain:abstain})},
  saveAnswersBatch:(study,round,answers)=>{
   if(!Array.isArray(answers)||answers.length<1||answers.length>50)throw Error('INVALID_BATCH');
   const keys=new Set();const batch=answers.map(a=>{const item=code(a.item),criterion=one(a.criterion,['relevance','clarity','feasibility']);const k=item+'|'+criterion;if(keys.has(k)||typeof a.abstain!=='boolean'||(a.abstain?a.rating!==null:(!Number.isInteger(a.rating)||a.rating<1||a.rating>9)))throw Error('INVALID_BATCH');keys.add(k);return {item,criterion,rating:a.rating,abstain:a.abstain};});
   return call('save_answers_batch',{...sr(study,round),p_answers:batch});},
  submit:(study,round)=>call('submit',sr(study,round)),
  transition:(study,round,target)=>call('transition',{...sr(study,round),p_target:one(target,['open','closed','released'])}),
  evidenceSnapshot:study=>call('evidence_snapshot',{p_study:id(study)}),
  addSource:(study,citation,doi=null)=>{let d=doi===null||doi===''?null:text(doi,200).replace(/^https?:\/\/(?:dx\.)?doi\.org\//i,'').replace(/^doi:\s*/i,'').toLowerCase();if(d&&!/^10\.\d{4,9}\/[a-z0-9._;()/:+-]+$/.test(d))throw Error('INVALID_DOI');return call('evidence_add_source',{p_study:id(study),p_citation:text(citation,500),p_doi:d})},
  reviewSource:(study,source,state,note)=>call('evidence_review_source',{p_study:id(study),p_source:id(source),p_state:one(state,['reviewed','excluded']),p_note:text(note)}),
  addLink:(study,source,item,version,note,limitations)=>call('evidence_add_link',{p_study:id(study),p_source:id(source),p_item:code(item),p_version:ver(version),p_note:text(note),p_limitations:text(limitations)}),
  reviewLink:(study,link,state,note,limitations)=>call('evidence_review_link',{p_study:id(study),p_link:id(link),p_state:one(state,['reviewed','excluded']),p_note:text(note),p_limitations:text(limitations)}),
  proposeDecision:(study,item,version,round,action,rationale,links=[])=>{
   if(!Array.isArray(links)||links.length>30||new Set(links.map(x=>id(x).toLowerCase())).size!==links.length)throw Error('INVALID_LINKS');
   return call('decision_propose',{p_study:id(study),p_item:code(item),p_version:ver(version),p_round:round===null?null:id(round),p_action:one(action,['retain','revise','remove','defer']),p_rationale:text(rationale),p_links:links.map(id)})},
  reviewDecision:(study,decision,state,note)=>call('decision_review',{p_study:id(study),p_decision:id(decision),p_state:one(state,['approved','rejected']),p_note:text(note)})
 });
}

