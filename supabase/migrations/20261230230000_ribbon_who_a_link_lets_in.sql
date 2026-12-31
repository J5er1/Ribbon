-- Who a link lets in (docs/deviations.md A79).
--
-- Owner: *"What's stopping people from just stealing people's invite
-- links?"* Until now, nothing: a link seated anyone who held it, any number
-- of times for thirty days, and nobody could be taken out of a room or a
-- link called back. From here:
--
-- 1. A link into a room of one seats one person, once, and is spent. That
--    is a couple, and it is as easy for them as it was.
-- 2. A link into any other room only asks. The ask is a knock (A72), and
--    somebody inside lets them in. A room can say from its start that it is
--    one of these (rooms.door = 'ask', a small group), and a room of two
--    already is one, whatever it said.
-- 3. A room may have a leader (rooms.door = 'leader', a youth group): only
--    they see the link, see who is asking, and let anyone in.
-- 4. Whoever has been in a room longest, or its leader, can take someone
--    out of it. That ends every link into the room.
-- 5. Whoever may let people in may call the links back.
--
-- An app from before this keeps working: accept_invite seats who it still
-- may, and otherwise says the invite has expired, which that app has words
-- for. It already shows knocks, so somebody on it can let an asker in.
--
-- And one repair. A room with nobody in it could be seen, and sat down in,
-- by anyone signed in, on the grounds that it "holds nobody's content".
-- One that everybody has left holds everything they wrote. Only a room
-- where nothing was ever begun is open that way now.

-- ----------------------------------------------------------- the columns

alter table public.rooms
  add column if not exists door text not null default 'one'
    check (door in ('one', 'ask', 'leader')),
  -- Kept when they leave: a youth group whose leader has gone lets nobody
  -- in, rather than making a leader of whoever is next.
  add column if not exists leader_id uuid references public.profiles (id) on delete set null;

alter table public.invites
  add column if not exists revoked_at timestamptz;

-- Whether an ask came by a link. Somebody who asked because they found the
-- room has said yes to its being found; somebody handed a link has not.
alter table public.knocks
  add column if not exists invited boolean not null default false;

-- ----------------------------------------------- what a phone may not say

-- rooms_update is any member's, so the door is set only by set_door, which
-- runs as its owner and is not caught here.
create or replace function public.door_only_by_its_keeper() returns trigger
language plpgsql
set search_path = public
as $$
begin
  if current_user in ('authenticated', 'anon') and (
       tg_op = 'INSERT' and (new.door <> 'one' or new.leader_id is not null)
       or tg_op = 'UPDATE' and (new.door is distinct from old.door
                                or new.leader_id is distinct from old.leader_id)) then
    raise exception 'door_only_by_its_keeper' using errcode = '42501';
  end if;
  return new;
end;
$$;

create or replace trigger rooms_door_only_by_its_keeper before insert or update on public.rooms
  for each row execute function public.door_only_by_its_keeper();

-- Who came first decides who can take someone out, so nobody writes
-- themselves an earlier arrival. Put back quietly rather than refused: a
-- phone sends the whole row again whenever it changes its ink.
create or replace function public.arrived_when_they_arrived() returns trigger
language plpgsql
set search_path = public
as $$
begin
  if tg_op = 'UPDATE' then
    new.joined_at := old.joined_at;
  else
    new.joined_at := least(coalesce(new.joined_at, now()), now());
  end if;
  return new;
end;
$$;

create or replace trigger memberships_arrived_when_they_arrived before insert or update on public.memberships
  for each row execute function public.arrived_when_they_arrived();

-- A link lives thirty days at most, and one called back stays back: a phone
-- that has not heard yet sends its old row up again.
create or replace function public.invites_stay_called_back() returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.expires_at := least(new.expires_at, now() + interval '30 days');
  if tg_op = 'UPDATE' and old.revoked_at is not null then
    new.revoked_at := old.revoked_at;
    new.expires_at := old.expires_at;
  elsif current_user in ('authenticated', 'anon') then
    new.revoked_at := null;
  end if;
  return new;
end;
$$;

create or replace trigger invites_stay_called_back before insert or update on public.invites
  for each row execute function public.invites_stay_called_back();

