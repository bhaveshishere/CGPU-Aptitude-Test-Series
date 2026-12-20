-- Operational record for the live Supabase schedule. The secret itself is stored in Vault.
-- Daily push runs at 03:30 UTC (09:00 Asia/Kolkata). Requires pg_cron, pg_net,
-- the `cgpu_push_cron_secret` entry in Vault, and the cgpu-push Edge Function.
select cron.schedule(
  'cgpu-daily-push',
  '30 3 * * *',
  $job$
    select net.http_post(
      url := 'https://gsgrnnmciibkmjltajwq.supabase.co/functions/v1/cgpu-push',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-cron-secret', (select decrypted_secret from vault.decrypted_secrets where name='cgpu_push_cron_secret')
      ),
      body := '{"kind":"daily"}'::jsonb
    );
  $job$
);
