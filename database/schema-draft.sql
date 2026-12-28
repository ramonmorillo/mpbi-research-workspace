-- MPBI v0.7 candidate SQL. NOT a generated Supabase migration.
-- Execute only on an isolated disposable Supabase dev database after review.
begin;
create schema mpbi_private;
create schema mpbi_api;
revoke all on schema mpbi_private, mpbi_api from public, anon, authenticated;
grant usage on schema mpbi_private, mpbi_api to authenticated;
-- mpbi_private must NOT be added to exposed schemas. Only mpbi_api after test approval.

create table mpbi_private.studies (
 id uuid primary key default gen_random_uuid(), code text not null unique check(code ~ '^[A-Z][A-Z0-9-]{1,39}$'),
 name text not null check(length(name) between 1 and 200), synthetic boolean not null default true check(synthetic),
 created_at timestamptz not null default clock_timestamp()
);
create table mpbi_private.members (
 study_id uuid not null references mpbi_private.studies(id),
 user_id uuid not null references auth.users(id), member_role text not null check(member_role in ('coordinator','analyst','recruiter','panelist')),
 active boolean not null default true, primary key(study_id,user_id,member_role), unique(study_id,user_id)
);
create index members_lookup on mpbi_private.members(user_id,study_id,member_role) where active;
create table mpbi_private.panelists (
 study_id uuid not null references mpbi_private.studies(id), panelist_id uuid not null default gen_random_uuid(),
 consented boolean not null default false, active boolean not null default true, primary key(study_id,panelist_id)
);
-- Separate identity mapping, no email/identity exposed through any API endpoint.
create table mpbi_private.panel_identity (
 study_id uuid not null, panelist_id uuid not null, user_id uuid not null references auth.users(id),
 primary key(study_id,panelist_id), unique(study_id,user_id),
 foreign key(study_id,panelist_id) references mpbi_private.panelists(study_id,panelist_id)
);
create table mpbi_private.item_versions (
 study_id uuid not null references mpbi_private.studies(id), item_code text not null check(item_code ~ '^[A-Z][A-Z0-9-]{1,23}$'),
 version integer not null check(version>0), domain text not null check(domain in ('pharm','regimen','social','functional','tech')),
 es text not null check(length(btrim(es)) between 1 and 400), en text not null check(length(btrim(en)) between 1 and 400),
 primary key(study_id,item_code,version)
);
create table mpbi_private.rounds (
 study_id uuid not null references mpbi_private.studies(id), round_id uuid not null default gen_random_uuid(),
 number integer not null check(number>0), previous_round_id uuid,
 status text not null default 'draft' check(status in ('draft','open','closed','released')),
 accept numeric not null default .8 check(accept>.5 and accept<=1),
 opposition numeric not null default .15 check(opposition>=0 and opposition<.5),
 min_n integer not null default 5 check(min_n>0), deadline timestamptz,
 opened_at timestamptz, closed_at timestamptz, released_at timestamptz,
 primary key(study_id,round_id), unique(study_id,number),
 foreign key(study_id,previous_round_id) references mpbi_private.rounds(study_id,round_id),
 check(previous_round_id is distinct from round_id)
);
create unique index rounds_one_active on mpbi_private.rounds(study_id) where status in ('draft','open','closed');
create table mpbi_private.round_items (
 study_id uuid not null, round_id uuid not null, item_code text not null, version integer not null,
 primary key(study_id,round_id,item_code),
 foreign key(study_id,round_id) references mpbi_private.rounds(study_id,round_id),
 foreign key(study_id,item_code,version) references mpbi_private.item_versions(study_id,item_code,version)
);
create table mpbi_private.assignments (
 study_id uuid not null, round_id uuid not null, panelist_id uuid not null,
 primary key(study_id,round_id,panelist_id),
 foreign key(study_id,round_id) references mpbi_private.rounds(study_id,round_id),
 foreign key(study_id,panelist_id) references mpbi_private.panelists(study_id,panelist_id)
);
create table mpbi_private.submissions (
 study_id uuid not null, round_id uuid not null, panelist_id uuid not null, final_at timestamptz,
 primary key(study_id,round_id,panelist_id),
 foreign key(study_id,round_id,panelist_id) references mpbi_private.assignments(study_id,round_id,panelist_id)
);
create table mpbi_private.answers (
 study_id uuid not null, round_id uuid not null, panelist_id uuid not null, item_code text not null,
 criterion text not null check(criterion in ('relevance','clarity','feasibility')),
 rating smallint check(rating between 1 and 9), abstain boolean not null,
 primary key(study_id,round_id,panelist_id,item_code,criterion),
 foreign key(study_id,round_id,panelist_id) references mpbi_private.submissions(study_id,round_id,panelist_id),
 foreign key(study_id,round_id,item_code) references mpbi_private.round_items(study_id,round_id,item_code),
 check((rating is null and abstain) or (rating is not null and not abstain))
);
create index answers_aggregate on mpbi_private.answers(study_id,round_id,item_code,criterion);
create table mpbi_private.feedback (
 study_id uuid not null, round_id uuid not null, snapshot jsonb not null,
 created_at timestamptz not null default clock_timestamp(), primary key(study_id,round_id),
 foreign key(study_id,round_id) references mpbi_private.rounds(study_id,round_id)
);
create table mpbi_private.audit_events (
 seq bigint generated always as identity primary key, study_id uuid not null references mpbi_private.studies(id),
 round_id uuid, actor_user_id uuid not null, action text not null, at timestamptz not null default clock_timestamp(),
 foreign key(study_id,round_id) references mpbi_private.rounds(study_id,round_id)
);
create index audit_study_at on mpbi_private.audit_events(study_id,at);
-- No direct table grants or policies for browser roles: all access is via checked RPCs.
-- RLS deny by default on every table; owner bypass is intentional for internal functions.
do $$ declare t text; begin
 foreach t in array array['studies','members','panelists','panel_identity','item_versions','rounds','round_items','assignments','submissions','answers','feedback','audit_events'] loop
 execute format('alter table mpbi_private.%I enable row level security',t);
 end loop;
