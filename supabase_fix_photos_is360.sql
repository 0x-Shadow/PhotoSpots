-- ===========================================================================
-- PhotoSpot — one-shot fix for the publish error:
--   PostgrestException (PGRST204) Could not find the 'is360' column of
--   'photos' in the schema cache
-- ===========================================================================
-- Why it happens: `create table if not exists photos (...)` does nothing on a
-- project whose `photos` table already exists, so the column added later for
-- the 360° viewer was never created there.
--
-- Run this file in the Supabase SQL Editor (it is idempotent — running it
-- twice is harmless), then try publishing again. No app update is needed:
-- the app also retries without the column if the server still cannot see it.
-- ===========================================================================

alter table public.photos
  add column if not exists is360 boolean not null default false;

-- Clients may only supply content columns; is360 is one of them.
grant insert (spot_id, uploader, image_url, caption, taken_at, is360)
  on public.photos to authenticated;
grant select (is360) on public.photos to anon, authenticated;

-- Ask PostgREST to reload its schema cache so the new column is visible
-- immediately instead of on the next automatic refresh.
notify pgrst, 'reload schema';
