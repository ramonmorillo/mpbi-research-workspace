import {createApiAdapter} from './api-adapter.mjs';

// The caller injects a dedicated memory-only Supabase client. Never create it with
// a service key or reuse a client whose session can change in another application.
const roles=new Set(['coordinator','analyst','panelist','recruiter']);
const statuses=new Set(['draft','open','closed','released']);
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const fail=code=>Object.assign(new Error(code),{code});
function validateContext(raw){
 if(!Array.isArray(raw))throw fail('INVALID_CONTEXT');
 const seen=new Set();
 return raw.map(s=>{
  if(!s||s.synthetic!==true||!uuid.test(s.study_id)||seen.has(s.study_id)||!roles.has(s.role)||typeof s.code!=='string'||typeof s.name!=='string'||!Array.isArray(s.rounds))throw fail('INVALID_CONTEXT');
  seen.add(s.study_id);const roundIds=new Set();
  const rounds=s.rounds.map(r=>{
   if(!r||!uuid.test(r.round_id)||roundIds.has(r.round_id)||!Number.isInteger(r.number)||r.number<1||!statuses.has(r.status)||(s.role==='panelist'&&r.status==='draft')||(s.role==='analyst'&&!['closed','released'].includes(r.status))||s.role==='recruiter')throw fail('INVALID_CONTEXT');
   roundIds.add(r.round_id);return {round_id:r.round_id,number:r.number,status:r.status};
  });
  return {study_id:s.study_id,code:s.code,name:s.name,role:s.role,synthetic:true,rounds};
 });
}
export function createSessionController(client,{onChange=()=>{}}={}){
 if(typeof client?.auth?.signInWithPassword!=='function'||typeof client.auth.signOut!=='function'||typeof client.auth.onAuthStateChange!=='function')throw fail('INVALID_AUTH_CLIENT');
 let bound=null,epoch=0,pending=null,closing=false,disposed=false;
 let state={phase:'signed-out',studies:[],error:null};
 const snapshot=()=>structuredClone(state);
 const publish=(phase,studies=[],error=null)=>{state={phase,studies,error};try{onChange(snapshot())}catch{/* observers cannot break auth */}};
 const invalidate=(reason='SESSION_ENDED')=>{epoch++;bound=null;publish('signed-out',[],reason);};
 const sub=client.auth.onAuthStateChange((event,session)=>{
  // Synchronous only: never call Supabase Auth from an Auth event callback.
  if(disposed)return;
  if(event==='SIGNED_OUT'||(bound&&session?.user?.id!==bound))invalidate();
 });
 async function verify(expected=null){
  const {data,error}=await client.auth.getUser();const user=data?.user;
  if(error||!user||!uuid.test(user.id)||user.is_anonymous===true||expected&&user.id!==expected)throw fail('AUTH_REQUIRED');
  return user.id;
 }
 // Verify the exact account again at each RPC boundary, not just any signed-in user.
 const guardedClient={auth:{getUser:async()=>{if(!bound)throw fail('AUTH_REQUIRED');const expected=bound,t=epoch;const id=await verify(expected);if(bound!==expected||epoch!==t||closing||disposed)throw fail('STALE_SESSION');return {data:{user:{id}},error:null};}},schema:name=>{if(!bound||closing||disposed)throw fail('AUTH_REQUIRED');return client.schema(name);}};
 const api=createApiAdapter(guardedClient);
 const assertCurrent=t=>{if(disposed||t!==epoch||closing)throw fail('STALE_SESSION');};
 function run(work,{login=false,write=false}={}){
  if(disposed||closing||pending)return Promise.reject(fail('BUSY_OR_CLOSED'));
  if(!login&&(!bound||state.phase!=='ready'))return Promise.reject(fail('AUTH_REQUIRED'));
  const t=epoch;
  const p=(async()=>{try{const result=await work(t);assertCurrent(t);return result;}catch(e){if(t===epoch&&!closing){invalidate(write&&e?.code!=='ROLE_OR_ROUND_DENIED'?'WRITE_STATUS_UNCERTAIN':'ACCESS_OR_SESSION_ERROR');}throw fail(t!==epoch&&closing?'STALE_SESSION':e?.code==='ROLE_OR_ROUND_DENIED'?'ROLE_OR_ROUND_DENIED':write?'WRITE_STATUS_UNCERTAIN':'ACCESS_OR_SESSION_ERROR');}})();
  pending=p;p.then(()=>{if(pending===p)pending=null},()=>{if(pending===p)pending=null});return p;
 }
 async function context(t){const who=await verify(bound);assertCurrent(t);const list=validateContext(await api.context());assertCurrent(t);await verify(who);assertCurrent(t);publish('ready',list);return list;}
 function locate(list,sid,rid,role){const s=list.find(x=>x.study_id===sid&&(!role||x.role===role));const r=s?.rounds.find(x=>x.round_id===rid);if(!s||!r)throw fail('ROLE_OR_ROUND_DENIED');return {s,r};}
 function withRound(sid,rid,role,task,{write=false,allowed=null}={}){return run(async t=>{const list=await context(t);const {s,r}=locate(list,sid,rid,role);if(allowed&&!allowed.includes(r.status))throw fail('ROLE_OR_ROUND_DENIED');const payload=await task(s,r);assertCurrent(t);await verify(bound);assertCurrent(t);if(write)await context(t);return payload;},{write});}
 return Object.freeze({
  state:snapshot,
  signIn:(email,password)=>run(async t=>{if(bound)throw fail('ALREADY_SIGNED_IN');if(typeof email!=='string'||!email.trim()||typeof password!=='string'||!password)throw fail('INVALID_CREDENTIALS');publish('checking');const {error}=await client.auth.signInWithPassword({email:email.trim(),password});if(error)throw fail('AUTH_REQUIRED');assertCurrent(t);bound=await verify();assertCurrent(t);return context(t);},{login:true}),
  resume:()=>run(async t=>{publish('checking');bound=await verify(bound);assertCurrent(t);return context(t);},{login:true}),
  refresh:()=>run(context),
  openRound:(sid,rid)=>withRound(sid,rid,null,(s,r)=>{if(s.role==='coordinator')return api.coordinatorRound(sid,rid);if(s.role==='panelist')return api.panelRound(sid,rid);throw fail('ROLE_OR_ROUND_DENIED');}),
  saveAnswer:(sid,rid,item,criterion,rating,abstain=false)=>withRound(sid,rid,'panelist',()=>api.saveAnswer(sid,rid,item,criterion,rating,abstain),{write:true,allowed:['open']}),
  // Fast draft path: cached context is a UI guard only. SQL rechecks current actor,
  // assignment, consent, deadline, round and final lock in the atomic batch.
  saveAnswersBatch:(sid,rid,answers)=>run(async t=>{const {r}=locate(state.studies,sid,rid,'panelist');if(r.status!=='open')throw fail('ROLE_OR_ROUND_DENIED');const n=await api.saveAnswersBatch(sid,rid,answers);assertCurrent(t);await verify(bound);assertCurrent(t);if(n!==answers.length)throw fail('WRITE_STATUS_UNCERTAIN');return n;},{write:true}),
  submit:(sid,rid)=>withRound(sid,rid,'panelist',()=>api.submit(sid,rid),{write:true,allowed:['open']}),
  transition:(sid,rid,target)=>withRound(sid,rid,'coordinator',()=>api.transition(sid,rid,target),{write:true,allowed:({open:['draft'],closed:['open'],released:['closed']})[target]??[]}),
  analystExport:(sid,rid)=>withRound(sid,rid,'analyst',()=>api.analystExport(sid,rid),{allowed:['closed','released']}),
  async signOut(){if(closing||disposed)throw fail('BUSY_OR_CLOSED');closing=true;invalidate(null);try{await pending?.catch(()=>{});const {error}=await client.auth.signOut({scope:'local'});if(error)throw fail('LOGOUT_SERVER_UNCONFIRMED');}finally{closing=false;publish('signed-out');}},
  dispose(){disposed=true;invalidate(null);sub?.data?.subscription?.unsubscribe?.();}
 });
}