end $$;
revoke all on all tables in schema mpbi_private from public, anon, authenticated;
revoke all on all sequences in schema mpbi_private from public, anon, authenticated;

-- Trusted provisioning only (admin/backend); no browser endpoint for membership/identity creation.
-- Owner-only safeguard: exact item versions and feedback immutable, snapshots & assignments draft-only.
create function mpbi_private.reject_mutation() returns trigger language plpgsql set search_path='' as $$
begin raise exception 'immutable record' using errcode='55000'; end $$;
create trigger immutable_item before update or delete on mpbi_private.item_versions for each row execute function mpbi_private.reject_mutation();
create trigger immutable_feedback before update or delete on mpbi_private.feedback for each row execute function mpbi_private.reject_mutation();
create trigger immutable_audit before update or delete on mpbi_private.audit_events for each row execute function mpbi_private.reject_mutation();
create function mpbi_private.draft_only() returns trigger language plpgsql set search_path='' as $$
declare sid uuid; rid uuid; st text;
begin
 if tg_op='DELETE' then sid:=old.study_id;rid:=old.round_id;else sid:=new.study_id;rid:=new.round_id;end if;
 if tg_op='UPDATE' and (new.study_id<>old.study_id or new.round_id<>old.round_id) then raise exception 'round identity immutable';end if;
 select status into st from mpbi_private.rounds where study_id=sid and round_id=rid for update;
 if st is distinct from 'draft' then raise exception 'round not draft' using errcode='55000';end if;
 if tg_op='DELETE' then return old;end if;return new;
end $$;
create trigger draft_items before insert or update or delete on mpbi_private.round_items for each row execute function mpbi_private.draft_only();
create trigger draft_assign before insert or update or delete on mpbi_private.assignments for each row execute function mpbi_private.draft_only();
create function mpbi_private.round_guard() returns trigger language plpgsql set search_path='' as $$
begin
 if new.study_id<>old.study_id or new.round_id<>old.round_id then raise exception 'round identity immutable';end if;
 if old.status<>'draft' and (new.number,new.previous_round_id,new.accept,new.opposition,new.min_n,new.deadline) is distinct from (old.number,old.previous_round_id,old.accept,old.opposition,old.min_n,old.deadline) then raise exception 'configuration frozen';end if;
 if new.status<>old.status and not ((old.status='draft' and new.status='open') or (old.status='open' and new.status='closed') or (old.status='closed' and new.status='released')) then raise exception 'illegal round transition';end if;
 return new;
