-- Who a link lets in (A79): what each person can and cannot do with one.
-- Run by supabase/tests/run.sh against a throwaway Postgres; any failed
-- check stops it.
\set ON_ERROR_STOP on
\set QUIET on

create schema t;
grant usage on schema t to anon, authenticated;
-- Ids that read: person n, room n, link n.
create function t.p(n int) returns uuid language sql immutable as $$ select ('00000000-0000-4000-8000-0000000000' || lpad(n::text, 2, '0'))::uuid $$;
create function t.r(n int) returns uuid language sql immutable as $$ select ('00000000-0000-4000-9000-0000000000' || lpad(n::text, 2, '0'))::uuid $$;
create function t.l(n int) returns uuid language sql immutable as $$ select ('00000000-0000-4000-a000-0000000000' || lpad(n::text, 2, '0'))::uuid $$;
-- Run something as a signed-in person, as PostgREST does.
create function t.as_person(n int, q text) returns text language plpgsql as $$
declare answer text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', t.p(n), 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', t.p(n)::text, true);
  set local role authenticated;
  execute q into answer;
  reset role;
  return answer;
exception when others then
  reset role;
  return 'ERR ' || sqlerrm;
end $$;
create function t.is(what text, got text, want text) returns void language plpgsql as $$
begin
  if got is distinct from want then raise exception 'FAILED %: got %, wanted %', what, got, want; end if;
  raise notice 'ok  %', what;
end $$;
create function t.starts(n int, room int, link int) returns void language plpgsql as $$
begin
  perform t.is('start room', t.as_person(n, format('insert into rooms (id) values (%L) returning 1', t.r(room))), '1');
  perform t.is('sit down', t.as_person(n, format('insert into memberships (room_id, person_id) values (%L, %L) returning 1', t.r(room), t.p(n))), '1');
  perform t.mints(n, room, link);
end $$;
create function t.mints(n int, room int, link int) returns void language plpgsql as $$
begin
  perform t.is('make a link', t.as_person(n, format('insert into invites (id, room_id, created_by) values (%L, %L, %L) returning 1', t.l(link), t.r(room), t.p(n))), '1');
end $$;
create function t.used(n int, link int) returns text language sql as $$ select t.as_person(n, format('select use_invite(%L) ->> ''joined''', t.l(link))) $$;
create function t.inside(n int, room int) returns text language sql as $$ select (exists (select 1 from memberships where room_id = t.r(room) and person_id = t.p(n)))::text $$;

insert into profiles (id, name) select t.p(n), 'Person ' || n from generate_series(1, 60) n;

\echo -- a couple
select t.starts(1, 1, 1);
select t.is('says it seats, not asks', t.as_person(2, format('select invite_details(%L) ->> ''asks''', t.l(1))), 'false');
select t.is('partner joins', t.used(2, 1), 'true');
select t.is('the other is told', (select count(*)::text from push_outbox where kind = 'joined' and actor_id = t.p(2)), '1');
select t.is('stranger with the same link', t.used(3, 1), 'ERR invite_expired');
select t.is('stranger, from an old app', t.as_person(3, format('select accept_invite(%L)', t.l(1))), 'ERR invite_expired');
select t.is('a spent link names nobody', t.as_person(3, format('select invite_details(%L) ->> ''inviter_name''', t.l(1))), null);
select t.is('nor to an old app', t.as_person(3, format('select inviter_name || expired from invite_preview(%L)', t.l(1))), 'Someonetrue');
select t.is('partner taps it again', t.used(2, 1), 'true');
select t.is('the phone sends its old row up', t.as_person(1, format('insert into invites (id, room_id, created_by, expires_at) values (%L, %L, %L, now() + interval ''20 days'') on conflict (id) do update set expires_at = excluded.expires_at returning (expires_at < now())::text', t.l(1), t.r(1), t.p(1))), 'true');
select t.is('still spent', t.used(3, 1), 'ERR invite_expired');

