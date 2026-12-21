import test from 'node:test';
import assert from 'node:assert/strict';
import { validateQuestionBatch, referencedImages, parseQuestionInput } from '../src/question-batch.js';
import { parsePdfQuestionPaper } from '../src/pdf-quiz-import.js';
import { secondsRemaining, formatElapsed, serializeAttempt, deserializeAttempt, isAttemptBeforeReset, beginTimedAttempt } from '../src/attempt-state.js';
const validQ = ['Topic', 'A question?', ['A', 'B', 'C', 'D'], 2, 'Shortcut.'];
const batch = (q = validQ) => ({ week: 1, duration_minutes: 35, questions: Array.from({ length: 25 }, () => Array.isArray(q) ? [...q] : q) });

test('accepts a complete 25-question upload and preserves answer keys', () => {
  const result = validateQuestionBatch(batch());
  assert.equal(result.length, 25);
  assert.equal(result[0][3], 2);
});
test('allows adjustable question counts from 1 to 100 and rejects out-of-range counts', () => {
  assert.equal(validateQuestionBatch({week:1,questions:[validQ]}).length,1);
  assert.equal(validateQuestionBatch({week:1,questions:Array.from({length:100},()=>validQ)}).length,100);
  assert.throws(() => validateQuestionBatch({week:1,questions:[]}), /between 1 and 100/);
  assert.throws(() => validateQuestionBatch({week:1,questions:Array.from({length:101},()=>validQ)}), /between 1 and 100/);
  assert.throws(() => validateQuestionBatch(batch(['Topic', 'Q?', ['A', 'B'], 0, 'Why'])), /exactly four/);
});
test('resolves image references and preserves accessible alt text', () => {
  const q = ['Visual pattern', 'Choose the next figure.', ['A', 'B', 'C', 'D'], 1, 'Compare the shaded corners.', 'pattern.png', 'Sequence of four geometric tiles'];
  assert.deepEqual(referencedImages(batch(q)), Array(25).fill('pattern.png'));
  const resolved = validateQuestionBatch(batch(q), { mediaUrls: { 'pattern.png': 'https://demo.supabase.co/storage/v1/object/public/cgpu-quiz-media/pattern.png' } });
  assert.equal(resolved[0][5], 'https://demo.supabase.co/storage/v1/object/public/cgpu-quiz-media/pattern.png');
  assert.equal(resolved[0][6], 'Sequence of four geometric tiles');
  assert.throws(() => validateQuestionBatch(batch(q)), /Upload a matching image/);
});
test('accepts question objects as well as legacy arrays', () => {
  const q = { topic: 'Arithmetic', prompt: 'Two plus two?', options: ['2','3','4','5'], correctIndex: 2, explanation: 'Add the numbers.' };
  assert.deepEqual(validateQuestionBatch(batch(q))[0].slice(0, 5), ['Arithmetic','Two plus two?',['2','3','4','5'],2,'Add the numbers.']);
});
test('parses a spreadsheet-style CSV with quoted commas and a header', () => {
  const row = 'Number system,"What is 1,200 divided by 3?",300,400,500,600,B,"Divide 1200 by 3, giving 400."';
  const text = 'Topic,Question,A,B,C,D,Correct,Explanation\n' + Array.from({length:25},()=>row).join('\n');
  const parsed = parseQuestionInput(text,{week:4,duration:30});
  assert.equal(parsed.week,4); assert.equal(parsed.duration_minutes,30);
  assert.equal(parsed.questions.length,25); assert.equal(parsed.questions[0][3],1);
  assert.equal(parsed.questions[0][1],'What is 1,200 divided by 3?');
});
test('parses Google Sheets tab-separated rows and optional diagram columns', () => {
  const row = ['Visual pattern','Select next shape','Triangle','Square','Circle','Star','D','Look for alternating corners.','puzzle.png','Four tile sequence'].join('\t');
  const parsed = parseQuestionInput('Topic\tQuestion\tA\tB\tC\tD\tCorrect\tExplanation\tImage filename\tImage alt\n'+Array.from({length:25},()=>row).join('\n'),{week:2,duration:35});
  assert.equal(parsed.questions[0][3],3); assert.equal(parsed.questions[0][5],'puzzle.png');
  assert.equal(parsed.questions[0][6],'Four tile sequence');
});

