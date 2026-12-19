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

## Weekly uploads

From **Admin console → Publish next week**, use the blank CSV sheet template, fill it in Excel/Google Sheets, save as CSV, and upload; you can also paste CSV/TSV directly. JSON file upload/paste remains supported. The ready-to-upload first batch is `public/week-1-aptitude-test.json`.

```json
{
  "week": 2,
  "duration_minutes": 35,
  "questions": [
    ["Topic", "Question text", ["A", "B", "C", "D"], 0, "Shortcut explanation"]
  ]
}
```

The correct answer index is zero-based (0=A … 3=D). Each question needs four options and an explanation. You can also paste JSON directly in the admin console. For image/pattern questions, add the image filename as the 6th array field and alt text as the 7th, then select matching PNG/JPEG/WebP/GIF files (up to 5 MB each); the admin uploader stores them in the public quiz-media bucket and converts them to URLs. HTTPS image URLs also work. Publishing is validated and atomic, and the newly active quiz opens immediately; historical attempts remain private to their student and the admin.

The active test is fetched from Supabase in newest-first order. The Admin uploader reports loading/publishing errors instead of silently showing a fallback test. The test media bucket accepts admin uploads only; public reads are limited to the images referenced in quiz questions.
