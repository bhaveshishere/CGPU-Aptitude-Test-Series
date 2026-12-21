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
    const kind = ['daily', 'new_quiz', 'broadcast', 'retake_request'].includes(payload.kind) ? payload.kind : null;
    if (!kind) return json(400, { error: 'Unknown notification kind' });
    if (isCron && !['daily', 'new_quiz'].includes(kind)) return json(403, { error: 'This notification kind is not available to scheduled jobs' });

    let user: { id: string } | null = null;
    let isAdmin = false;
    if (!isCron) {
      const authorization = request.headers.get('Authorization') || '';
      const token = authorization.toLowerCase().startsWith('bearer ') ? authorization.slice(7).trim() : authorization.trim();
      if (!token) return json(401, { error: 'Sign in required' });
      const userClient = createClient(url, anon, { auth: { persistSession: false } });
      const { data: { user: authenticatedUser }, error: authError } = await userClient.auth.getUser(token);
      if (authError || !authenticatedUser) return json(401, { error: 'Invalid session' });
      user = authenticatedUser;
      const { data: profile, error: profileError } = await admin.from('cgpu_profiles').select('role').eq('user_id', user.id).maybeSingle();
      if (profileError) throw profileError;
      isAdmin = profile?.role === 'admin';
    }

    let requestWeek: number | null = null;
    if (kind === 'retake_request') {
      if (!user) return json(401, { error: 'Sign in required' });
      const { data: ownedRequest, error: requestError } = await admin.from('cgpu_test_access_requests')
        .select('id,test_id').eq('id', payload.request_id).eq('user_id', user.id).eq('state', 'pending')
        .is('notification_sent_at', null).maybeSingle();
      if (requestError) throw requestError;
      if (!ownedRequest) return json(409, { error: 'This pending request was not found or was already notified' });
      const { data: claimed, error: claimError } = await admin.from('cgpu_test_access_requests')
        .update({ notification_sent_at: new Date().toISOString() }).eq('id', ownedRequest.id)
        .eq('state', 'pending').is('notification_sent_at', null).select('id').maybeSingle();
      if (claimError) throw claimError;
      if (!claimed) return json(409, { error: 'This request has already triggered an alert' });
      const { data: quiz, error: quizError } = await admin.from('cgpu_tests').select('week').eq('id', ownedRequest.test_id).maybeSingle();
      if (quizError) throw quizError;
      requestWeek = quiz?.week ?? null;
    } else if (!isCron && !isAdmin) {
      return json(403, { error: 'Administrator access required' });
    }

    let title: string;
    let body: string;
    if (kind === 'daily') {
      title = 'Your CGPU daily spark';
      const daily = [
        'Small progress every day adds up. Take one focused step today.',
        'Surprise question: If a number is increased by 20% and then decreased by 20%, is it back to its original value? Think it through in the app.',
        'A calm mind spots patterns faster. Give yourself five focused minutes today.',
        'Quick challenge: what is the next prime number after 29? Open the app for today’s practice.',
        'You do not need to be perfect today; just a little more consistent than yesterday.'
      ];
      body = daily[Math.floor(Date.now() / 86400000) % daily.length];
    } else if (kind === 'broadcast') {
      title = typeof payload.title === 'string' ? payload.title.trim().slice(0, 60) : '';
      body = typeof payload.body === 'string' ? payload.body.trim().slice(0, 240) : '';
      if (!title || !body) return json(400, { error: 'A title and message are required' });
    } else if (kind === 'retake_request') {
      title = 'CGPU retake request';
      body = `A student requested permission to retake Week ${requestWeek ?? 'quiz'}. Open Admin → Retakes to review.`;
    } else {
      title = 'A new CGPU quiz is ready';
      body = 'Your new weekly quiz is published. Tap to start when you are ready.';
    }

    const today = new Date().toISOString().slice(0, 10);
    let subscriptions: Array<{ id: string; subscription: unknown }> | null = null;
    let subscriptionError: { message: string } | null = null;
    if (kind === 'retake_request') {
      const { data: admins, error: adminsError } = await admin.from('cgpu_profiles').select('user_id').eq('role', 'admin');
      if (adminsError) throw adminsError;
      const adminIds = (admins || []).map(profile => profile.user_id);
      if (!adminIds.length) return json(200, { sent: 0, kind, date: today });
      ({ data: subscriptions, error: subscriptionError } = await admin.from('cgpu_push_subscriptions')
        .select('id,subscription').in('user_id', adminIds).eq('notify_retakes', true));
    } else {
      const preference = kind === 'daily' ? 'notify_daily' : kind === 'new_quiz' ? 'notify_new_quiz' : 'notify_broadcast';
      ({ data: subscriptions, error: subscriptionError } = await admin.from('cgpu_push_subscriptions')
        .select('id,subscription').eq(preference, true));
    }
    if (subscriptionError) throw subscriptionError;

    let sent = 0;
    let failed = 0;
    for (const row of subscriptions || []) {
      try {
        await webpush.sendNotification(row.subscription, JSON.stringify({ title, body, url: '/' }), { TTL: 60 * 60 * 24 });
        sent++;
      } catch (err) {
        failed++;
        const status = (err as { statusCode?: number }).statusCode;
        if (status === 404 || status === 410) await admin.from('cgpu_push_subscriptions').delete().eq('id', row.id);
        else console.error('Push delivery error', status, err);
      }
    }
    return json(200, { sent, failed, kind, date: today });
  } catch (error) {
    console.error('Push dispatch failed', error);
    return json(500, { error: 'Notification dispatch failed' });
  }
});
