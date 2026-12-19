import test from 'node:test';
import assert from 'node:assert/strict';
import { validateQuestionBatch, referencedImages, parseQuestionInput } from '../src/question-batch.js';
const validQ = ['Topic', 'A question?', ['A', 'B', 'C', 'D'], 2, 'Shortcut.'];
const batch = (q = validQ) => ({ week: 1, duration_minutes: 35, questions: Array.from({ length: 25 }, () => Array.isArray(q) ? [...q] : q) });

test('accepts a complete 25-question upload and preserves answer keys', () => {
  const result = validateQuestionBatch(batch());
  assert.equal(result.length, 25);
  assert.equal(result[0][3], 2);
});
test('rejects invalid counts and malformed options before upload', () => {
  assert.throws(() => validateQuestionBatch({ week: 1, questions: [validQ] }), /exactly 25/);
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
