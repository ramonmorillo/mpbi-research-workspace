-- Additive synthetic draft batch; no changes to existing answers or core rules.
create function mpbi_private.save_answers_batch(p_study uuid,p_round uuid,p_answers jsonb) returns integer
language plpgsql security definer set search_path='' as $$
declare x jsonb; n integer;
begin
 perform mpbi_private.my_panelist(p_study,p_round);
 if p_answers is null or jsonb_typeof(p_answers)<>'array' then raise exception 'invalid answer batch' using errcode='22023';end if;
 n:=jsonb_array_length(p_answers);
 if n<1 or n>50 then raise exception 'invalid batch size' using errcode='22023';end if;
 for x in select value from jsonb_array_elements(p_answers) loop
  if jsonb_typeof(x)<>'object' or not (x ?& array['item','criterion','rating','abstain']) or jsonb_typeof(x->'item')<>'string' or jsonb_typeof(x->'criterion')<>'string' or jsonb_typeof(x->'abstain')<>'boolean' or jsonb_typeof(x->'rating') not in ('number','null') or (jsonb_typeof(x->'rating')='number' and (x->>'rating') !~ '^[1-9]$') then raise exception 'invalid answer format' using errcode='22023';end if;
 end loop;
 if (select count(distinct (value->>'item',value->>'criterion')) from jsonb_array_elements(p_answers))<>n then raise exception 'duplicate answer' using errcode='22023';end if;
 for x in select value from jsonb_array_elements(p_answers) order by value->>'item',value->>'criterion' loop
  perform mpbi_private.save_answer(p_study,p_round,x->>'item',x->>'criterion',(x->>'rating')::smallint,(x->>'abstain')::boolean);
 end loop;
 return n;
end $$;
create function mpbi_api.save_answers_batch(p_study uuid,p_round uuid,p_answers jsonb) returns integer language sql security invoker set search_path='' as $$select mpbi_private.save_answers_batch(p_study,p_round,p_answers)$$;
revoke execute on function mpbi_private.save_answers_batch(uuid,uuid,jsonb),mpbi_api.save_answers_batch(uuid,uuid,jsonb) from public,anon,authenticated;
grant execute on function mpbi_private.save_answers_batch(uuid,uuid,jsonb),mpbi_api.save_answers_batch(uuid,uuid,jsonb) to authenticated;
