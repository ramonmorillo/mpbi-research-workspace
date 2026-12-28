-- Disposable Supabase only; run after both candidate scripts. Not yet executed.
begin;
insert into auth.users(id,aud,role,email) values
 ('11000000-0000-0000-0000-000000000001','authenticated','authenticated','evidence-coordinator@example.invalid'),
 ('11000000-0000-0000-0000-000000000002','authenticated','authenticated','evidence-other@example.invalid'),
 ('11000000-0000-0000-0000-000000000003','authenticated','authenticated','evidence-panel@example.invalid');
insert into mpbi_private.studies(id,code,name) values
 ('21000000-0000-0000-0000-000000000001','EVIDENCE-A','Synthetic evidence A'),
 ('21000000-0000-0000-0000-000000000002','EVIDENCE-B','Synthetic evidence B');
insert into mpbi_private.members(study_id,user_id,member_role) values
 ('21000000-0000-0000-0000-000000000001','11000000-0000-0000-0000-000000000001','coordinator'),
 ('21000000-0000-0000-0000-000000000002','11000000-0000-0000-0000-000000000002','coordinator'),
 ('21000000-0000-0000-0000-000000000001','11000000-0000-0000-0000-000000000003','panelist');
insert into mpbi_private.item_versions values
 ('21000000-0000-0000-0000-000000000001','PH-01',1,'pharm','Ficticio','Fictional'),
 ('21000000-0000-0000-0000-000000000001','PH-01',2,'pharm','Revisado','Revised');
set local role authenticated;
select set_config('request.jwt.claim.sub','11000000-0000-0000-0000-000000000001',true),set_config('request.jwt.claims','{"sub":"11000000-0000-0000-0000-000000000001","role":"authenticated"}',true);
do $$declare st uuid:='21000000-0000-0000-0000-000000000001'; sid uuid; lid uuid; did uuid; j jsonb;
begin
 if jsonb_array_length(mpbi_api.workspace_context())<>1 then raise exception 'incorrect workspace scope';end if;
 sid:=mpbi_api.evidence_add_source(st,'Fictional citation','10.1000/demo');
 begin perform mpbi_api.evidence_add_source(st,'Different citation','10.1000/demo');raise exception 'duplicate accepted';exception when unique_violation then null;end;
 lid:=mpbi_api.evidence_add_link(st,sid,'PH-01',1,'Synthetic rationale','Synthetic limitation');
 begin perform mpbi_api.evidence_review_link(st,lid,'reviewed','Synthetic note','Synthetic limitation');raise exception 'unreviewed source accepted';exception when sqlstate '55000' then null;end;
 perform mpbi_api.evidence_review_source(st,sid,'reviewed','Synthetic source review');
 perform mpbi_api.evidence_review_link(st,lid,'reviewed','Synthetic link review','Synthetic limitation');
 begin perform mpbi_api.decision_propose(st,'PH-01',2,null,'revise','Wrong version',array[lid]);raise exception 'wrong version accepted';exception when insufficient_privilege then null;end;
 begin perform mpbi_api.decision_propose(st,'PH-01',1,null,'revise','Duplicate',array[lid,lid]);raise exception 'duplicates allowed';exception when raise_exception then if sqlerrm<>'invalid reference list' then raise;end if;end;
 did:=mpbi_api.decision_propose(st,'PH-01',1,null,'retain','Decision rationale',array[lid]);
 perform mpbi_api.decision_review(st,did,'approved','Synthetic review');
 begin perform mpbi_api.decision_review(st,did,'rejected','Second review');raise exception 'decision rewritten';exception when unique_violation then null;end;
 j:=mpbi_api.evidence_snapshot(st);
 if jsonb_array_length(j->'decisions')<>1 or j::text like '%actor_user_id%' or not ((j->'decisions'->0->'refs'->0->>'link_state') is not distinct from 'reviewed') then raise exception 'snapshot incorrect or identity exposed';end if;
 begin perform * from mpbi_private.evidence_sources;raise exception 'direct table read allowed';exception when insufficient_privilege then null;end;
 perform set_config('mpbi.test.source',sid::text,true);
end $$;
select set_config('request.jwt.claim.sub','11000000-0000-0000-0000-000000000002',true),set_config('request.jwt.claims','{"sub":"11000000-0000-0000-0000-000000000002","role":"authenticated"}',true);
do $$begin
 begin perform mpbi_api.evidence_snapshot('21000000-0000-0000-0000-000000000001');raise exception 'cross study read';exception when insufficient_privilege then null;end;
 begin perform mpbi_api.evidence_review_source('21000000-0000-0000-0000-000000000002',current_setting('mpbi.test.source')::uuid,'excluded','Cross study');raise exception 'cross study write';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','11000000-0000-0000-0000-000000000003',true),set_config('request.jwt.claims','{"sub":"11000000-0000-0000-0000-000000000003","role":"authenticated"}',true);
do $$begin
 begin perform mpbi_api.evidence_snapshot('21000000-0000-0000-0000-000000000001');raise exception 'panelist evidence access';exception when insufficient_privilege then null;end;
end $$;
reset role;
do $$begin
 begin update mpbi_private.evidence_sources set citation='Changed' where source_id=current_setting('mpbi.test.source')::uuid;raise exception 'mutable source';exception when sqlstate '55000' then null;end;
 if (select count(*) from mpbi_private.item_versions where study_id='21000000-0000-0000-0000-000000000001')<>2 then raise exception 'decision changed versions';end if;
end $$;
rollback;
