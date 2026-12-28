export const PILOT_EMAILS=Object.freeze(['mpbi-pilot-coordinator@example.invalid','mpbi-pilot-panel-a@example.invalid','mpbi-pilot-panel-b@example.invalid','mpbi-pilot-analyst@example.invalid','mpbi-pilot-outsider@example.invalid']);
export const PROJECT_URL='https://hnytylarjtcoakboomws.supabase.co';
export function validateConfig(url,key){if(url!==PROJECT_URL||typeof key!=='string'||!/^sb_publishable_[A-Za-z0-9_-]+$/.test(key)||key.length<25)throw Error('INVALID_PILOT_CONFIG');return Object.freeze({url,key});}
export function validatePilotEmail(email){const value=typeof email==='string'?email.trim().toLowerCase():'';if(!PILOT_EMAILS.includes(value))throw Error('SYNTHETIC_ACCOUNTS_ONLY');return value;}
