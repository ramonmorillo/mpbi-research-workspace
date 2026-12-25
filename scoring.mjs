// Experimental numerical sandbox: domain values are already-normalized fictional 0–10 inputs.
// NOT a clinical MPBI algorithm; no patient inputs, clinical cutoffs or recommendations.
export const DOMAINS=['pharm','regimen','social','functional','tech'];
export const SCENARIOS=[
 {id:'A',label:'A',values:[9,8,2,5,1]},
 {id:'B',label:'B',values:[2,3,8,4,8]},
 {id:'C',label:'C',values:[6,6,6,6,6]},
 {id:'D',label:'D',values:[9,1,1,1,1]},
 {id:'E',label:'E',values:[4,7,null,3,8]},
 {id:'F',label:'F',values:[null,null,null,null,null]}
];
const clone=x=>JSON.parse(JSON.stringify(x));
const EPS=1e-9;
export function validateValues(values){if(!Array.isArray(values)||values.length!==5||values.some(v=>v!==null&&(!Number.isFinite(v)||v<0||v>10)))throw Error('INVALID_DOMAINS');return [...values]}
export function normalizeWeights(weights){if(!Array.isArray(weights)||weights.length!==5||weights.some(w=>!Number.isFinite(w)||w<0||w>100))throw Error('INVALID_WEIGHTS');const sum=weights.reduce((a,b)=>a+b,0);if(sum<=0)throw Error('ZERO_WEIGHTS');return weights.map(w=>w/sum)}
export function evaluate(values,weights,policy='complete'){
 const v=validateValues(values),w=normalizeWeights(weights);
 if(!['complete','observed'].includes(policy))throw Error('INVALID_POLICY');
 const n=v.filter(x=>x!==null).length,observedWeight=w.reduce((a,x,i)=>a+(v[i]===null?0:x),0),k=v.reduce((a,x,i)=>a+(x===null?0:x*w[i]),0);
 const clamp=z=>Math.max(0,Math.min(50,z));const known=clamp(5*k),bounds=[known,Math.max(known,clamp(known+50*(1-observedWeight)))];
 const baseline=n===5?v.reduce((a,b)=>a+b,0):null;
 const partialSum=n?v.reduce((a,x)=>a+(x??0),0):null;
 const weighted=n===5?known:policy==='observed'&&observedWeight>0?clamp(known/observedWeight):null;
 return {baseline,partialSum,weighted,maximumComparator:n===5?5*Math.max(...v):null,observedCount:n,observedWeight,lowerBound:bounds[0],upperBound:bounds[1],complete:n===5,policy,normalizedWeights:w}
}
export function perturb(weights,index,deltaPP){const w=normalizeWeights(weights);if(!Number.isInteger(index)||index<0||index>=5||!Number.isFinite(deltaPP)||Math.abs(deltaPP)>100)throw Error('INVALID_PERTURBATION');
 const target=Math.min(1,Math.max(0,w[index]+deltaPP/100)),oldRest=w.reduce((sum,z,i)=>sum+(i===index?0:z),0),rest=1-target;
 const result=w.map((x,i)=>i===index?target:oldRest>0?x/oldRest*rest:rest/4);
 return {weights:result.map(x=>Math.max(0,Math.min(100,x*100))),actualPP:(target-w[index])*100}
}
export function sensitivity(values,weights,policy='complete',step=5){if(!Number.isFinite(step)||step<=0||step>100)throw Error('INVALID_STEP');
 const base=evaluate(values,weights,policy),cases=[];
 for(let i=0;i<5;i++)for(const d of [-step,step]){const p=perturb(weights,i,d),r=evaluate(values,p.weights,policy);cases.push({domain:DOMAINS[i],requestedPP:d,actualPP:p.actualPP,weights:p.weights,score:r.weighted,delta:base.weighted===null||r.weighted===null?null:r.weighted-base.weighted})}
 const numeric=cases.map(x=>x.score).filter(x=>x!==null);
 return {stepPP:step,base:base.weighted,min:numeric.length?Math.min(...numeric):null,max:numeric.length?Math.max(...numeric):null,cases}
}
const sign=x=>Math.abs(x)<EPS?0:Math.sign(x);
export function rankEffect(scenarios,weights){const rows=scenarios.map(x=>({id:x.id,...evaluate(x.values,weights,'complete')})).filter(x=>x.complete);let reversed=0,newTies=0,brokenTies=0,strictComparable=0,pairs=[];
 for(let i=0;i<rows.length;i++)for(let j=i+1;j<rows.length;j++){let a=rows[i],b=rows[j],before=sign(a.baseline-b.baseline),after=sign(a.weighted-b.weighted);let status='unchanged';if(before!==0&&after!==0){strictComparable++;if(before!==after){reversed++;status='reversed'}}else if(before!==0&&after===0){newTies++;status='new_tie'}else if(before===0&&after!==0){brokenTies++;status='broken_tie'}pairs.push({a:a.id,b:b.id,before,after,status})}
 return {completeCount:rows.length,totalPairs:pairs.length,strictComparable,reversed,newTies,brokenTies,pairs}
}
export function createLab(){return {weights:[20,20,20,20,20],policy:'complete',scenarios:clone(SCENARIOS),selected:'A',step:5}}
export function buildSnapshot(lab){const w=normalizeWeights(lab.weights),rows=lab.scenarios.map(x=>({id:x.id,values:validateValues(x.values),...evaluate(x.values,lab.weights,lab.policy),sensitivity:sensitivity(x.values,lab.weights,lab.policy,lab.step)}));return {format:'mpbi-scoring-simulation/1',synthetic:true,clinicalUse:false,weightsInput:[...lab.weights],weightsNormalized:w,missingPolicy:lab.policy,perturbationPP:lab.step,rows,rankEffect:rankEffect(lab.scenarios,lab.weights),formulas:{equal:'sum of all 5 domain values [0,50]; null if any domain missing',weighted:'5 × sum(normalized weight × domain value); complete-case unless exploratory observed renormalization selected',partial:'unweighted sum of available domains, with count; not comparable to complete total',bounds:'unknown domains set to 0 or 10 in weighted formula; bounds are mathematical, not confidence intervals',maximum:'5 × max of all 5 domains; illustrative noncompensatory comparator',sensitivity:'one normalized domain weight ± requested percentage points; remaining weights redistributed proportionally (evenly if all zero); clipped to 0–100; all 10 alternatives retained',ranks:'strict complete-case ordering, no comparison of incomplete profiles; ties tolerance 1e-9'}}}
export function scoringCsv(lab){const snap=buildSnapshot(lab);const head=['scenario','policy','pharm','regimen','social','functional','tech','w_pharm','w_regimen','w_social','w_functional','w_tech','observed_n','observed_weight','equal_sum','partial_unweighted_sum','weighted_score','weighted_lower_bound','weighted_upper_bound','maximum_comparator','sensitivity_min','sensitivity_max'];
 const rows=snap.rows.map(x=>['SYNTHETIC_'+x.id,snap.missingPolicy,...x.values,...snap.weightsNormalized,x.observedCount,x.observedWeight,x.baseline,x.partialSum,x.weighted,x.lowerBound,x.upperBound,x.maximumComparator,x.sensitivity.min,x.sensitivity.max]);return [head,...rows].map(x=>x.map(v=>v??'').join(',')).join('\r\n')+'\r\n'}