-- ---------------------------------------------------------- who may what

-- Whose the room is to keep: its leader, or whoever has been in it longest.
create or replace function public.room_keeper(target_room uuid) returns uuid
language sql stable security definer
set search_path = public
as $$
  select case when r.door = 'leader' then r.leader_id else (
    select m.person_id from memberships m where m.room_id = r.id
    order by m.joined_at, m.id limit 1) end
  from rooms r where r.id = target_room;
$$;

create or replace function public.person_may_let_in(target_room uuid, person uuid) returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from memberships m join rooms r on r.id = m.room_id
    where m.room_id = target_room and m.person_id = person
      and (r.door <> 'leader' or r.leader_id = person));
$$;

-- The caller's own, for the policies.
create or replace function public.may_let_in(target_room uuid) returns boolean
language sql stable security definer
set search_path = public
as $$
  select public.person_may_let_in(target_room, (select public.current_user_id()));
$$;

revoke execute on function public.room_keeper(uuid) from public, anon, authenticated;
revoke execute on function public.person_may_let_in(uuid, uuid) from public, anon, authenticated;
revoke execute on function public.may_let_in(uuid) from public;
grant execute on function public.may_let_in(uuid) to anon, authenticated;

-- The link, and the asks, are for whoever answers the door.
alter policy invites_select on public.invites using (public.may_let_in(room_id));
alter policy invites_insert on public.invites
  with check (created_by = (select public.current_user_id()) and public.may_let_in(room_id));
alter policy invites_update on public.invites
  using (created_by = (select public.current_user_id()) and public.may_let_in(room_id));
alter policy knocks_select on public.knocks
  using (
    person_id = (select public.current_user_id())
    or (public.may_let_in(room_id) and not public.blocked_with_me(person_id)));
alter policy knocks_delete on public.knocks
  using (person_id = (select public.current_user_id()) or public.may_let_in(room_id));

create or replace function public.asks_into_my_room(person uuid) returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from knocks k
    where k.person_id = person
      and k.created_at > now() - interval '14 days'
      and public.may_let_in(k.room_id));
$$;

-- A leader's group is never found by strangers, whoever says yes.
create or replace function public.room_is_open(target_room uuid) returns boolean
language sql stable security definer
set search_path = public
as $$
  select exists (
       select 1 from rooms
       where id = target_room and not is_paused and closed_at is null and door <> 'leader')
     and exists (select 1 from memberships where room_id = target_room)
     and not exists (
       select 1 from memberships where room_id = target_room and not would_open);
$$;

-- The repair: nobody in it, and nothing ever begun in it.
create or replace function public.room_has_no_members(target_room uuid) returns boolean
language sql stable security definer
set search_path = public
as $$
  select not exists (select 1 from memberships where room_id = target_room)
     and not exists (select 1 from readings where room_id = target_room);
$$;

-- --------------------------------------------------------------- the door

create or replace function public.set_door(target_room uuid, new_door text) returns void
language plpgsql security definer
set search_path = public
as $$
declare
  uid uuid := (select public.current_user_id());
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  perform 1 from rooms where id = target_room for update;
  if not public.is_member(target_room) or public.room_keeper(target_room) is distinct from uid then
    raise exception 'not_yours';
  end if;
  update rooms
  set door = new_door, leader_id = case when new_door = 'leader' then uid end
  where id = target_room;
end;
$$;

-- Every link into the room, ended.
create or replace function public.call_back_links(target_room uuid) returns void
language sql security definer
set search_path = public
as $$
  update invites set revoked_at = now(), expires_at = least(expires_at, now() - interval '1 second')
  where room_id = target_room and revoked_at is null;
$$;

create or replace function public.renew_invite(target_room uuid) returns void
language plpgsql security definer
set search_path = public
as $$
begin
  if not public.may_let_in(target_room) then raise exception 'not_yours'; end if;
  perform public.call_back_links(target_room);
end;
$$;

-- Someone who leaves takes their links with them.
create or replace function public.links_go_with_them() returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  update invites set revoked_at = now(), expires_at = least(expires_at, now() - interval '1 second')
  where room_id = old.room_id and created_by = old.person_id and revoked_at is null;
  return null;