end $$;
create trigger round_guard before update on mpbi_private.rounds for each row execute function mpbi_private.round_guard();

-- Defense in depth against accidental owner edits (not a tamper-proof audit against database admins).
create function mpbi_private.answer_guard() returns trigger language plpgsql set search_path='' as $$
declare sid uuid; rid uuid; pid uuid; r mpbi_private.rounds%rowtype;
begin
 if tg_op='DELETE' then sid:=old.study_id;rid:=old.round_id;pid:=old.panelist_id;else sid:=new.study_id;rid:=new.round_id;pid:=new.panelist_id;end if;
 if tg_op='UPDATE' and (new.study_id,new.round_id,new.panelist_id,new.item_code,new.criterion) is distinct from (old.study_id,old.round_id,old.panelist_id,old.item_code,old.criterion) then raise exception 'answer identity immutable' using errcode='55000';end if;
 select * into r from mpbi_private.rounds where study_id=sid and round_id=rid for update;
 if r.status is distinct from 'open' or (r.deadline is not null and clock_timestamp()>=r.deadline) or exists(select 1 from mpbi_private.submissions where study_id=sid and round_id=rid and panelist_id=pid and final_at is not null) then raise exception 'answer locked' using errcode='55000';end if;
 if tg_op='DELETE' then return old;end if;return new;
end $$;
create trigger answer_guard before insert or update or delete on mpbi_private.answers for each row execute function mpbi_private.answer_guard();
create function mpbi_private.submission_guard() returns trigger language plpgsql set search_path='' as $$
declare r mpbi_private.rounds%rowtype; expected bigint; actual bigint;
begin
 if tg_op='DELETE' then raise exception 'submission deletion prohibited' using errcode='55000';end if;
 if tg_op='UPDATE' and ((new.study_id,new.round_id,new.panelist_id) is distinct from (old.study_id,old.round_id,old.panelist_id) or old.final_at is not null) then raise exception 'submission locked' using errcode='55000';end if;
 select * into r from mpbi_private.rounds where study_id=new.study_id and round_id=new.round_id for update;
 if r.status is distinct from 'open' or (r.deadline is not null and clock_timestamp()>=r.deadline) then raise exception 'submission locked' using errcode='55000';end if;
 if new.final_at is not null then
 select count(*)*3 into expected from mpbi_private.round_items where study_id=new.study_id and round_id=new.round_id;
 select count(*) into actual from mpbi_private.answers where study_id=new.study_id and round_id=new.round_id and panelist_id=new.panelist_id;
 if expected=0 or actual<>expected then raise exception 'incomplete response' using errcode='55000';end if;
 end if;return new;
end $$;
create trigger submission_guard before insert or update or delete on mpbi_private.submissions for each row execute function mpbi_private.submission_guard();

-- Private authorization helpers: user identity from verified Auth JWT; no user metadata authorization.
create function mpbi_private.actor(p_study uuid,p_role text) returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid();
begin
 if u is null or coalesce(auth.jwt()->>'is_anonymous','false')='true' or not exists(select 1 from mpbi_private.members m where m.study_id=p_study and m.user_id=u and m.member_role=p_role and m.active) then raise exception 'access denied' using errcode='42501';end if;
 return u;
end $$;
create function mpbi_private.my_panelist(p_study uuid,p_round uuid) returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=mpbi_private.actor(p_study,'panelist'); pid uuid;
begin
 select i.panelist_id into pid from mpbi_private.panel_identity i join mpbi_private.panelists p using(study_id,panelist_id) join mpbi_private.assignments a using(study_id,panelist_id)
 where i.study_id=p_study and i.user_id=u and a.round_id=p_round and p.active and p.consented;
 if pid is null then raise exception 'access denied' using errcode='42501';end if;return pid;
