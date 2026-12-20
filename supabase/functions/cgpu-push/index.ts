import webpush from 'npm:web-push@3.6.7';
import { createClient } from 'npm:@supabase/supabase-js@2.57.0';

const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type, x-cron-secret', 'Access-Control-Allow-Methods': 'POST, OPTIONS', 'Content-Type': 'application/json' };
const json = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: cors });
const url = Deno.env.get('SUPABASE_URL')!;
const anon = Deno.env.get('SUPABASE_ANON_KEY')!;
const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const cronSecret = Deno.env.get('CGPU_PUSH_CRON_SECRET') || '';
const vapidPublic = Deno.env.get('CGPU_VAPID_PUBLIC_KEY') || '';
const vapidPrivate = Deno.env.get('CGPU_VAPID_PRIVATE_KEY') || '';
webpush.setVapidDetails('mailto:cgpu@tkmce.ac.in', vapidPublic, vapidPrivate);

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (request.method !== 'POST') return json(405, { error: 'POST required' });
  const admin = createClient(url, serviceKey, { auth: { persistSession: false } });
  try {
    const payload = await request.json();
    const isCron = Boolean(cronSecret) && request.headers.get('x-cron-secret') === cronSecret;
    if (!isCron) {
      const token = (request.headers.get('Authorization') || '').replace(/^Bearer\s+/i, '');
      if (!token) return json(401, { error: 'Sign in required' });
      const userClient = createClient(url, anon, { auth: { persistSession: false } });
      const { data: { user }, error: authError } = await userClient.auth.getUser(token);
      if (authError || !user) return json(401, { error: 'Invalid session' });
      const { data: profile } = await admin.from('cgpu_profiles').select('role').eq('user_id', user.id).maybeSingle();
      if (profile?.role !== 'admin') return json(403, { error: 'Administrator access required' });
    }
    const kind = payload.kind === 'daily' ? 'daily' : payload.kind === 'new_quiz' ? 'new_quiz' : null;
    if (!kind) return json(400, { error: 'Unknown notification kind' });
    const title = kind === 'daily' ? 'Your CGPU daily spark' : 'A new CGPU quiz is ready';
    const today = new Date().toISOString().slice(0, 10);
    const daily = [
      'Small progress every day adds up. Take one focused step today.',
      'Surprise question: If a number is increased by 20% and then decreased by 20%, is it back to its original value? Think it through in the app.',
      'A calm mind spots patterns faster. Give yourself five focused minutes today.',
      'Quick challenge: what is the next prime number after 29? Open the app for today’s practice.',
      'You do not need to be perfect today; just a little more consistent than yesterday.'
    ];
    const body = kind === 'daily' ? daily[Math.floor(Date.now() / 86400000) % daily.length] : 'Your new weekly quiz is published. Tap to start when you are ready.';
    const { data: subscriptions, error } = await admin.from('cgpu_push_subscriptions').select('id,subscription').eq(kind === 'daily' ? 'notify_daily' : 'notify_new_quiz', true);
    if (error) throw error;
    let sent = 0;
    for (const row of subscriptions || []) {
      try {
        await webpush.sendNotification(row.subscription, JSON.stringify({ title, body, url: '/' }), { TTL: 60 * 60 * 24 });
        sent++;
      } catch (err) {
        const status = (err as { statusCode?: number }).statusCode;
        if (status === 404 || status === 410) await admin.from('cgpu_push_subscriptions').delete().eq('id', row.id);
        else console.error('Push delivery error', status, err);
      }
    }
    return json(200, { sent, kind, date: today });
  } catch (error) {
    console.error('Push dispatch failed', error);
    return json(500, { error: 'Notification dispatch failed' });
  }
});
