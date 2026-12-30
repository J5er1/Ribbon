-- The photographs a build is given (I48). They are licensed stock, which the
-- public repository may not hold, so they wait in a private bucket and a
-- build asks for them with a key only it has. What is kept here is the key's
-- hash. Nobody signed in to the app can see them, and nobody can write.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('build-photos', 'build-photos', false, 5242880, array['image/jpeg'])
on conflict (id) do nothing;

create policy build_photos_read on storage.objects for select to anon
  using (
    bucket_id = 'build-photos'
    and encode(sha256(convert_to(coalesce(
          (nullif(current_setting('request.headers', true), '')::json ->> 'x-build-key'), ''), 'UTF8')), 'hex')
        = '11d3cea6f66842ccc1eec4ce1c4b67f01898d405044c982b0bc8125c337bec29'
  );
