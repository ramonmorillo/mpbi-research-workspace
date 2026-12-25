// Synthetic prototype; configuration is not protocol-approved.
export function summarize(ratings,{accept=0.8,opposition=0.15,minN=5}={}){
 if(!Array.isArray(ratings)||!Number.isInteger(minN)||minN<1||![accept,opposition].every(x=>Number.isFinite(x)&&x>=0&&x<=1)||accept<=0.5||opposition>=0.5) throw Error('Invalid inputs');
 let low=0,mid=0,high=0,missing=0;
 for(const v of ratings){if(v===null){missing++;continue;}if(!Number.isInteger(v)||v<1||v>9)throw Error('Invalid rating');if(v<=3)low++;else if(v>=7)high++;else mid++;}
 const n=low+mid+high;const hp=n?high/n:null;const lp=n?low/n:null;
 const status=n<minN?'insufficient':hp>=accept&&lp<=opposition?'accepted':lp>=accept&&hp<=opposition?'rejected':'unresolved';
 return {n,low,mid,high,missing,highShare:hp,lowShare:lp,status};
}
