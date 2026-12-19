import test from 'node:test';
import assert from 'node:assert/strict';
import { validateQuestionBatch, referencedImages } from '../src/question-batch.js';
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
