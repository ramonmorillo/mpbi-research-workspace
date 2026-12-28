-- v0.8 extension candidate. Apply only after schema-draft.sql in disposable local DB.
-- No deployment/migration. All studies remain synthetic-only.
begin;
create table mpbi_private.evidence_sources (
 study_id uuid not null references mpbi_private.studies(id), source_id uuid not null default gen_random_uuid(),
 citation text not null check(length(btrim(citation)) between 1 and 500),
 doi text check(doi is null or (length(doi)<=200 and doi ~ '^10\.[0-9]{4,9}/[a-z0-9._;()/:+\-]+$')),
 created_at timestamptz not null default clock_timestamp(), primary key(study_id,source_id)
);
create unique index evidence_doi_unique on mpbi_private.evidence_sources(study_id,doi) where doi is not null;
create unique index evidence_citation_unique on mpbi_private.evidence_sources(study_id,lower(citation));
create table mpbi_private.source_reviews (
 study_id uuid not null, source_id uuid not null, state text not null check(state in ('reviewed','excluded')),
 note text not null check(length(btrim(note)) between 1 and 600), at timestamptz not null default clock_timestamp(),
 actor_user_id uuid not null, primary key(study_id,source_id),
 foreign key(study_id,source_id) references mpbi_private.evidence_sources(study_id,source_id)
);
create table mpbi_private.evidence_links (
 study_id uuid not null, link_id uuid not null default gen_random_uuid(), source_id uuid not null,
 item_code text not null, version integer not null,
 note text not null check(length(btrim(note)) between 1 and 600), limitations text not null check(length(btrim(limitations)) between 1 and 600),
 created_at timestamptz not null default clock_timestamp(), primary key(study_id,link_id),
 unique(study_id,item_code,version,source_id),
 foreign key(study_id,source_id) references mpbi_private.evidence_sources(study_id,source_id),
 foreign key(study_id,item_code,version) references mpbi_private.item_versions(study_id,item_code,version)
);
create index evidence_links_source on mpbi_private.evidence_links(study_id,source_id);
create table mpbi_private.link_reviews (
 study_id uuid not null, link_id uuid not null, state text not null check(state in ('reviewed','excluded')),
 note text not null check(length(btrim(note)) between 1 and 600), limitations text not null check(length(btrim(limitations)) between 1 and 600),
 at timestamptz not null default clock_timestamp(), actor_user_id uuid not null, primary key(study_id,link_id),
 foreign key(study_id,link_id) references mpbi_private.evidence_links(study_id,link_id)
);
create table mpbi_private.research_decisions (
 study_id uuid not null, decision_id uuid not null default gen_random_uuid(), item_code text not null, version integer not null,
 round_id uuid, action text not null check(action in ('retain','revise','remove','defer')),
 rationale text not null check(length(btrim(rationale)) between 1 and 600), created_at timestamptz not null default clock_timestamp(),
 actor_user_id uuid not null, primary key(study_id,decision_id), unique(study_id,decision_id,item_code,version),
 foreign key(study_id,item_code,version) references mpbi_private.item_versions(study_id,item_code,version),
 foreign key(study_id,round_id) references mpbi_private.rounds(study_id,round_id)
);
create index decisions_version on mpbi_private.research_decisions(study_id,item_code,version);
-- Composite constraints bind every referenced link to the exact decision version.
alter table mpbi_private.evidence_links add unique(study_id,link_id,item_code,version);
create table mpbi_private.decision_refs (
 study_id uuid not null, decision_id uuid not null, link_id uuid not null, item_code text not null, version integer not null,
 source_state text not null check(source_state in ('candidate','reviewed')), link_state text not null check(link_state in ('candidate','reviewed')),
 evidence_snapshot jsonb not null, primary key(study_id,decision_id,link_id),
 foreign key(study_id,decision_id,item_code,version) references mpbi_private.research_decisions(study_id,decision_id,item_code,version),
 foreign key(study_id,link_id,item_code,version) references mpbi_private.evidence_links(study_id,link_id,item_code,version)
);
create table mpbi_private.decision_reviews (
 study_id uuid not null, decision_id uuid not null, state text not null check(state in ('approved','rejected')),
 note text not null check(length(btrim(note)) between 1 and 600), at timestamptz not null default clock_timestamp(),
 actor_user_id uuid not null, primary key(study_id,decision_id),
 foreign key(study_id,decision_id) references mpbi_private.research_decisions(study_id,decision_id)
);
do $$ declare t text; begin
 foreach t in array array['evidence_sources','source_reviews','evidence_links','link_reviews','research_decisions','decision_refs','decision_reviews'] loop
 execute format('alter table mpbi_private.%I enable row level security',t);
 execute format('revoke all on table mpbi_private.%I from public, anon, authenticated',t);
 execute format('create trigger immutable_evidence before update or delete on mpbi_private.%I for each row execute function mpbi_private.reject_mutation()',t);
 end loop;
