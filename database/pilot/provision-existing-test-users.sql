-- ADMIN ONLY. Run once AFTER five exact synthetic Auth accounts have been
-- created/confirmed through Auth Admin (no invitation emails). No auth.users writes.
-- Stop if any account is missing, unconfirmed, already mapped, or if pilot exists.
-- No credential, email delivery, public schema, or project-wide setting changes.
begin;
do $$
declare sid uuid; rid uuid; pa uuid; pb uuid; co uuid; ua uuid; ub uuid; an uuid; outsider uuid;
begin
  if exists(select 1 from mpbi_private.studies where code='MPBI-PILOT-01') then raise exception 'Pilot already exists; reconcile instead of re-running';end if;
  select id into strict co from auth.users where email='mpbi-pilot-coordinator@example.invalid' and email_confirmed_at is not null and not coalesce(is_anonymous,false);
  select id into strict ua from auth.users where email='mpbi-pilot-panel-a@example.invalid' and email_confirmed_at is not null and not coalesce(is_anonymous,false);
  select id into strict ub from auth.users where email='mpbi-pilot-panel-b@example.invalid' and email_confirmed_at is not null and not coalesce(is_anonymous,false);
  select id into strict an from auth.users where email='mpbi-pilot-analyst@example.invalid' and email_confirmed_at is not null and not coalesce(is_anonymous,false);
  select id into strict outsider from auth.users where email='mpbi-pilot-outsider@example.invalid' and email_confirmed_at is not null and not coalesce(is_anonymous,false);
  if (select count(distinct x) from unnest(array[co,ua,ub,an,outsider]) x)<>5 then raise exception 'Test identities must be distinct';end if;
  if exists(select 1 from mpbi_private.members where user_id=any(array[co,ua,ub,an,outsider])) then raise exception 'Existing MPBI membership; stop and review';end if;
  insert into mpbi_private.studies(code,name,synthetic) values('MPBI-PILOT-01','MPBI · Synthetic technical pilot',true) returning id into sid;
  insert into mpbi_private.members(study_id,user_id,member_role) values(sid,co,'coordinator'),(sid,ua,'panelist'),(sid,ub,'panelist'),(sid,an,'analyst');
  -- consented=true is a synthetic test flag, NOT a real consent record.
  insert into mpbi_private.panelists(study_id,consented) values(sid,true) returning panelist_id into pa;
  insert into mpbi_private.panelists(study_id,consented) values(sid,true) returning panelist_id into pb;
  insert into mpbi_private.panel_identity(study_id,panelist_id,user_id) values(sid,pa,ua),(sid,pb,ub);
  insert into mpbi_private.item_versions(study_id,item_code,version,domain,es,en) values
   (sid,'DEMO-01',1,'pharm','Indicador ficticio A: prueba técnica','Fictional item A: technical test'),
   (sid,'DEMO-02',1,'social','Indicador ficticio B: prueba técnica','Fictional item B: technical test');
  insert into mpbi_private.rounds(study_id,number,min_n) values(sid,1,5) returning round_id into rid;
  insert into mpbi_private.round_items(study_id,round_id,item_code,version) values(sid,rid,'DEMO-01',1),(sid,rid,'DEMO-02',1);
  insert into mpbi_private.assignments(study_id,round_id,panelist_id) values(sid,rid,pa),(sid,rid,pb);
  -- outsider intentionally not assigned to a study.
end $$;
commit;