test('auto-fills question text, four choices, answer key, and explanation from a text PDF extraction', () => {
  const source = 'Question 1: Q1. What is two plus two? [ARITHMETIC] (A) 1 (B) 2 (C) 4 (D) 5 Q2. Pick the last letter. [ALPHABET] (A) X (B) Y (C) Z (D) W Submission Confirmation Answer Key & Shortcut Explanations Q. Ans. Brief Shortcut / Explanation Q1 C Add two and two. Q2 C Z is the last letter.';
  const result = parsePdfQuestionPaper(source);
  assert.equal(result.length, 2);
  assert.equal(result[0].question[1], 'What is two plus two?');
  assert.deepEqual(result[0].question[2], ['1','2','4','5']);
  assert.equal(result[0].question[3], 2);
  assert.equal(result[0].question[4], 'Add two and two.');
  assert.equal(result[1].question[3], 2);
});

test('timer starts at the chosen timestamp and resumes from real elapsed time after reload', () => {
  const startedAt = 1_000_000, duration = 35 * 60;
  assert.equal(secondsRemaining(startedAt, duration, startedAt), 2100);
  assert.equal(secondsRemaining(startedAt, duration, startedAt + 5_000), 2095);
  assert.equal(secondsRemaining(startedAt, duration, startedAt + 17 * 60_000), 1080);
  assert.equal(secondsRemaining(startedAt, duration, startedAt + 35 * 60_000), 0);
  assert.equal(formatElapsed(91), '1m 31s');
});

test('timed attempt begins only after required identity details are confirmed', () => {
  assert.throws(() => beginTimedAttempt({name:'',rollNumber:'ECE01',durationMinutes:35,questionCount:25,now:500}), /required before the timer starts/);
  assert.throws(() => beginTimedAttempt({name:'Student',rollNumber:'',durationMinutes:35,questionCount:25,now:500}), /required before the timer starts/);
  const attempt=beginTimedAttempt({name:' Student Name ',rollNumber:' ECE01 ',durationMinutes:35,questionCount:2,now:500});
  assert.equal(attempt.startedAt,500);
  assert.equal(attempt.durationSeconds,2100);
  assert.equal(attempt.fullName,'Student Name');
  assert.equal(attempt.rollNumber,'ECE01');
  assert.deepEqual(attempt.answers,[null,null]);
  const resumed=beginTimedAttempt({name:'Student Name',rollNumber:'ECE01',durationMinutes:35,questionCount:2,existing:{...attempt,answers:[1,null]},now:900});
  assert.equal(resumed.startedAt,500);
  assert.deepEqual(resumed.answers,[1,null]);
});

test('admin performance reset invalidates older saved attempts but preserves attempts started after reset', () => {
  const resetAt = '2026-12-21T10:00:00.000Z';
  assert.equal(isAttemptBeforeReset({startedAt:Date.parse('2026-12-21T09:59:59.000Z')},resetAt),true);
  assert.equal(isAttemptBeforeReset({startedAt:Date.parse('2026-12-21T10:00:01.000Z')},resetAt),false);
  assert.equal(isAttemptBeforeReset({startedAt:123},null),false);
});

test('saved attempt reload preserves selected answers and student fields', () => {
  const attempt = {startedAt:1234,durationSeconds:2100,answers:[2,null,0],fullName:'Test Student',rollNumber:'ECE24',query:'Q2 wording',leaderboardOptIn:true};
  assert.deepEqual(deserializeAttempt(serializeAttempt(attempt)),attempt);
  assert.equal(deserializeAttempt('{bad json'),null);
});
