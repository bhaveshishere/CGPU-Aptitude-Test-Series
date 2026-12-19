# CGPU Aptitude Lab

Weekly, timed placement-aptitude tests for TKMCE ECE students. The Vite frontend uses Supabase Auth and Postgres to store tests, per-user submissions, and administrator feedback.

## Local development

```sh
npm install
npm run dev
```

## Login and access

- Students sign up with email and password and can sign in immediately; email confirmation is disabled in Supabase Auth. **Remember me** keeps a session in local storage; otherwise the session uses session storage.
- The account `bhaxvex11@gmail.com` is assigned the `admin` role by the database auth-user trigger. Create/sign up with that address and confirm it to access the admin console. All other accounts receive the student role.
- Students can read only their own submission history. Admins can review all submissions, add per-attempt feedback, and publish weekly question batches.
- The progress page also generates topic-based practice feedback from a student's missed questions.

## Supabase setup

The connected Supabase project has the schema and row-level security from `supabase/migrations/20261219000000_auth_roles_and_feedback.sql` applied. The migration is retained for reproducibility. The browser uses only the project's public publishable key; never put a service-role key in frontend code.

Email confirmation redirects are currently permitted for `http://localhost:5173/**` and Arena preview hosts (`https://**.e2b.app/**`). When deploying elsewhere, set the Supabase Auth Site URL and add that deployment's exact callback URL under Auth → URL Configuration.

## Weekly uploads

From **Admin console → Publish next week**, upload a JSON file with 25 questions:

```json
{
  "week": 2,
  "duration_minutes": 35,
  "questions": [
    ["Topic", "Question text", ["A", "B", "C", "D"], 0, "Shortcut explanation"]
  ]
}
```

The `correctIndex` is zero-based (0=A … 3=D). Each item in `questions` must have four options and one explanation. The active test is replaced when the admin publishes the batch.
