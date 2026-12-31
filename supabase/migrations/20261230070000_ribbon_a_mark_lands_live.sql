-- A mark lands live (A76).
--
-- Until now the phone that made a mark told the room about it itself, over
-- its own socket, once the row was written. If that socket was down, or was
-- dead and had not noticed, nobody else heard. The database says it now: the
-- row being written is what sends the news.
--
-- What is sent names the row and never says what is in it. The other phones
-- ask for it over the Data API, so who may read a note is still decided in
-- one place (`notes_select`, `highlights_select`), and nothing anybody wrote
-- is kept in `realtime.messages`, which holds each broadcast for days.
--
-- It goes out on the room's private channel, which only members can join
-- (20260914120000_ribbon_realtime_room_channel). A build that does not know
-- `row_changed` ignores it.

create or replace function public.tell_the_room()
returns trigger
language plpgsql security definer
set search_path = public
as $$
declare
  changed record;
  room uuid;
begin
  if tg_op = 'DELETE' then changed := old; else changed := new; end if;
  -- Null when the reading itself has gone and is taking its rows with it:
  -- there is no page left for them to leave.
  room := reading_room(changed.reading_id);
  if room is null then
    return null;
  end if;
  perform realtime.send(
    jsonb_build_object('table', tg_table_name, 'op', tg_op, 'row', changed.id),
    'row_changed', 'room:' || room::text, true);
  return null;
exception when others then
  -- The news is never worth the note. A project without Realtime, or with
  -- it down, still keeps what was written.
  raise warning 'tell_the_room: %', sqlerrm;
  return null;
end;
$$;

revoke execute on function public.tell_the_room() from public, anon, authenticated;

drop trigger if exists tell_the_room on public.highlights;
create trigger tell_the_room
  after insert or delete on public.highlights
  for each row execute function public.tell_the_room();

drop trigger if exists tell_the_room on public.notes;
create trigger tell_the_room
  after insert or delete on public.notes
  for each row execute function public.tell_the_room();

-- A phone sends its notes again now and then, unchanged. That is not news.
drop trigger if exists tell_the_room_again on public.notes;
create trigger tell_the_room_again
  after update on public.notes
  for each row when (old.* is distinct from new.*)
  execute function public.tell_the_room();
