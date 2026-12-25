-- Run ONLY against disposable local Supabase with schema-draft.sql applied.
-- This fixture creates synthetic Auth identities; no emails are sent.
-- psql -v ON_ERROR_STOP=1 -f database/test-isolation.sql
-- Rollback all fixture rows at end. These tests are prepared, not yet executed.
begin;
insert into auth.users(id,aud,role,email) values
 ('10000000-0000-0000-0000-000000000001','authenticated','authenticated','coordinator@example.invalid'),
 ('10000000-0000-0000-0000-000000000002','authenticated','authenticated','panel-a@example.invalid'),
 ('10000000-0000-0000-0000-000000000003','authenticated','authenticated','panel-b@example.invalid'),
 ('10000000-0000-0000-0000-000000000004','authenticated','authenticated','analyst@example.invalid'),
 ('10000000-0000-0000-0000-000000000005','authenticated','authenticated','other-study@example.invalid');
insert into mpbi_private.studies(id,code,name) values
 ('20000000-0000-0000-0000-000000000001','DEMO-A','Synthetic A'),
 ('20000000-0000-0000-0000-000000000002','DEMO-B','Synthetic B');
insert into mpbi_private.members(study_id,user_id,member_role) values
 ('20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','coordinator'),
 ('20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000002','panelist'),
 ('20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000003','panelist'),
 ('20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000004','analyst'),
 ('20000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000005','coordinator');
insert into mpbi_private.panelists(study_id,panelist_id,consented) values
 ('20000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001',true),
 ('20000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000002',true);
insert into mpbi_private.panel_identity values
 ('20000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000002'),
 ('20000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000003');
insert into mpbi_private.item_versions values
 ('20000000-0000-0000-0000-000000000001','PH-01',1,'pharm','Ficticio','Fictional');
insert into mpbi_private.rounds(study_id,round_id,number,min_n) values
 ('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001',1,5);
insert into mpbi_private.round_items values
 ('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','PH-01',1);
insert into mpbi_private.assignments values
 ('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001'),
 ('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000002');
-- Use JWT claim settings only to emulate roles inside local tests, never as an app authentication method.
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000001',true),set_config('request.jwt.claims','{"sub":"10000000-0000-0000-0000-000000000001","role":"authenticated"}',true);
select mpbi_api.transition('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','open');
do $$begin
 if mpbi_api.coordinator_round('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001')->'results' is distinct from 'null'::jsonb then raise exception 'open results leaked';end if;
 begin perform mpbi_api.analyst_export('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001');raise exception 'coordinator export allowed';exception when insufficient_privilege then null;end;
 begin perform * from mpbi_private.panel_identity;raise exception 'direct identity read allowed';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000002',true),set_config('request.jwt.claims','{"sub":"10000000-0000-0000-0000-000000000002","role":"authenticated"}',true);
select mpbi_api.save_answer('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','PH-01','relevance',9::smallint,false);
do $$begin
 begin perform mpbi_api.submit('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001');raise exception 'incomplete submitted';exception when sqlstate '55000' then null;end;
 begin perform mpbi_api.transition('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','closed');raise exception 'panelist closed round';exception when insufficient_privilege then null;end;
end $$;
select mpbi_api.save_answer('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','PH-01','clarity',null::smallint,true);
select mpbi_api.save_answer('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','PH-01','feasibility',8::smallint,false);
select mpbi_api.submit('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001');
do $$begin
 begin perform mpbi_api.save_answer('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','PH-01','relevance',1::smallint,false);raise exception 'final changed';exception when sqlstate '55000' then null;end;
end $$;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000003',true),set_config('request.jwt.claims','{"sub":"10000000-0000-0000-0000-000000000003","role":"authenticated"}',true);
do $$begin
 if jsonb_array_length(mpbi_api.panel_round('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001')->'own_answers')<>0 then raise exception 'other panel answers leaked';end if;
end $$;
select mpbi_api.save_answer('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','PH-01','relevance',2::smallint,false);
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000005',true),set_config('request.jwt.claims','{"sub":"10000000-0000-0000-0000-000000000005","role":"authenticated"}',true);
do $$begin
 begin perform mpbi_api.coordinator_round('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001');raise exception 'cross study read';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000004',true),set_config('request.jwt.claims','{"sub":"10000000-0000-0000-0000-000000000004","role":"authenticated"}',true);
do $$begin
 begin perform mpbi_api.analyst_export('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001');raise exception 'open export';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000001',true),set_config('request.jwt.claims','{"sub":"10000000-0000-0000-0000-000000000001","role":"authenticated"}',true);
select mpbi_api.transition('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','closed');
do $$ declare j jsonb;begin
 j:=mpbi_api.coordinator_round('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001');
 if (j->>'final')::int<>1 or (j->>'draft')::int<>1 then raise exception 'incorrect participation';end if;
 if not exists(select 1 from jsonb_array_elements(j->'results') x where x->>'criterion'='relevance' and (x->>'n')::int=1 and (x->>'high')::int=1 and x->>'status'='insufficient') then raise exception 'draft counted or status wrong';end if;
 if not exists(select 1 from jsonb_array_elements(j->'results') x where x->>'criterion'='clarity' and (x->>'abstentions')::int=1 and (x->>'n')::int=0) then raise exception 'abstention miscount';end if;
end $$;
select mpbi_api.transition('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','released');
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000004',true),set_config('request.jwt.claims','{"sub":"10000000-0000-0000-0000-000000000004","role":"authenticated"}',true);
do $$declare j jsonb;begin
 j:=mpbi_api.analyst_export('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001');if jsonb_array_length(j)<>3 or j::text like '%user_id%' or j::text like '%email%' then raise exception 'incorrect export';end if;
end $$;
reset role;
set local role anon;
do $$begin
 begin perform mpbi_api.panel_round('20000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001');raise exception 'anonymous RPC allowed';exception when insufficient_privilege then null;end;
end $$;
reset role;
rollback;
