-- Only for designated synthetic pilot with the existing fictional accounts.
-- Transaction rolls back; never run on a real study or another project.
begin;
insert into mpbi_private.studies(id,code,name) values('71000000-0000-0000-0000-000000000001','BATCH-FIXTURE','Synthetic batch fixture');
insert into mpbi_private.members(study_id,user_id,member_role) select '71000000-0000-0000-0000-000000000001',id,'panelist' from auth.users where email='mpbi-pilot-panel-a@example.invalid';
insert into mpbi_private.panelists(study_id,panelist_id,consented) values('71000000-0000-0000-0000-000000000001','71000000-0000-0000-0000-000000000002',true);
insert into mpbi_private.panel_identity(study_id,panelist_id,user_id) select '71000000-0000-0000-0000-000000000001','71000000-0000-0000-0000-000000000002',id from auth.users where email='mpbi-pilot-panel-a@example.invalid';
insert into mpbi_private.item_versions values('71000000-0000-0000-0000-000000000001','DEMO-01',1,'pharm','Ficticio','Fictional');
insert into mpbi_private.rounds(study_id,round_id,number) values('71000000-0000-0000-0000-000000000001','71000000-0000-0000-0000-000000000003',1);
insert into mpbi_private.round_items values('71000000-0000-0000-0000-000000000001','71000000-0000-0000-0000-000000000003','DEMO-01',1);
insert into mpbi_private.assignments values('71000000-0000-0000-0000-000000000001','71000000-0000-0000-0000-000000000003','71000000-0000-0000-0000-000000000002');
update mpbi_private.rounds set status='open',opened_at=clock_timestamp() where study_id='71000000-0000-0000-0000-000000000001';
select set_config('request.jwt.claim.sub',id::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',id,'role','authenticated')::text,true) from auth.users where email='mpbi-pilot-panel-a@example.invalid';
set local role authenticated;
do $$declare sid uuid:='71000000-0000-0000-0000-000000000001';rid uuid:='71000000-0000-0000-0000-000000000003'; j jsonb;
begin
 if mpbi_api.save_answers_batch(sid,rid,'[{"item":"DEMO-01","criterion":"relevance","rating":8,"abstain":false},{"item":"DEMO-01","criterion":"clarity","rating":null,"abstain":true}]')<>2 then raise exception 'wrong count';end if;
 begin perform mpbi_api.save_answers_batch(sid,rid,'[{"item":"DEMO-01","criterion":"relevance","rating":2,"abstain":false},{"item":"ZZ-99","criterion":"clarity","rating":7,"abstain":false}]');raise exception 'invalid item accepted';exception when foreign_key_violation then null;end;
 j:=mpbi_api.panel_round(sid,rid);
 if jsonb_array_length(j->'own_answers')<>2 or not exists(select 1 from jsonb_array_elements(j->'own_answers') x where x->>'criterion'='relevance' and (x->>'rating')::int=8) then raise exception 'batch atomicity failed';end if;
 begin perform mpbi_api.save_answers_batch(sid,rid,'[{"item":"DEMO-01","criterion":"clarity","rating":1,"abstain":false},{"item":"DEMO-01","criterion":"clarity","rating":2,"abstain":false}]');raise exception 'duplicate accepted';exception when invalid_parameter_value then null;end;
 perform mpbi_api.save_answers_batch(sid,rid,'[{"item":"DEMO-01","criterion":"feasibility","rating":9,"abstain":false}]');
 perform mpbi_api.submit(sid,rid);
 begin perform mpbi_api.save_answers_batch(sid,rid,'[{"item":"DEMO-01","criterion":"clarity","rating":2,"abstain":false}]');raise exception 'final changed';exception when sqlstate '55000' then null;end;
end $$;
reset role;
select set_config('request.jwt.claim.sub',id::text,true),set_config('request.jwt.claims',jsonb_build_object('sub',id,'role','authenticated')::text,true) from auth.users where email='mpbi-pilot-outsider@example.invalid';
set local role authenticated;
do $$begin
 begin perform mpbi_api.save_answers_batch('71000000-0000-0000-0000-000000000001','71000000-0000-0000-0000-000000000003','[{"item":"DEMO-01","criterion":"relevance","rating":9,"abstain":false}]');raise exception 'outsider allowed';exception when insufficient_privilege then null;end;
end $$;
reset role;
rollback;
select 'batch fixture passed' as result,(select count(*) from mpbi_private.studies where code='BATCH-FIXTURE') as fixture_remaining,(select count(*) from mpbi_private.answers) as persisted_answers;