end $$;

-- Every entry/review uses explicit coordinator role, not caller-supplied identity.
create function mpbi_private.evidence_add_source(p_study uuid,p_citation text,p_doi text) returns uuid language plpgsql security definer set search_path='' as $$
declare id uuid;
begin
 perform mpbi_private.actor(p_study,'coordinator');
 insert into mpbi_private.evidence_sources(study_id,citation,doi) values(p_study,btrim(p_citation),nullif(lower(btrim(p_doi)),'')) returning source_id into id;
 perform mpbi_private.audit(p_study,null,'source_added');return id;
end $$;
create function mpbi_private.evidence_review_source(p_study uuid,p_source uuid,p_state text,p_note text) returns void language plpgsql security definer set search_path='' as $$
declare u uuid:=mpbi_private.actor(p_study,'coordinator');
begin
 perform 1 from mpbi_private.evidence_sources where study_id=p_study and source_id=p_source for update;
 if not found then raise exception 'source unavailable' using errcode='42501';end if;
 insert into mpbi_private.source_reviews(study_id,source_id,state,note,actor_user_id) values(p_study,p_source,p_state,btrim(p_note),u);
 perform mpbi_private.audit(p_study,null,'source_reviewed');
end $$;
create function mpbi_private.evidence_add_link(p_study uuid,p_source uuid,p_item text,p_version integer,p_note text,p_limitations text) returns uuid language plpgsql security definer set search_path='' as $$
declare id uuid;
begin
 perform mpbi_private.actor(p_study,'coordinator');
 perform 1 from mpbi_private.evidence_sources where study_id=p_study and source_id=p_source for update;
 if not found or exists(select 1 from mpbi_private.source_reviews where study_id=p_study and source_id=p_source and state='excluded') then raise exception 'source unavailable' using errcode='42501';end if;
 insert into mpbi_private.evidence_links(study_id,source_id,item_code,version,note,limitations) values(p_study,p_source,p_item,p_version,btrim(p_note),btrim(p_limitations)) returning link_id into id;
 perform mpbi_private.audit(p_study,null,'evidence_linked');return id;
end $$;
create function mpbi_private.evidence_review_link(p_study uuid,p_link uuid,p_state text,p_note text,p_limitations text) returns void language plpgsql security definer set search_path='' as $$
declare u uuid:=mpbi_private.actor(p_study,'coordinator'); sid uuid;
begin
 select source_id into sid from mpbi_private.evidence_links where study_id=p_study and link_id=p_link for update;
 if not found then raise exception 'link unavailable' using errcode='42501';end if;
 perform 1 from mpbi_private.evidence_sources where study_id=p_study and source_id=sid for update;
 if p_state='reviewed' and not exists(select 1 from mpbi_private.source_reviews where study_id=p_study and source_id=sid and state='reviewed') then raise exception 'source not reviewed' using errcode='55000';end if;
 insert into mpbi_private.link_reviews(study_id,link_id,state,note,limitations,actor_user_id) values(p_study,p_link,p_state,btrim(p_note),btrim(p_limitations),u);
 perform mpbi_private.audit(p_study,null,'link_reviewed');
end $$;
create function mpbi_private.decision_propose(p_study uuid,p_item text,p_version integer,p_round uuid,p_action text,p_rationale text,p_links uuid[]) returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=mpbi_private.actor(p_study,'coordinator'); id uuid; lid uuid; l mpbi_private.evidence_links%rowtype; src mpbi_private.evidence_sources%rowtype; ss text; ls text; sr mpbi_private.source_reviews%rowtype; lr mpbi_private.link_reviews%rowtype;
begin
 if p_links is null or cardinality(p_links)>30 or exists(select 1 from unnest(p_links) x where x is null) or cardinality(p_links)<>(select count(distinct x) from unnest(p_links) x) then raise exception 'invalid reference list';end if;
 if p_round is not null and not exists(select 1 from mpbi_private.rounds r join mpbi_private.round_items i using(study_id,round_id) where r.study_id=p_study and r.round_id=p_round and r.status in ('closed','released') and i.item_code=p_item and i.version=p_version) then raise exception 'round version mismatch' using errcode='42501';end if;
 insert into mpbi_private.research_decisions(study_id,item_code,version,round_id,action,rationale,actor_user_id) values(p_study,p_item,p_version,p_round,p_action,btrim(p_rationale),u) returning decision_id into id;
 -- Deterministic link locking; deadlocks, if any, abort the entire proposal safely.
 for lid in select x from unnest(p_links) x order by x loop
 select * into l from mpbi_private.evidence_links where study_id=p_study and link_id=lid and item_code=p_item and version=p_version for update;
 if not found then raise exception 'link version mismatch' using errcode='42501';end if;
 select * into src from mpbi_private.evidence_sources where study_id=p_study and source_id=l.source_id for update;
 select * into sr from mpbi_private.source_reviews where study_id=p_study and source_id=l.source_id;
 ss:=coalesce(sr.state,'candidate');
 select * into lr from mpbi_private.link_reviews where study_id=p_study and link_id=lid;
 ls:=coalesce(lr.state,'candidate');
 if ss='excluded' or ls='excluded' then raise exception 'excluded evidence' using errcode='55000';end if;
 insert into mpbi_private.decision_refs(study_id,decision_id,link_id,item_code,version,source_state,link_state,evidence_snapshot)
 values(p_study,id,lid,p_item,p_version,ss,ls,jsonb_build_object('source_id',src.source_id,'citation',src.citation,'doi',src.doi,'link_note',l.note,'link_limitations',l.limitations,'source_review_note',sr.note,'link_review_note',lr.note,'link_review_limitations',lr.limitations));
 end loop;perform mpbi_private.audit(p_study,p_round,'decision_proposed');return id;
