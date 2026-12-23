# CGPU Aptitude Lab

Weekly, timed placement-aptitude tests for TKMCE ECE students. The Vite frontend uses Supabase Auth and Postgres for quiz publishing, private student results, feedback and opt-in weekly rankings.

## Local development

```sh
npm install
npm run dev
```

## Login and access

- Students create an account and sign in immediately; email confirmation is disabled in Supabase Auth. **Remember me** keeps a session in local storage; otherwise the session uses session storage.
- The account `bhaxvex11@gmail.com` is assigned the `admin` role by the database auth-user trigger. The existing verified account is the administrator. All other accounts receive the student role.
- Students can read only their own submission history. Admins can review all submissions, add per-attempt feedback, publish weekly question batches, and clear a student's full performance history from **Student performance resets**. A reset permanently deletes their submissions and feedback, refreshes any affected published ranklists, and invalidates their saved local attempt at next sign-in.
- The progress page generates topic-based practice feedback from missed questions.
- Students can explicitly opt in to display a masked name and score on the public weekly ranklist. The admin publishes the final weekly standings from **Admin console → Finalize & publish**; names and scores are not public until then.

## Supabase setup

The connected Supabase project has the migrations in `supabase/migrations/` applied. The browser uses only the project's public publishable key; never put a service-role key in frontend code.

The frontend talks to Supabase over its HTTPS Auth/PostgREST APIs via `supabase-js`; it does not open PostgreSQL sockets. Supabase manages the database connection pool behind those APIs, so the browser must not use a direct database or pooler connection string. If a future server-side worker needs direct PostgreSQL access, use Supabase's transaction pooler for short-lived/serverless work and keep its credentials in server-only secrets. Keep frontend selects projected to the columns needed by the view (the Admin overview avoids selecting whole submission and retake-request rows).

Arena preview and local Auth redirects are allowed. When deploying elsewhere, set the Supabase Auth Site URL and add that deployment's exact callback URL under Auth → URL Configuration.

## Weekly quiz authoring

From **Admin console → Build & publish a weekly quiz**, set the week, time limit, and question count (1–100). Upload a text-based PDF to automatically fill matching numbered questions, A–D choices, answer keys, and explanations; review and edit the populated fields before publishing. Scanned PDFs are not OCR'd. Each question can also be authored manually and can include an optional image plus accessible description. Images are uploaded to the quiz media bucket (PNG/JPEG/WebP/GIF, up to 5 MB each). JSON/CSV quiz-file upload is not part of this workflow.

Publishing validates the chosen number of questions and activates the batch for students; the configured time limit is used by the timed test.

The active test is fetched from Supabase in newest-first order. The Admin uploader reports loading/publishing errors instead of silently showing a fallback test. The test media bucket accepts admin uploads only; public reads are limited to the images referenced in quiz questions.

## Phone notifications

Students can open **Notifications** and opt in per device to new-quiz alerts, daily motivation/surprise prompts, or both. Push delivery is handled by the `cgpu-push` Supabase Edge Function and the `cgpu_push_subscriptions` RLS-protected table. The function uses `CGPU_VAPID_PUBLIC_KEY` and `CGPU_VAPID_PRIVATE_KEY`; the browser's public VAPID key is in `src/main.js`. The private key and `CGPU_PUSH_CRON_SECRET` are stored only in Supabase secrets/Vault. Never put the private VAPID key or cron token in the app bundle.

Publishing a quiz asks the Edge Function to notify opted-in devices. A daily dispatch is scheduled for 09:00 Asia/Kolkata using `pg_cron` and `pg_net`; the live job is recorded in `supabase/notifications_schedule.sql`. Daily prompts rotate through a small built-in set. Notification delivery requires HTTPS, browser support, explicit permission, and (on iPhone/iPad) adding the app to the Home Screen. Devices may delay delivery or suppress notifications based on OS settings.
