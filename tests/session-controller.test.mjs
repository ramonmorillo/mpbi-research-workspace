import assert from 'node:assert/strict';
import {createSessionController} from '../backend/session-controller.mjs';
import {createMockClient,STUDY,ROUND} from '../pilot/mock-client.mjs';
const c=createMockClient(), log=[];const s=createSessionController(c,{onChange:x=>log.push(x)});
const login=role=>s.signIn(role+'@example.invalid','synthetic-preview');
await assert.rejects(s.openRound(STUDY,ROUND),/AUTH_REQUIRED/);
await login('panelist');assert.equal(s.state().studies[0].role,'panelist');
const altered=s.state();altered.studies[0].role='coordinator';assert.equal(s.state().studies[0].role,'panelist');
assert.equal((await s.openRound(STUDY,ROUND)).items.length,1);
await s.saveAnswer(STUDY,ROUND,'DEMO-01','relevance',9);await s.saveAnswer(STUDY,ROUND,'DEMO-01','clarity',null,true);await s.saveAnswer(STUDY,ROUND,'DEMO-01','feasibility',8);await s.submit(STUDY,ROUND);
assert.equal((await s.openRound(STUDY,ROUND)).final,true);
await s.signOut();assert.deepEqual(s.state().studies,[]);
await login('coordinator');assert.equal((await s.openRound(STUDY,ROUND)).final,1);await s.transition(STUDY,ROUND,'closed');await s.transition(STUDY,ROUND,'released');await s.signOut();
await login('analyst');const rows=await s.analystExport(STUDY,ROUND);assert.equal(rows.length,3);assert.equal(rows.some(x=>x.abstain),true);await s.signOut();
await login('recruiter');assert.deepEqual(s.state().studies[0].rounds,[]);await assert.rejects(s.openRound(STUDY,ROUND),/ROLE_OR_ROUND_DENIED/);assert.deepEqual(s.state().studies,[]);await s.signOut();
await assert.rejects(s.signIn('missing@example.invalid','bad'),/ACCESS_OR_SESSION_ERROR/);assert.deepEqual(s.state().studies,[]);
// Non-synthetic data and malformed contexts are fail-closed.
for(const bad of [{study_id:STUDY,synthetic:false,role:'coordinator',rounds:[]},{study_id:STUDY,synthetic:true,role:'owner',rounds:[]},{study_id:STUDY,synthetic:true,role:'analyst',code:'X',name:'X',rounds:[{round_id:ROUND,number:1,status:'open'}]}]){
 const m=createMockClient();m.schema=()=>({rpc:async()=>({data:[bad],error:null})});const a=createSessionController(m);await assert.rejects(a.signIn('coordinator@example.invalid','synthetic-preview'));assert.deepEqual(a.state().studies,[]);a.dispose();
}
// Lost authentication before a request must not execute a role-specific RPC.
const m=createMockClient();let calls=[];const orig=m.schema.bind(m);m.schema=name=>({rpc:async(fn,args)=>{calls.push(fn);return orig(name).rpc(fn,args)}});const a=createSessionController(m);await a.signIn('panelist@example.invalid','synthetic-preview');await m.auth.signOut();await assert.rejects(a.openRound(STUDY,ROUND),/AUTH_REQUIRED/);assert.equal(calls.includes('panel_round'),false);
// Logout while a read is in flight: no late result, no retained context.
const n=createMockClient();let release,entered;const started=new Promise(r=>entered=r);const orig2=n.schema.bind(n);n.schema=name=>({rpc:async(fn,args)=>{if(fn==='panel_round'){entered();await new Promise(r=>release=r);}return orig2(name).rpc(fn,args)}});const b=createSessionController(n);await b.signIn('panelist@example.invalid','synthetic-preview');const old=b.openRound(STUDY,ROUND);await started;const oldRejected=assert.rejects(old,/STALE_SESSION/);const logout=b.signOut();assert.equal(b.state().phase,'signed-out');assert.deepEqual(b.state().studies,[]);await assert.rejects(b.signIn('analyst@example.invalid','synthetic-preview'),/BUSY_OR_CLOSED/);release();await oldRejected;await logout;assert.deepEqual(b.state().studies,[]);
// A changed account cannot be treated as the original signed-in identity.
const x=createMockClient();const d=createSessionController(x);await d.signIn('coordinator@example.invalid','synthetic-preview');await x.auth.signInWithPassword({email:'panelist@example.invalid',password:'synthetic-preview'});assert.deepEqual(d.state().studies,[]);await assert.rejects(d.openRound(STUDY,ROUND),/AUTH_REQUIRED/);
assert.ok(log.every(e=>!JSON.stringify(e).includes('synthetic-preview')));s.dispose();console.log('Session controller scenarios passed (synthetic mock transport, not real Auth).');