end;
$$;

create or replace trigger memberships_links_go_with_them after delete on public.memberships
  for each row execute function public.links_go_with_them();

-- Taking someone out. What they wrote stays, as it does when somebody
-- leaves, unless it is asked to go too: the wrong person's marks are
-- nobody's keepsake.
create or replace function public.remove_from_room(
  target_room uuid, person uuid, and_what_they_left boolean default false)
returns void
language plpgsql security definer
set search_path = public
as $$
declare
  uid uuid := (select public.current_user_id());
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  perform 1 from rooms where id = target_room for update;
  if person = uid or not public.is_member(target_room)
     or public.room_keeper(target_room) is distinct from uid then
    raise exception 'not_yours';
  end if;
  delete from memberships where room_id = target_room and person_id = person;
  delete from knocks where room_id = target_room and person_id = person;
  perform public.call_back_links(target_room);
  if and_what_they_left then
    delete from notes n using readings r
      where r.id = n.reading_id and r.room_id = target_room and n.author_id = person;
    delete from highlights h using readings r
      where r.id = h.reading_id and r.room_id = target_room and h.author_id = person;
    delete from exchanges where room_id = target_room and person_id = person;
  end if;
end;
$$;

-- -------------------------------------------------------- using a link

-- What a link says before it is used. Signed out it says who and where;
-- a spent one says only that it is spent.
create or replace function public.invite_details(invite_token uuid) returns jsonb
language sql stable security definer
set search_path = public
as $$
  select case
    when me.member then jsonb_build_object(
      'inviter_name', p.name, 'room_name', r.name, 'room_id', r.id,
      'expired', false, 'full', false, 'asks', false, 'asked', false, 'member', true)
    when i.expires_at < now() or r.closed_at is not null then jsonb_build_object(
      'expired', true, 'full', false, 'asks', false, 'asked', false, 'member', false)
    else jsonb_build_object(
      'inviter_name', p.name, 'room_name', r.name,
      'expired', false, 'full', here.n >= 12,
      'asks', r.door <> 'one' or here.n >= 2,
      'asked', exists (
        select 1 from knocks k
        where k.room_id = r.id and k.person_id = me.id
          and k.created_at > now() - interval '14 days'),
      'member', false)
    end
  from invites i
  join rooms r on r.id = i.room_id
  left join profiles p on p.id = i.created_by
  cross join lateral (select count(*) as n from memberships m where m.room_id = r.id) here
  cross join lateral (
    select u.id, exists (
      select 1 from memberships m where m.room_id = r.id and m.person_id = u.id) as member
    from (select public.current_user_id() as id) u) me
  where i.id = invite_token;
$$;

create or replace function public.invite_preview(invite_token uuid)
returns table (inviter_name text, room_name text, expired boolean, "full" boolean)
language sql stable security definer
set search_path = public
as $$
  select
    case when gone.yes then 'Someone' else coalesce(p.name, 'Someone') end,
    case when gone.yes then null else r.name end,
    gone.yes,
    (select count(*) from memberships m where m.room_id = i.room_id) >= 12
  from invites i
  left join profiles p on p.id = i.created_by
  left join rooms r on r.id = i.room_id
  cross join lateral (select i.expires_at < now() or r.closed_at is not null as yes) gone
  where i.id = invite_token;
$$;

