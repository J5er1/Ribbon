-- Migration: 20260926050000_ribbon_cards_insert_policy.sql
--
-- Applied for the same shape of fault that 20260923030000 fixed for rooms
-- and ribbons: a table that took writes from day one but never had the INSERT
-- policy to let them through. Cards were created server-side by triggers in
-- the old design; when the phone started pushing them directly
-- (RemoteSync.push(card:)), the missing policy refused every one.
--
-- 1. cards_insert: a member of the room may create a card for the room's
--    reading. Cards have no author_id — they belong to the reading, not to a
--    person — so the membership check is the only gate. The room must not be
--    paused (the same rule notes and highlights already enforce).
-- 2. positions_upsert: tighten the existing INSERT policy to also require
--    room membership, matching the SELECT policy's rule and defending against
--    a position written for a reading you are not part of.

-- 1. The missing INSERT policy on cards.
create policy cards_insert on public.cards for insert
  with check (
    public.is_member(public.reading_room(reading_id))
    and not public.room_is_paused(public.reading_room(reading_id))
  );

-- 2. Tighten positions INSERT to also require room membership.
drop policy if exists positions_upsert on public.positions;
create policy positions_upsert on public.positions for insert
  with check (
    person_id = (select public.current_user_id())
    and public.is_member(public.reading_room(reading_id))
  );