end $$;
create function mpbi_private.audit(p_study uuid,p_round uuid,p_action text) returns void language sql set search_path='' as $$
 insert into mpbi_private.audit_events(study_id,round_id,actor_user_id,action) values(p_study,p_round,auth.uid(),p_action)
$$;
create function mpbi_private.save_answer(p_study uuid,p_round uuid,p_item text,p_criterion text,p_rating smallint,p_abstain boolean) returns void language plpgsql security definer set search_path='' as $$
declare pid uuid; r mpbi_private.rounds%rowtype;
begin
 pid:=mpbi_private.my_panelist(p_study,p_round);
 select * into r from mpbi_private.rounds where study_id=p_study and round_id=p_round for update;
 if r.status is distinct from 'open' or (r.deadline is not null and clock_timestamp()>=r.deadline) then raise exception 'round closed' using errcode='55000';end if;
 if exists(select 1 from mpbi_private.submissions where study_id=p_study and round_id=p_round and panelist_id=pid and final_at is not null) then raise exception 'final response locked' using errcode='55000';end if;
 insert into mpbi_private.submissions(study_id,round_id,panelist_id) values(p_study,p_round,pid) on conflict do nothing;
 insert into mpbi_private.answers(study_id,round_id,panelist_id,item_code,criterion,rating,abstain) values(p_study,p_round,pid,p_item,p_criterion,p_rating,p_abstain)
 on conflict(study_id,round_id,panelist_id,item_code,criterion) do update set rating=excluded.rating,abstain=excluded.abstain;
 perform mpbi_private.audit(p_study,p_round,'answer_saved');
end $$;
create function mpbi_private.submit(p_study uuid,p_round uuid) returns void language plpgsql security definer set search_path='' as $$
declare pid uuid; r mpbi_private.rounds%rowtype; expected bigint; actual bigint;
begin
 pid:=mpbi_private.my_panelist(p_study,p_round);
 select * into r from mpbi_private.rounds where study_id=p_study and round_id=p_round for update;
 if r.status is distinct from 'open' or (r.deadline is not null and clock_timestamp()>=r.deadline) then raise exception 'round closed' using errcode='55000';end if;
 select count(*)*3 into expected from mpbi_private.round_items where study_id=p_study and round_id=p_round;
 select count(*) into actual from mpbi_private.answers where study_id=p_study and round_id=p_round and panelist_id=pid;
 if expected=0 or actual<>expected then raise exception 'incomplete response' using errcode='55000';end if;
 update mpbi_private.submissions set final_at=clock_timestamp() where study_id=p_study and round_id=p_round and panelist_id=pid and final_at is null;
 if not found then raise exception 'already final' using errcode='55000';end if;perform mpbi_private.audit(p_study,p_round,'submitted');
end $$;
-- Internal aggregation, only called by closed-round coordinator overview or release.
create function mpbi_private.aggregate_round(p_study uuid,p_round uuid) returns jsonb language sql stable set search_path='' as $$
 with stats as(
 select i.item_code,i.version,c.criterion,count(a.rating) n,count(*) filter(where a.abstain) abstentions,
 count(*) filter(where a.rating between 1 and 3) low,count(*) filter(where a.rating between 4 and 6) mid,count(*) filter(where a.rating between 7 and 9) high,
 percentile_cont(.5) within group(order by a.rating) median,percentile_cont(.25) within group(order by a.rating) q1,percentile_cont(.75) within group(order by a.rating) q3
 from mpbi_private.round_items i cross join (values('relevance'),('clarity'),('feasibility')) c(criterion)
 left join (mpbi_private.answers a join mpbi_private.submissions s using(study_id,round_id,panelist_id))
 on a.study_id=i.study_id and a.round_id=i.round_id and a.item_code=i.item_code and a.criterion=c.criterion and s.final_at is not null
 where i.study_id=p_study and i.round_id=p_round group by i.item_code,i.version,c.criterion
 ) select coalesce(jsonb_agg(to_jsonb(x)||jsonb_build_object('status',case when x.n<r.min_n then 'insufficient' when x.high::numeric/nullif(x.n,0)>=r.accept and x.low::numeric/nullif(x.n,0)<=r.opposition then 'accepted' when x.low::numeric/nullif(x.n,0)>=r.accept and x.high::numeric/nullif(x.n,0)<=r.opposition then 'rejected' else 'unresolved' end) order by x.item_code,x.criterion),'[]'::jsonb)
 from stats x cross join mpbi_private.rounds r where r.study_id=p_study and r.round_id=p_round
