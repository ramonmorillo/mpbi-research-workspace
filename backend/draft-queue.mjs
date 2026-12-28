// Volatile draft queue. Last change per item/criterion wins; sends bounded, serial batches.
// A failed/uncertain write is never silently retried. Re-login and reconcile server state.
export function createDraftQueue({save,onChange=()=>{},onError=()=>{},delay=400,max=50}={}){
 if(typeof save!=='function'||!Number.isInteger(max)||max<1||max>50)throw Error('INVALID_QUEUE');
 const pending=new Map();let flight=0,timer=null,failed=false,closed=false;
 const state=()=>({pending:pending.size,inFlight:flight,failed,closed,unsaved:pending.size+flight});
 const emit=()=>onChange(state());
 function schedule(){if(closed||failed||flight||!pending.size)return;if(timer!==null)clearTimeout(timer);timer=setTimeout(()=>{timer=null;void flush()},delay);}
 async function flush(){if(closed||failed||flight||!pending.size)return;if(timer!==null){clearTimeout(timer);timer=null;}const batch=[...pending.entries()].slice(0,max);for(const [k] of batch)pending.delete(k);flight=batch.length;emit();try{const n=await save(batch.map(([,v])=>v));if(n!==batch.length)throw Error('UNCONFIRMED_BATCH');if(closed)return;flight=0;emit();schedule();}catch(e){if(closed)return;flight=0;failed=true;emit();onError(e);}}
 return Object.freeze({state,enqueue(answer){if(closed||failed)throw Error('QUEUE_UNAVAILABLE');const a={...answer};pending.set(a.item+'\0'+a.criterion,a);emit();schedule();},flush,cancel(){closed=true;if(timer!==null)clearTimeout(timer);timer=null;pending.clear();flight=0;emit();}});
}
