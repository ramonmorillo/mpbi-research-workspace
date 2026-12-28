// Local role-preview transport only. No Supabase connection, emails, credentials or persistence.
export const STUDY='20000000-0000-0000-0000-000000000001';
export const ROUND='40000000-0000-0000-0000-000000000001';
const ids={coordinator:'10000000-0000-0000-0000-000000000001',panelist:'10000000-0000-0000-0000-000000000002',analyst:'10000000-0000-0000-0000-000000000003',recruiter:'10000000-0000-0000-0000-000000000004'};
const ok=data=>({data,error:null}); const deny=()=>({data:null,error:{code:'42501'}});
export function createMockClient(){
 let role=null,listener=()=>{},status='open',answers=[],final=false;
 const item={code:'DEMO-01',version:1,domain:'pharm',es:'Indicador ficticio para probar el flujo',en:'Fictional workflow indicator'};
 return {auth:{
  async signInWithPassword({email,password}){const who=email.split('@')[0];if(!Object.hasOwn(ids,who)||password!=='synthetic-preview')return deny();role=who;listener('SIGNED_IN',{user:{id:ids[role]}});return ok({});},
  async getUser(){return role?ok({user:{id:ids[role],is_anonymous:false}}):deny()},
  async signOut(){role=null;listener('SIGNED_OUT',null);return ok({})},
  onAuthStateChange(fn){listener=fn;return {data:{subscription:{unsubscribe(){listener=()=>{}}}}}}
 },schema(name){return {rpc:async(fn,args)=>{
  if(!role||name!=='mpbi_api')return deny();
  if(fn==='workspace_context')return ok([{study_id:STUDY,code:'PILOT-DEMO',name:'MPBI · Pilot ficticio',synthetic:true,role,rounds:role==='recruiter'||(role==='panelist'&&status==='draft')||(role==='analyst'&&!['closed','released'].includes(status))?[]:[{round_id:ROUND,number:1,status}]}]);
  if(args.p_study!==STUDY||args.p_round!==ROUND)return deny();
  if(role==='coordinator'&&fn==='coordinator_round')return ok({number:1,status,eligible:1,final:final?1:0,draft:answers.length&&!final?1:0,results:null});
  if(role==='coordinator'&&fn==='transition'&&({draft:'open',open:'closed',closed:'released'})[status]===args.p_target){status=args.p_target;return ok(null);}
  if(role==='panelist'&&fn==='panel_round')return ok({number:1,status,items:[item],final,own_answers:structuredClone(answers),prior_feedback:null});
  if(role==='panelist'&&status==='open'&&!final&&fn==='save_answer'&&args.p_item===item.code){const a={item:args.p_item,criterion:args.p_criterion,rating:args.p_rating,abstain:args.p_abstain};answers=answers.filter(x=>x.criterion!==a.criterion).concat(a);return ok(null);}
  if(role==='panelist'&&status==='open'&&!final&&fn==='submit'&&answers.length===3){final=true;return ok(null);}
  if(role==='analyst'&&fn==='analyst_export'&&['closed','released'].includes(status))return ok(final?answers.map(a=>({...a,panelist:'synthetic-01',version:1})):[]);
  return deny();
 }}}};
}