\echo -- a third person: asks
select t.mints(2, 1, 2);
select t.is('asks', t.used(3, 2), 'false');
select t.is('not inside', t.inside(3, 1), 'false');
insert into readings (id, room_id, book_id, scale, started_at) values (t.r(91), t.r(1), 'RUT', 'small', now());
insert into notes (id, reading_id, author_id, kind, body, book_id, chapter, verse) values (t.l(91), t.r(91), t.p(1), 'written', 'ours', 'RUT', 1, 1);
select t.is('reads no note while waiting', t.as_person(3, 'select count(*) from notes'), '0');
select t.is('sees no reading', t.as_person(3, 'select count(*) from readings'), '0');
select t.is('old app cannot slip in', t.as_person(3, format('select accept_invite(%L)', t.l(2))), 'ERR invite_expired');
select t.is('asker cannot let themselves in', t.as_person(3, format('select let_in(%L, %L)', t.r(1), t.p(3))), 'ERR not_a_member');
select t.is('asker cannot write a membership', left(t.as_person(3, format('insert into memberships (room_id, person_id) values (%L, %L) returning 1', t.r(1), t.p(3))), 3), 'ERR');
select t.used(3, 2);
select t.is('told once', (select count(*)::text from push_outbox where kind = 'asked' and actor_id = t.p(3)), '1');
select t.is('members see who asks', t.as_person(1, format('select p.name from knocks k join profiles p on p.id = k.person_id where k.room_id = %L', t.r(1))), 'Person 3');
select t.is('let in', t.as_person(1, format('select let_in(%L, %L)', t.r(1), t.p(3))), '');
select t.is('inside now', t.inside(3, 1), 'true');
select t.is('has not said yes to being found', (select would_open::text from memberships where room_id = t.r(1) and person_id = t.p(3)), 'false');
select t.is('the asker is told', (select count(*)::text from push_outbox where kind = 'let_in' and target_id = t.p(3)), '1');

\echo -- taking someone out
select t.is('a later arrival cannot remove', t.as_person(3, format('select remove_from_room(%L, %L)', t.r(1), t.p(1))), 'ERR not_yours');
select t.is('nor by an earlier date', t.as_person(3, format('update memberships set joined_at = now() - interval ''9 years'' where person_id = %L returning (joined_at > now() - interval ''1 year'')::text', t.p(3))), 'true');
insert into notes (id, reading_id, author_id, kind, body, book_id, chapter, verse) values (t.l(92), t.r(91), t.p(3), 'written', 'theirs', 'RUT', 1, 2);
select t.is('the first can', t.as_person(1, format('select remove_from_room(%L, %L, true)', t.r(1), t.p(3))), '');
select t.is('gone', t.inside(3, 1), 'false');
select t.is('their note gone, ours kept', (select string_agg(body, ',') from notes), 'ours');
select t.is('reads nothing after', t.as_person(3, 'select count(*) from notes'), '0');
select t.is('the old link is dead', t.used(3, 2), 'ERR invite_expired');
select t.is('cannot make a link from outside', left(t.as_person(3, format('insert into invites (room_id, created_by) values (%L, %L) returning 1', t.r(1), t.p(3))), 3), 'ERR');

\echo -- the wrong person, first
select t.starts(5, 2, 10);
select t.is('stranger first', t.used(6, 10), 'true');
select t.is('stranger cannot put out the one who invited', t.as_person(6, format('select remove_from_room(%L, %L)', t.r(2), t.p(5))), 'ERR not_yours');
select t.is('removed', t.as_person(5, format('select remove_from_room(%L, %L)', t.r(2), t.p(6))), '');
select t.mints(5, 2, 11);
select t.is('the right one', t.used(7, 11), 'true');

\echo -- a small group, before anyone is in it
select t.starts(10, 3, 20);
select t.is('a phone cannot set the door itself', left(t.as_person(10, format('update rooms set door = ''ask'' where id = %L returning 1', t.r(3))), 27), 'ERR door_only_by_its_keeper');
select t.is('set the door', t.as_person(10, format('select set_door(%L, ''ask'')', t.r(3))), '');
select t.is('says it asks', t.as_person(11, format('select invite_details(%L) ->> ''asks''', t.l(20))), 'true');
select t.is('first one asks', t.used(11, 20), 'false');
select t.is('second one too, on the same link', t.used(12, 20), 'false');
select t.is('let in', t.as_person(10, format('select let_in(%L, %L)', t.r(3), t.p(11))), '');
select t.is('any member lets in', t.as_person(11, format('select let_in(%L, %L)', t.r(3), t.p(12))), '');
select t.is('only the keeper changes the door', t.as_person(11, format('select set_door(%L, ''one'')', t.r(3))), 'ERR not_yours');
select t.is('call the link back', t.as_person(11, format('select renew_invite(%L)', t.r(3))), '');
select t.is('dead', t.used(13, 20), 'ERR invite_expired');
select t.mints(11, 3, 21);
delete from memberships where room_id = t.r(3) and person_id = t.p(11);
select t.is('a link goes with whoever made it', t.used(13, 21), 'ERR invite_expired');

