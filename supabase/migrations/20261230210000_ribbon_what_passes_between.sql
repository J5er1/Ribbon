-- What passes between people over the page (docs/deviations.md A77).
--
-- "Me too" on somebody's mark, a reply under a note, a word of the Hebrew
-- given, something to pray for, "shall we read tonight". One table for all
-- of it, because each is the same thing: one person, saying something,
-- about something, once. Nobody edits anybody's row, their own included: a
-- change of mind is a row taken back, or another row.
--
-- The room reads all of it. Nothing here says who has not answered, and the
-- app does not either.
--
-- Everything is new except push_claim, which is the one in
-- 20260924010000_ribbon_push with a branch added. An app from before this
-- neither reads the table nor is sent anything about it.

create table if not exists public.exchanges (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms (id) on delete cascade,
  -- The book it was said over, and gone when that ember is taken off the
  -- shelf. Null for a prayer or an evening, which are the room's.
  reading_id uuid references public.readings (id) on delete cascade,
  kind text not null check (kind in (
    'me_too', 'talk_later', 'talked', 'reply', 'word',
    'prayer', 'prayed', 'tonight', 'yes', 'not_tonight')),
  -- The mark, note, prayer or evening it is about. Four tables, so no
  -- foreign key: what it is about being taken back takes it too, below.
  about uuid,
  person_id uuid not null references public.profiles (id) on delete cascade,
  to_id uuid references public.profiles (id) on delete set null,
  book_id text,
  chapter int,
  verse int,
  body text,
  word jsonb,
  at timestamptz,
  created_at timestamptz not null default now(),
  constraint exchanges_say_a_little check (
    body is null or char_length(btrim(body)) between 1 and 500),
  constraint exchanges_word_is_small check (
    word is null or (jsonb_typeof(word) = 'object' and pg_column_size(word) <= 4096)),
  -- Each kind has what it needs.
  constraint exchanges_are_whole check (case kind
    when 'reply' then about is not null and body is not null
    when 'word' then word is not null and book_id is not null and chapter is not null and verse is not null
    when 'prayer' then body is not null
    when 'tonight' then at is not null
    else about is not null end)
);

create index if not exists exchanges_room on public.exchanges (room_id, created_at);
create index if not exists exchanges_about on public.exchanges (about) where about is not null;
create index if not exists exchanges_reading on public.exchanges (reading_id) where reading_id is not null;
create index if not exists exchanges_person on public.exchanges (person_id);
create index if not exists exchanges_to on public.exchanges (to_id) where to_id is not null;

alter table public.exchanges enable row level security;

create policy exchanges_select on public.exchanges for select
  using (public.is_member(room_id));

create policy exchanges_insert on public.exchanges for insert
  with check (
    person_id = (select public.current_user_id())
    and public.is_member(room_id)
    and not public.room_is_paused(room_id)
    and (reading_id is null or public.reading_room(reading_id) = room_id)
    and (to_id is null or exists (
      select 1 from public.memberships m
      where m.room_id = exchanges.room_id and m.person_id = exchanges.to_id))
  );

create policy exchanges_delete on public.exchanges for delete
  using (person_id = (select public.current_user_id()));

revoke all on public.exchanges from anon;
revoke update, truncate, references, trigger on public.exchanges from authenticated;
grant select, insert, delete on public.exchanges to authenticated;

-- What is taken back takes with it whatever was said about it.
create or replace function public.exchanges_go_with_it()
returns trigger
language plpgsql security definer
set search_path = public
as $$
begin
  delete from exchanges where about = old.id;
  return null;
end;
$$;

revoke execute on function public.exchanges_go_with_it() from public, anon, authenticated;

create or replace trigger exchanges_go_with_it after delete on public.notes
  for each row execute function public.exchanges_go_with_it();
create or replace trigger exchanges_go_with_it after delete on public.highlights
  for each row execute function public.exchanges_go_with_it();
create or replace trigger exchanges_go_with_it after delete on public.exchanges
  for each row execute function public.exchanges_go_with_it();

-- ------------------------------------------------------- telling a phone

alter table public.push_outbox drop constraint if exists push_outbox_kind_check;
alter table public.push_outbox add constraint push_outbox_kind_check
  check (kind in ('note', 'cards', 'finished', 'reading', 'left', 'thinking',
                  'reply', 'word', 'prayer', 'tonight', 'yes'));

create or replace function public.push_exchange()
returns trigger
language plpgsql security definer
set search_path = public
as $$
declare
  asker uuid;
begin
  if new.kind = 'yes' then
    -- Said to whoever asked, and to nobody else.
    select person_id into asker from exchanges where id = new.about and kind = 'tonight';
    if asker is null or asker = new.person_id then return null; end if;
  elsif new.kind = 'word' then
    -- Kept for themselves is nobody's news; given is.
    if new.to_id is null and new.body is null then return null; end if;
    asker := new.to_id;
  elsif new.kind not in ('reply', 'prayer', 'tonight') then
    return null;
  end if;
  insert into push_outbox (kind, room_id, reading_id, ref_id, actor_id, target_id)
  values (new.kind, new.room_id, new.reading_id, new.id, new.person_id, asker);
  return null;
end;
$$;

revoke execute on function public.push_exchange() from public, anon, authenticated;

create or replace trigger push_exchange after insert on public.exchanges
  for each row execute function public.push_exchange();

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