end $$;
create function mpbi_private.decision_review(p_study uuid,p_decision uuid,p_state text,p_note text) returns void language plpgsql security definer set search_path='' as $$
declare u uuid:=mpbi_private.actor(p_study,'coordinator'); r uuid;
begin
 select round_id into r from mpbi_private.research_decisions where study_id=p_study and decision_id=p_decision for update;
 if not found then raise exception 'decision unavailable' using errcode='42501';end if;
 insert into mpbi_private.decision_reviews(study_id,decision_id,state,note,actor_user_id) values(p_study,p_decision,p_state,btrim(p_note),u);
 perform mpbi_private.audit(p_study,r,'decision_reviewed');
end $$;
-- Read restricted to coordinators; actor IDs intentionally excluded from payload.
create function mpbi_private.evidence_snapshot(p_study uuid) returns jsonb language plpgsql security definer set search_path='' as $$
begin
 perform mpbi_private.actor(p_study,'coordinator');
 return jsonb_build_object('synthetic',true,
 'sources',coalesce((select jsonb_agg((to_jsonb(s)-'study_id')||jsonb_build_object('review',to_jsonb(r)-'actor_user_id'-'study_id') order by s.created_at,s.source_id) from mpbi_private.evidence_sources s left join mpbi_private.source_reviews r using(study_id,source_id) where s.study_id=p_study),'[]'::jsonb),
 'links',coalesce((select jsonb_agg((to_jsonb(l)-'study_id')||jsonb_build_object('review',to_jsonb(r)-'actor_user_id'-'study_id') order by l.created_at,l.link_id) from mpbi_private.evidence_links l left join mpbi_private.link_reviews r using(study_id,link_id) where l.study_id=p_study),'[]'::jsonb),
 'decisions',coalesce((select jsonb_agg((to_jsonb(d)-'study_id'-'actor_user_id')||jsonb_build_object('review',to_jsonb(r)-'actor_user_id'-'study_id','refs',coalesce((select jsonb_agg(to_jsonb(f)-'study_id'-'decision_id' order by f.link_id) from mpbi_private.decision_refs f where f.study_id=d.study_id and f.decision_id=d.decision_id),'[]'::jsonb)) order by d.created_at,d.decision_id) from mpbi_private.research_decisions d left join mpbi_private.decision_reviews r using(study_id,decision_id) where d.study_id=p_study),'[]'::jsonb));
end $$;
-- Identity-scoped context for choosing studies/rounds, not an authorization substitute.
create function mpbi_private.workspace_context() returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); m record; rr jsonb; result jsonb:='[]'::jsonb;
begin
 if u is null or coalesce(auth.jwt()->>'is_anonymous','false')='true' then raise exception 'access denied' using errcode='42501';end if;
 for m in select s.id,s.code,s.name,s.synthetic,b.member_role from mpbi_private.members b join mpbi_private.studies s on s.id=b.study_id where b.user_id=u and b.active order by s.code loop
 select coalesce(jsonb_agg(jsonb_build_object('round_id',r.round_id,'number',r.number,'status',r.status) order by r.number),'[]'::jsonb) into rr
 from mpbi_private.rounds r where r.study_id=m.id and (
 m.member_role='coordinator' or (m.member_role='analyst' and r.status in ('closed','released')) or
 (m.member_role='panelist' and r.status<>'draft' and exists(
 select 1 from mpbi_private.panel_identity i join mpbi_private.panelists p using(study_id,panelist_id) join mpbi_private.assignments a using(study_id,panelist_id)
 where i.study_id=m.id and i.user_id=u and a.round_id=r.round_id and p.active and p.consented)));
 result:=result||jsonb_build_array(jsonb_build_object('study_id',m.id,'code',m.code,'name',m.name,'role',m.member_role,'synthetic',m.synthetic,'rounds',rr));
 end loop;return result;
