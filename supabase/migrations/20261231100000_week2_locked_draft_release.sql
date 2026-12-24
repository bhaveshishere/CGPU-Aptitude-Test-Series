-- Store unpublished quiz batches in an admin-only table. Students cannot read drafts.
create table if not exists public.cgpu_quiz_drafts (
  id uuid primary key default gen_random_uuid(),
  week integer not null unique check (week > 0),
  title text not null,
  duration_minutes integer not null check (duration_minutes between 1 and 240),
  questions jsonb not null check (jsonb_typeof(questions)='array' and jsonb_array_length(questions) between 1 and 100),
  source_filename text,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users(id) on delete set null
);

alter table public.cgpu_quiz_drafts enable row level security;
revoke all on public.cgpu_quiz_drafts from anon, public;
grant select, insert, update, delete on public.cgpu_quiz_drafts to authenticated;
drop policy if exists cgpu_quiz_drafts_admin_only on public.cgpu_quiz_drafts;
create policy cgpu_quiz_drafts_admin_only on public.cgpu_quiz_drafts
  for all to authenticated
  using (public.cgpu_is_admin())
  with check (public.cgpu_is_admin());

create or replace function public.cgpu_release_quiz_draft(p_draft_id uuid)
returns uuid
language plpgsql
security definer
set search_path=public
as $$
declare
  draft public.cgpu_quiz_drafts%rowtype;
  released_test_id uuid;
begin
  if not public.cgpu_is_admin() then
    raise exception 'Only a CGPU administrator can release a quiz draft';
  end if;
  select * into draft
    from public.cgpu_quiz_drafts
    where id=p_draft_id
    for update;
  if not found then
    raise exception 'Quiz draft not found or already released';
  end if;

  released_test_id := public.cgpu_publish_test(
    draft.week,
    draft.duration_minutes,
    draft.title,
    draft.questions
  );
  delete from public.cgpu_quiz_drafts where id=draft.id;
  return released_test_id;
end;
$$;
revoke all on function public.cgpu_release_quiz_draft(uuid) from public, anon;
grant execute on function public.cgpu_release_quiz_draft(uuid) to authenticated;

-- Seed the Week 2 paper as an admin-only draft. Its answer key and content remain
-- outside cgpu_tests until an admin explicitly presses Release to students.
do $$
begin
  if exists (select 1 from public.cgpu_tests where week=2) then
    raise exception 'Week 2 already exists in cgpu_tests; refusing to seed a duplicate draft';
  end if;
end;
$$;