$$;
create function mpbi_private.transition(p_study uuid,p_round uuid,p_target text) returns void language plpgsql security definer set search_path='' as $$
declare r mpbi_private.rounds%rowtype;
begin
 perform mpbi_private.actor(p_study,'coordinator');
 select * into r from mpbi_private.rounds where study_id=p_study and round_id=p_round for update;
 if not found then raise exception 'access denied' using errcode='42501';end if;
 if p_target='open' and r.status='draft' then
 if not exists(select 1 from mpbi_private.round_items where study_id=p_study and round_id=p_round) or not exists(select 1 from mpbi_private.assignments where study_id=p_study and round_id=p_round) or (r.deadline is not null and clock_timestamp()>=r.deadline) then raise exception 'empty or expired round';end if;
 if r.previous_round_id is not null and not exists(select 1 from mpbi_private.rounds p where p.study_id=p_study and p.round_id=r.previous_round_id and p.number<r.number and p.status='released') then raise exception 'previous round not released';end if;
 update mpbi_private.rounds set status='open',opened_at=clock_timestamp() where study_id=p_study and round_id=p_round;
 elsif p_target='closed' and r.status='open' then
 update mpbi_private.rounds set status='closed',closed_at=clock_timestamp() where study_id=p_study and round_id=p_round;
 elsif p_target='released' and r.status='closed' then
 insert into mpbi_private.feedback(study_id,round_id,snapshot) values(p_study,p_round,mpbi_private.aggregate_round(p_study,p_round));
 update mpbi_private.rounds set status='released',released_at=clock_timestamp() where study_id=p_study and round_id=p_round;
 else raise exception 'invalid transition' using errcode='55000';end if;
 perform mpbi_private.audit(p_study,p_round,'round_'||p_target);