end $$;

-- Explicit invoker wrappers and grants for this extension only.
create function mpbi_api.evidence_add_source(p_study uuid,p_citation text,p_doi text) returns uuid language sql security invoker set search_path='' as $$select mpbi_private.evidence_add_source(p_study,p_citation,p_doi)$$;
revoke execute on function mpbi_api.evidence_add_source(uuid,text,text),mpbi_private.evidence_add_source(uuid,text,text) from public,anon,authenticated;
grant execute on function mpbi_api.evidence_add_source(uuid,text,text),mpbi_private.evidence_add_source(uuid,text,text) to authenticated;
create function mpbi_api.evidence_review_source(p_study uuid,p_source uuid,p_state text,p_note text) returns void language sql security invoker set search_path='' as $$select mpbi_private.evidence_review_source(p_study,p_source,p_state,p_note)$$;
revoke execute on function mpbi_api.evidence_review_source(uuid,uuid,text,text),mpbi_private.evidence_review_source(uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function mpbi_api.evidence_review_source(uuid,uuid,text,text),mpbi_private.evidence_review_source(uuid,uuid,text,text) to authenticated;
create function mpbi_api.evidence_add_link(p_study uuid,p_source uuid,p_item text,p_version integer,p_note text,p_limitations text) returns uuid language sql security invoker set search_path='' as $$select mpbi_private.evidence_add_link(p_study,p_source,p_item,p_version,p_note,p_limitations)$$;
revoke execute on function mpbi_api.evidence_add_link(uuid,uuid,text,integer,text,text),mpbi_private.evidence_add_link(uuid,uuid,text,integer,text,text) from public,anon,authenticated;
grant execute on function mpbi_api.evidence_add_link(uuid,uuid,text,integer,text,text),mpbi_private.evidence_add_link(uuid,uuid,text,integer,text,text) to authenticated;
create function mpbi_api.evidence_review_link(p_study uuid,p_link uuid,p_state text,p_note text,p_limitations text) returns void language sql security invoker set search_path='' as $$select mpbi_private.evidence_review_link(p_study,p_link,p_state,p_note,p_limitations)$$;
revoke execute on function mpbi_api.evidence_review_link(uuid,uuid,text,text,text),mpbi_private.evidence_review_link(uuid,uuid,text,text,text) from public,anon,authenticated;
grant execute on function mpbi_api.evidence_review_link(uuid,uuid,text,text,text),mpbi_private.evidence_review_link(uuid,uuid,text,text,text) to authenticated;
create function mpbi_api.decision_propose(p_study uuid,p_item text,p_version integer,p_round uuid,p_action text,p_rationale text,p_links uuid[]) returns uuid language sql security invoker set search_path='' as $$select mpbi_private.decision_propose(p_study,p_item,p_version,p_round,p_action,p_rationale,p_links)$$;
revoke execute on function mpbi_api.decision_propose(uuid,text,integer,uuid,text,text,uuid[]),mpbi_private.decision_propose(uuid,text,integer,uuid,text,text,uuid[]) from public,anon,authenticated;
grant execute on function mpbi_api.decision_propose(uuid,text,integer,uuid,text,text,uuid[]),mpbi_private.decision_propose(uuid,text,integer,uuid,text,text,uuid[]) to authenticated;
create function mpbi_api.decision_review(p_study uuid,p_decision uuid,p_state text,p_note text) returns void language sql security invoker set search_path='' as $$select mpbi_private.decision_review(p_study,p_decision,p_state,p_note)$$;
revoke execute on function mpbi_api.decision_review(uuid,uuid,text,text),mpbi_private.decision_review(uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function mpbi_api.decision_review(uuid,uuid,text,text),mpbi_private.decision_review(uuid,uuid,text,text) to authenticated;
create function mpbi_api.evidence_snapshot(p_study uuid) returns jsonb language sql security invoker set search_path='' as $$select mpbi_private.evidence_snapshot(p_study)$$;
revoke execute on function mpbi_api.evidence_snapshot(uuid),mpbi_private.evidence_snapshot(uuid) from public,anon,authenticated;
grant execute on function mpbi_api.evidence_snapshot(uuid),mpbi_private.evidence_snapshot(uuid) to authenticated;
create function mpbi_api.workspace_context() returns jsonb language sql security invoker set search_path='' as $$select mpbi_private.workspace_context()$$;
revoke execute on function mpbi_api.workspace_context(),mpbi_private.workspace_context() from public,anon,authenticated;
grant execute on function mpbi_api.workspace_context(),mpbi_private.workspace_context() to authenticated;
commit;