\echo -- a youth group
select t.starts(20, 4, 30);
select t.is('lead it', t.as_person(20, format('select set_door(%L, ''leader'')', t.r(4))), '');
select t.used(21, 30), t.used(22, 30);
select t.is('leader lets in', t.as_person(20, format('select let_in(%L, %L)', t.r(4), t.p(21))), '');
select t.is('a member cannot', t.as_person(21, format('select let_in(%L, %L)', t.r(4), t.p(22))), 'ERR not_yours');
select t.is('nor see who asks', t.as_person(21, 'select count(*) from knocks'), '0');
select t.is('nor their name', t.as_person(21, format('select count(*) from profiles where id = %L', t.p(22))), '0');
select t.is('nor see the link', t.as_person(21, 'select count(*) from invites'), '0');
select t.is('nor make one', left(t.as_person(21, format('insert into invites (room_id, created_by) values (%L, %L) returning 1', t.r(4), t.p(21))), 3), 'ERR');
select t.is('nor call it back', t.as_person(21, format('select renew_invite(%L)', t.r(4))), 'ERR not_yours');
select t.is('nor remove', t.as_person(21, format('select remove_from_room(%L, %L)', t.r(4), t.p(20))), 'ERR not_yours');
select t.is('nor take the lead', left(t.as_person(21, format('update rooms set leader_id = %L where id = %L returning 1', t.p(21), t.r(4))), 27), 'ERR door_only_by_its_keeper');
update memberships set would_open = true where room_id = t.r(4);
select t.is('never found by strangers', t.as_person(40, format('select room_is_open(%L)', t.r(4))), 'false');
delete from memberships where room_id = t.r(4) and person_id = t.p(20);
select t.is('nobody leads by outlasting', t.as_person(21, format('select set_door(%L, ''one'')', t.r(4))), 'ERR not_yours');
select t.is('and nobody new gets in', t.used(23, 30), 'ERR invite_expired');

\echo -- a room everyone has left
delete from memberships where room_id = t.r(1);
select t.is('not listed', t.as_person(50, format('select count(*) from rooms where id = %L', t.r(1))), '0');
select t.is('not sat down in', left(t.as_person(50, format('insert into memberships (room_id, person_id) values (%L, %L) returning 1', t.r(1), t.p(50))), 3), 'ERR');

\echo -- limits
select t.starts(51, 5, 40);
select t.is('no link lives longer than thirty days', t.as_person(51, format('update invites set expires_at = now() + interval ''9 years'' where id = %L returning (expires_at < now() + interval ''31 days'')::text', t.l(40))), 'true');
select t.is('signed out', ((select set_config('request.jwt.claims', '{"role":"anon"}', false)) is not null)::text || ' ' || (select invite_details(t.l(40)) ->> 'member'), 'true false');
select t.is('the inner functions are not callable', left(t.as_person(51, format('select through_a_link(%L, true)', t.l(40))), 21), 'ERR permission denied');

\echo -- who is told
insert into push_devices (token, person_id, platform, quiet_start, quiet_end)
  select 'token-' || n, t.p(n), 'ios', 0, 0 from unnest(array[51, 52, 53]) n;
update push_outbox set claimed_at = now();
select t.is('second person joins', t.used(52, 40), 'true');
select t.is('told, by name', (select m ->> 'kind' || ' ' || (m ->> 'actorName') || ' ' || (m -> 'devices' -> 0 ->> 'token') from (select push_claim() -> 0 as m) x), 'joined Person 52 token-51');
\echo all ok