insert into public.cgpu_quiz_drafts(week,title,duration_minutes,questions,source_filename)
values (
  2,
  'Weekly CGPU Aptitude Test – Week 2',
  35,
  $week2$[
    ["Decimal fractions","If 0.125 × 0.064 is evaluated, the result is:",["0.0008","0.008","0.08","0.8"],1,"0.125 = 1/8 and 0.064 = 8/125. Their product is 1/125 = 0.008."],
    ["Square roots","The square root of 0.000729 is:",["0.27","0.027","0.0027","2.7"],1,"0.000729 = 729/1,000,000; its square root is 27/1000 = 0.027."],
    ["Cube roots","The cube root of 0.000216 is:",["0.006","0.06","0.6","6"],1,"0.06³ = 0.000216."],
    ["Surds","Simplify: √50 + √8 − √18.",["2√2","3√2","4√2","5√2"],2,"√50 = 5√2, √8 = 2√2 and √18 = 3√2. Hence the result is 4√2."],
    ["Indices","Evaluate: (3⁴ × 3⁻²) ÷ 3.",["1","3","9","27"],1,"Using index laws: 3⁴ × 3⁻² ÷ 3¹ = 3^(4−2−1) = 3."],
    ["Problems on numbers","A two-digit number has digits whose sum is 11. When the digits are reversed, the new number is 27 greater than the original. Find the original number.",["38","47","56","65"],1,"Let tens digit be x and units digit y. x+y=11 and 9(y−x)=27, so y−x=3. Solving gives x=4, y=7; the number is 47."],
    ["Decimal fractions","The value of 3.6 ÷ 0.045 is:",["8","40","80","800"],2,"Multiply numerator and denominator by 1000: 3600 ÷ 45 = 80."],
    ["Logarithms","If log₁₀ 1000 = x, then x is:",["2","3","10","100"],1,"Since 10³ = 1000, log₁₀ 1000 = 3."],
    ["Partnership","A and B invest ₹5,000 for 12 months and ₹8,000 for 9 months respectively. If the total profit is ₹22,000, what is B’s share?",["₹10,000","₹11,000","₹12,000","₹13,000"],2,"Profit ratio = 5000×12 : 8000×9 = 60000:72000 = 5:6. B’s share = 6/11 × 22,000 = ₹12,000."],
    ["Chain rule","12 workers working 6 hours a day complete a job in 8 days. How many hours per day must 8 workers work to complete the same job in 9 days?",["6","7","8","9"],2,"Work is proportional to workers × days × hours. Required hours = (12×6×8)/(8×9) = 8."],
    ["Logarithms","Evaluate: log₂ 32 + log₃ (1/27).",["−2","0","2","8"],2,"log₂32 = 5 and log₃(1/27) = −3. Their sum is 2."],
    ["Calendar","If 1 January of a non-leap year is a Monday, what day of the week is 31 December of that year?",["Sunday","Monday","Tuesday","Wednesday"],1,"There are 364 days between 1 January and 31 December in a non-leap year. 364 is exactly 52 weeks, so the day is Monday."],
    ["Data interpretation – tabulation","A shop records the following monthly sales: January ₹24,000; February ₹30,000; March ₹27,000; April ₹39,000. What is the average monthly sale?",["₹28,000","₹29,000","₹30,000","₹31,000"],2,"Total = 24,000+30,000+27,000+39,000 = ₹1,20,000. Average = 1,20,000/4 = ₹30,000."],
    ["Square roots","What is the smallest number by which 432 must be multiplied to make it a perfect square?",["2","3","6","12"],1,"432 = 2⁴ × 3³. One more factor of 3 makes all prime exponents even; 432×3 = 1296 = 36²."],
    ["Surds","Rationalise the denominator: 1/(√5 − √3).",["(√5 − √3)/2","(√5 + √3)/2","√5 + √3","2/(√5 + √3)"],1,"Multiply numerator and denominator by √5+√3. The denominator becomes 5−3=2."],
    ["Logarithms","If log₁₀ x + log₁₀(x−9) = 1, where x > 9, find x.",["9","10","11","19"],1,"Combine logs: log₁₀[x(x−9)] = 1, so x²−9x=10. Thus (x−10)(x+1)=0; x>9 gives x=10."],
    ["Partnership","A and B start a business with ₹4,000 and ₹6,000. A invests for 12 months while B joins after 4 months. If the profit is ₹9,600, what is B’s share?",["₹4,800","₹5,000","₹5,400","₹6,000"],0,"Capital-time ratio = 4000×12 : 6000×8 = 48000:48000 = 1:1. Each receives ₹4,800."],
    ["Chain rule","15 machines working 8 hours per day produce 1,200 components in a day. At the same rate, how many components will 10 machines produce in 6 hours?",["500","550","600","650"],2,"Output is proportional to machine-hours. 1200×(10×6)/(15×8) = 600."],
    ["Data interpretation","A company’s quarterly output increased from 800 units in Q1 to 1,040 units in Q2. What was the percentage increase?",["20%","25%","30%","35%"],2,"Increase = 240. Percentage increase = (240/800)×100 = 30%."],
    ["Square roots and cube roots","Evaluate: √2025 + ∛3375.",["55","60","65","70"],1,"√2025 = 45 and ∛3375 = 15. Total = 60."],
    ["Logarithms","If log₂(x−1) + log₂(x+1) = 3, where x > 1, find x.",["2","3","4","5"],1,"Combine logs: log₂[(x−1)(x+1)] = 3. Thus x²−1=8, x²=9 and x=3 since x>1."],
    ["Partnership","A, B and C invest ₹12,000 for 8 months, ₹16,000 for 6 months and ₹20,000 for 4 months respectively. If the total profit is ₹34,000, what is C’s share?",["₹8,000","₹9,000","₹10,000","₹12,000"],2,"Capital-time products are 96,000 : 96,000 : 80,000 = 6:6:5. C’s share = 5/17 × 34,000 = ₹10,000."],
    ["Calendar","If 1 January of a non-leap year is a Thursday, what day is 1 March of the same year?",["Friday","Saturday","Sunday","Monday"],2,"January has 31 days (3 odd days) and February has 28 days (0 odd days). 1 March is 3 days after Thursday: Sunday."],
    ["Data interpretation – tabulation","A store sold 120 units in January, 150 in February, 180 in April and 198 in May. What is the ratio of total units sold in April and May to the total sold in January and February?",["5:4","6:5","7:5","8:5"],2,"April + May = 180+198 = 378; January + February = 120+150 = 270. Ratio = 378:270 = 7:5."],
    ["Chain rule","A group of 18 workers can complete a project in 20 days, working 7 hours per day. After 5 days, 6 workers leave. How many additional days will the remaining workers need to finish the work, if they continue at 7 hours per day?",["18 days","20 days","22.5 days","25 days"],2,"Total work = 18×20×7 = 2520 worker-hours. Done in 5 days = 18×5×7 = 630. Remaining = 1890. With 12 workers at 7 h/day, days = 1890/(12×7)=22.5."]
  ]$week2$::jsonb,
  'Week_2 .pdf'
)
on conflict (week) do nothing;

-- Keep the seeded draft's API surface private to admins; no student-facing release path
-- can read its questions until the admin-only RPC publishes it into cgpu_tests.