-- The one way through, for both of the functions phones call.
create or replace function public.through_a_link(invite_token uuid, may_ask boolean)
returns jsonb
language plpgsql security definer
set search_path = public
as $$
declare
  inv invites%rowtype;
  here int;
  the_door text;
  uid uuid := public.current_user_id();
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  select * into inv from invites where id = invite_token;
  if inv.id is null then raise exception 'invite_not_found'; end if;
  -- First, so that the link your partner has already used still opens the
  -- room for them.
  if exists (select 1 from memberships where room_id = inv.room_id and person_id = uid) then
    return jsonb_build_object('room_id', inv.room_id, 'joined', true);
  end if;
  -- Two people on one link: the second waits here, and then reads what the
  -- first left of it.
  select door into the_door from rooms where id = inv.room_id for update;
  select * into inv from invites where id = invite_token;
  select count(*) into here from memberships where room_id = inv.room_id;
  if inv.expires_at < now() or here = 0
     or exists (select 1 from rooms where id = inv.room_id and closed_at is not null) then
    raise exception 'invite_expired';
  end if;
  if here >= 12 then raise exception 'room_full'; end if;

  if the_door = 'one' and here = 1 then
    insert into memberships (room_id, person_id) values (inv.room_id, uid);
    perform public.call_back_links(inv.room_id);
    delete from knocks where room_id = inv.room_id and person_id = uid;
    insert into push_outbox (kind, room_id, actor_id) values ('joined', inv.room_id, uid);
    return jsonb_build_object('room_id', inv.room_id, 'joined', true);
  end if;

  if not may_ask then raise exception 'invite_expired'; end if;
  -- A link passed round a school is not a way to fill somebody's screen.
  if (select count(*) from knocks
      where room_id = inv.room_id and person_id <> uid
        and created_at > now() - interval '14 days') >= 40 then
    raise exception 'room_full';
  end if;
  insert into knocks (room_id, person_id, invited) values (inv.room_id, uid, true)
  on conflict (room_id, person_id) do update set created_at = now(), invited = true;
  -- Told once an hour, however often they ask.
  if not exists (
    select 1 from push_outbox
    where kind = 'asked' and room_id = inv.room_id and actor_id = uid
      and created_at > now() - interval '1 hour') then
    insert into push_outbox (kind, room_id, actor_id) values ('asked', inv.room_id, uid);
  end if;
  return jsonb_build_object('room_id', inv.room_id, 'joined', false);
end;
$$;

create or replace function public.use_invite(invite_token uuid) returns jsonb
language sql security definer
set search_path = public
as $$ select public.through_a_link(invite_token, true); $$;

create or replace function public.accept_invite(invite_token uuid) returns uuid
language sql security definer
set search_path = public
as $$ select (public.through_a_link(invite_token, false) ->> 'room_id')::uuid; $$;

create or replace function public.let_in(target_room uuid, person uuid)
returns void
language plpgsql security definer
set search_path = public
as $$
declare
  uid uuid := (select public.current_user_id());
  by_link boolean;
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  if not public.is_member(target_room) then raise exception 'not_a_member'; end if;
  if not public.may_let_in(target_room) then raise exception 'not_yours'; end if;
  perform 1 from rooms where id = target_room for update;
  if exists (select 1 from memberships where room_id = target_room and person_id = person) then
    delete from knocks where room_id = target_room and person_id = person;
    return;
  end if;
  select invited into by_link from knocks
  where room_id = target_room and person_id = person
    and created_at > now() - interval '14 days';
  if by_link is null or public.blocked_with_me(person) then raise exception 'no_ask'; end if;
  if (select count(*) from memberships where room_id = target_room) >= 12 then
    raise exception 'room_full';
  end if;
  insert into memberships (room_id, person_id, would_open)
  values (target_room, person, not by_link)
  on conflict (room_id, person_id) do nothing;
  delete from knocks where room_id = target_room and person_id = person;
  insert into push_outbox (kind, room_id, actor_id, target_id)
  values ('let_in', target_room, uid, person);
end;
$$;

revoke execute on function public.call_back_links(uuid) from public, anon, authenticated;
revoke execute on function public.links_go_with_them() from public, anon, authenticated;
revoke execute on function public.through_a_link(uuid, boolean) from public, anon, authenticated;
revoke execute on function public.set_door(uuid, text) from public, anon;
revoke execute on function public.renew_invite(uuid) from public, anon;
revoke execute on function public.remove_from_room(uuid, uuid, boolean) from public, anon;
revoke execute on function public.use_invite(uuid) from public, anon;
revoke execute on function public.invite_details(uuid) from public;
grant execute on function public.set_door(uuid, text) to authenticated;
grant execute on function public.renew_invite(uuid) to authenticated;
grant execute on function public.remove_from_room(uuid, uuid, boolean) to authenticated;
grant execute on function public.use_invite(uuid) to authenticated;
grant execute on function public.invite_details(uuid) to anon, authenticated;

-- ------------------------------------------------------- telling a phone