end $$;
create function mpbi_private.panel_round(p_study uuid,p_round uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare pid uuid; r mpbi_private.rounds%rowtype; payload jsonb; prev jsonb:=null;
begin
 pid:=mpbi_private.my_panelist(p_study,p_round);
 select * into r from mpbi_private.rounds where study_id=p_study and round_id=p_round;
 if r.status='draft' then raise exception 'round not available' using errcode='42501';end if;
 if r.previous_round_id is not null and exists(select 1 from mpbi_private.assignments where study_id=p_study and round_id=r.previous_round_id and panelist_id=pid) then
 select jsonb_agg(x) into prev from mpbi_private.feedback f cross join lateral jsonb_array_elements(f.snapshot) x
 where f.study_id=p_study and f.round_id=r.previous_round_id and exists(select 1 from mpbi_private.round_items i where i.study_id=p_study and i.round_id=p_round and i.item_code=x->>'item_code') and (x->>'n')::integer>=greatest(5,r.min_n);
 end if;
 select jsonb_build_object('number',r.number,'status',r.status,'deadline',r.deadline,'final',exists(select 1 from mpbi_private.submissions where study_id=p_study and round_id=p_round and panelist_id=pid and final_at is not null),
 'items',coalesce((select jsonb_agg(jsonb_build_object('code',i.item_code,'version',i.version,'domain',v.domain,'es',v.es,'en',v.en) order by i.item_code) from mpbi_private.round_items i join mpbi_private.item_versions v using(study_id,item_code,version) where i.study_id=p_study and i.round_id=p_round),'[]'::jsonb),
 'own_answers',coalesce((select jsonb_agg(jsonb_build_object('item',a.item_code,'criterion',a.criterion,'rating',a.rating,'abstain',a.abstain)) from mpbi_private.answers a where a.study_id=p_study and a.round_id=p_round and a.panelist_id=pid),'[]'::jsonb),
 'prior_feedback',prev) into payload;return payload;
end $$;
create function mpbi_private.coordinator_round(p_study uuid,p_round uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare r mpbi_private.rounds%rowtype;
begin
 perform mpbi_private.actor(p_study,'coordinator');
 select * into r from mpbi_private.rounds where study_id=p_study and round_id=p_round;
 if not found then raise exception 'access denied' using errcode='42501';end if;
 return jsonb_build_object('number',r.number,'status',r.status,'eligible',(select count(*) from mpbi_private.assignments where study_id=p_study and round_id=p_round),'final',(select count(*) from mpbi_private.submissions where study_id=p_study and round_id=p_round and final_at is not null),'draft',(select count(*) from mpbi_private.submissions where study_id=p_study and round_id=p_round and final_at is null),
 'results',case when r.status='released' then (select snapshot from mpbi_private.feedback where study_id=p_study and round_id=p_round) when r.status='closed' then mpbi_private.aggregate_round(p_study,p_round) else null end);
end $$;
-- Analyst pseudonymous dataset only after close; no identity map and no contact details.
create function mpbi_private.analyst_export(p_study uuid,p_round uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare payload jsonb;
begin
 perform mpbi_private.actor(p_study,'analyst');
 if not exists(select 1 from mpbi_private.rounds where study_id=p_study and round_id=p_round and status in ('closed','released')) then raise exception 'round not closed' using errcode='42501';end if;
 select coalesce(jsonb_agg(jsonb_build_object('panelist',a.panelist_id,'item',a.item_code,'version',i.version,'criterion',a.criterion,'rating',a.rating,'abstain',a.abstain)),'[]'::jsonb)
 into payload from mpbi_private.answers a join mpbi_private.submissions s using(study_id,round_id,panelist_id) join mpbi_private.round_items i using(study_id,round_id,item_code)
 where a.study_id=p_study and a.round_id=p_round and s.final_at is not null;
 perform mpbi_private.audit(p_study,p_round,'analyst_export');return payload;
end $$;

-- Exposed invoker wrappers delegate to checked, non-exposed functions. No direct table access.
create function mpbi_api.save_answer(p_study uuid,p_round uuid,p_item text,p_criterion text,p_rating smallint,p_abstain boolean) returns void language sql security invoker set search_path='' as $$select mpbi_private.save_answer(p_study,p_round,p_item,p_criterion,p_rating,p_abstain)$$;
create function mpbi_api.submit(p_study uuid,p_round uuid) returns void language sql security invoker set search_path='' as $$select mpbi_private.submit(p_study,p_round)$$;
create function mpbi_api.transition(p_study uuid,p_round uuid,p_target text) returns void language sql security invoker set search_path='' as $$select mpbi_private.transition(p_study,p_round,p_target)$$;
create function mpbi_api.panel_round(p_study uuid,p_round uuid) returns jsonb language sql security invoker set search_path='' as $$select mpbi_private.panel_round(p_study,p_round)$$;
create function mpbi_api.coordinator_round(p_study uuid,p_round uuid) returns jsonb language sql security invoker set search_path='' as $$select mpbi_private.coordinator_round(p_study,p_round)$$;
create function mpbi_api.analyst_export(p_study uuid,p_round uuid) returns jsonb language sql security invoker set search_path='' as $$select mpbi_private.analyst_export(p_study,p_round)$$;
revoke execute on all functions in schema mpbi_private,mpbi_api from public,anon,authenticated;
grant execute on function mpbi_private.save_answer(uuid,uuid,text,text,smallint,boolean),mpbi_private.submit(uuid,uuid),mpbi_private.transition(uuid,uuid,text),mpbi_private.panel_round(uuid,uuid),mpbi_private.coordinator_round(uuid,uuid),mpbi_private.analyst_export(uuid,uuid) to authenticated;
grant execute on function mpbi_api.save_answer(uuid,uuid,text,text,smallint,boolean),mpbi_api.submit(uuid,uuid),mpbi_api.transition(uuid,uuid,text),mpbi_api.panel_round(uuid,uuid),mpbi_api.coordinator_round(uuid,uuid),mpbi_api.analyst_export(uuid,uuid) to authenticated;
-- Future migrations: no implicit PUBLIC function EXECUTE from this creating role.
alter default privileges in schema mpbi_private,mpbi_api revoke execute on functions from public;
commit;
