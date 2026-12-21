-- Optional self-reported confidence for each answer; existing score and answer arrays remain unchanged.
alter table public.cgpu_submissions
  add column if not exists confidence_tags jsonb not null default '[]'::jsonb;