alter table public.push_outbox drop constraint if exists push_outbox_kind_check;
alter table public.push_outbox add constraint push_outbox_kind_check
  check (kind in ('note', 'cards', 'finished', 'reading', 'left', 'thinking',
                  'reply', 'word', 'prayer', 'tonight', 'yes',
                  'joined', 'asked', 'let_in'));

-- push_claim as 20261230210000_ribbon_what_passes_between has it, with one
-- branch more.
create or replace function public.push_claim()
returns jsonb
language plpgsql security definer
set search_path = public
as $$
declare
  o push_outbox%rowtype;
  messages jsonb := '[]'::jsonb;
  message jsonb;
  devices jsonb;
  actor text;
  book text;
begin
  -- The rolling part. Nothing here outlives its purpose.
  delete from push_outbox
  where (kind in ('reading', 'left', 'thinking') and created_at < now() - interval '5 minutes')
     or created_at < now() - interval '1 day';
  delete from live_activities where started_at < now() - interval '12 hours';

  for o in
    update push_outbox set claimed_at = now()
    where id in (
      select id from push_outbox
      where claimed_at is null
      order by id
      limit 100
      for update skip locked)
    returning *
  loop
    select name into actor from profiles where id = o.actor_id;
    select book_id into book from readings where id = o.reading_id;
    message := jsonb_build_object(
      'kind', o.kind, 'room', o.room_id, 'reading', o.reading_id,
      'actor', o.actor_id, 'actorName', actor, 'book', book, 'fresh', o.fresh);
    devices := null;

    if o.kind = 'note' then
      -- Taken back before it was sent: nothing to say.
      continue when not exists (select 1 from notes where id = o.ref_id);
      select message || jsonb_build_object(
               'book', n.book_id, 'chapter', n.chapter, 'verse', n.verse,
               -- A second note from the same person inside half an hour
               -- names only the person (§10.3): listing them would be a
               -- count in prose.
               'several', exists (
                 select 1 from push_outbox p
                 where p.kind = 'note' and p.room_id = o.room_id
                   and p.actor_id = o.actor_id and p.id <> o.id
                   and p.created_at > now() - interval '30 minutes'))
        into message
        from notes n where n.id = o.ref_id;
      select jsonb_agg(jsonb_build_object(
               'token', a.token, 'platform', a.platform, 'environment', a.environment))
        into devices
        from push_audience(o.room_id, o.actor_id, 'notesLeft', true, true) a
        where not exists (
          select 1 from note_founds f where f.note_id = o.ref_id and f.person_id = a.person_id);

    elsif o.kind = 'cards' then
      continue when not exists (select 1 from cards where id = o.ref_id and state = 'open');
      select message || jsonb_build_object('chapter', c.chapter)
        into message from cards c where c.id = o.ref_id;
      select jsonb_agg(jsonb_build_object(
               'token', a.token, 'platform', a.platform, 'environment', a.environment))
        into devices
        from push_audience(o.room_id, o.actor_id, 'cardsOpen', true, true) a;

    elsif o.kind = 'finished' then
      select jsonb_agg(jsonb_build_object(
               'token', a.token, 'platform', a.platform, 'environment', a.environment))
        into devices
        from push_audience(o.room_id, o.actor_id, null, true, true) a;

    elsif o.kind = 'reading' then
      continue when not exists (
        select 1 from readings where id = o.reading_id and finished_at is null);
      -- A phone already showing this reader's Live Activity gets it kept
      -- current; one that isn't gets it started, and the row that says so
      -- is written now, so a heartbeat ten minutes later updates rather
      -- than starting a second one.
      with audience as (
        select a.*, l.activity_token, (l.device_token is not null) as running
        from push_audience(o.room_id, o.actor_id, 'inTheBook', false, true) a
        left join live_activities l
          on l.device_token = a.token and l.room_id = o.room_id and l.reader_id = o.actor_id
      ), started as (
        insert into live_activities (device_token, room_id, reader_id)
        select token, o.room_id, o.actor_id from audience
        where platform = 'ios' and live_start_token is not null and not running
        on conflict do nothing
        returning device_token
      )
      select jsonb_agg(jsonb_build_object(
               'token', token, 'platform', platform, 'environment', environment,
               'liveStart', live_start_token, 'activity', activity_token,
               'running', running))
        into devices
        from audience;

    elsif o.kind = 'left' then
      -- Every phone showing this reader's Live Activity, whatever its
      -- switches say now — ending a thing is never an interruption — and
      -- every Android phone whose "reading" notification stands in for one.
      with ended as (
        delete from live_activities l
        using push_devices d
        where l.room_id = o.room_id and l.reader_id = o.actor_id
          and d.token = l.device_token
        returning d.token, d.platform, d.environment, l.activity_token
      )
      select jsonb_agg(x) into devices from (
        select jsonb_build_object(
                 'token', token, 'platform', platform, 'environment', environment,
                 'activity', activity_token) as x
        from ended where activity_token is not null
        union all
        select jsonb_build_object('token', a.token, 'platform', a.platform)
        from push_audience(o.room_id, o.actor_id, 'inTheBook', false, false) a
        where a.platform = 'android'
      ) everyone;

    elsif o.kind = 'thinking' then
      continue when not exists (
        select 1 from memberships where room_id = o.room_id and person_id = o.target_id);
      select jsonb_agg(jsonb_build_object(
               'token', a.token, 'platform', a.platform, 'environment', a.environment))
        into devices
        from push_audience(o.room_id, o.actor_id, 'thinkingOfYou', true, true) a
        where a.person_id = o.target_id;

    elsif o.kind in ('reply', 'word', 'prayer', 'tonight', 'yes') then
      -- Taken back before it was sent, or an evening already gone.
      continue when not exists (
        select 1 from exchanges e
        where e.id = o.ref_id and (o.kind <> 'tonight' or e.at > now()));
      select message || jsonb_build_object(
               'book', coalesce(e.book_id, book), 'chapter', e.chapter, 'verse', e.verse)
        into message
        from exchanges e where e.id = o.ref_id;
      -- Only the iPhone has these (A77); an older app would not know the
      -- words. A reply goes to whoever it is said to: the one whose mark or
      -- note it is, and anyone else who has said something there.
      select jsonb_agg(jsonb_build_object(
               'token', a.token, 'platform', a.platform, 'environment', a.environment))
        into devices
        from push_audience(
          o.room_id, o.actor_id,
          case when o.kind in ('tonight', 'yes') then 'readTonight' else 'notesLeft' end,
          true, true) a
        where a.platform = 'ios'
          and (o.target_id is null or a.person_id = o.target_id)
          and (o.kind <> 'reply' or exists (
            select 1 from exchanges e where e.id = o.ref_id and (
              exists (select 1 from notes n where n.id = e.about and n.author_id = a.person_id)
              or exists (select 1 from highlights h where h.id = e.about and h.author_id = a.person_id)
              or exists (select 1 from exchanges w where w.id = e.about and w.person_id = a.person_id)
              or exists (
                select 1 from exchanges r
                where r.about = e.about and r.kind = 'reply' and r.person_id = a.person_id))));

    elsif o.kind in ('joined', 'asked', 'let_in') then
      -- Somebody in the room who should not be, or somebody waiting at the
      -- door: no switch turns this off. Only the iPhone has the words.
      continue when o.kind = 'joined' and not exists (
        select 1 from memberships where room_id = o.room_id and person_id = o.actor_id);
      continue when o.kind = 'asked' and not exists (
        select 1 from knocks where room_id = o.room_id and person_id = o.actor_id);
      select jsonb_agg(jsonb_build_object(
               'token', a.token, 'platform', a.platform, 'environment', a.environment))
        into devices
        from push_audience(o.room_id, o.actor_id, null, true, true) a
        where a.platform = 'ios'
          and (o.target_id is null or a.person_id = o.target_id)
          and (o.kind <> 'asked' or public.person_may_let_in(o.room_id, a.person_id));
    end if;

    if devices is not null and jsonb_array_length(devices) > 0 then
      messages := messages || jsonb_build_array(message || jsonb_build_object('devices', devices));
    end if;
  end loop;

  return messages;
end;
$$;

revoke execute on function public.push_claim() from public, anon, authenticated;
grant execute on function public.push_claim() to service_role;
