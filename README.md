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
- Students can read only their own submission history. Admins can review all submissions, add per-attempt feedback, and publish weekly question batches.
- The progress page generates topic-based practice feedback from missed questions.
- Students can explicitly opt in to display a masked name and score on the public weekly ranklist. The admin publishes the final weekly standings from **Admin console → Finalize & publish**; names and scores are not public until then.

## Supabase setup

The connected Supabase project has the migrations in `supabase/migrations/` applied. The browser uses only the project's public publishable key; never put a service-role key in frontend code.

Arena preview and local Auth redirects are allowed. When deploying elsewhere, set the Supabase Auth Site URL and add that deployment's exact callback URL under Auth → URL Configuration.

## Weekly quiz authoring

From **Admin console → Build & publish a weekly quiz**, set the week and duration, then fill the 25 expandable question cards. Each card has a topic, question, four options, correct answer, explanation, and optional image plus accessible description. A text-based PDF can be selected as a local reference; its extractable text appears for copying into question fields. Scanned PDFs are not OCR'd. Images are uploaded to the quiz media bucket (PNG/JPEG/WebP/GIF, up to 5 MB each). JSON/CSV quiz-file upload is not part of this workflow.

Publishing validates all 25 questions and activates the batch for students; the configured duration is used by the timed test.

The active test is fetched from Supabase in newest-first order. The Admin uploader reports loading/publishing errors instead of silently showing a fallback test. The test media bucket accepts admin uploads only; public reads are limited to the images referenced in quiz questions.
