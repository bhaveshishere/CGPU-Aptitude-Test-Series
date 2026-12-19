export function questionRows(batch) {
  if (!batch || !Array.isArray(batch.questions)) throw new Error('Question batch must contain a questions array.');
  return batch.questions.map((raw, index) => {
    const q = Array.isArray(raw)
      ? { topic: raw[0], prompt: raw[1], options: raw[2], answerIndex: raw[3], explanation: raw[4], image: raw[5] || '', imageAlt: raw[6] || '' }
      : raw;
    if (!q || typeof q !== 'object') throw new Error(`Question ${index + 1} must be an array or question object.`);
    const prompt = q.prompt ?? q.question ?? q.stem;
    const answer = q.answerIndex ?? q.correctIndex;
    if (!String(q.topic || '').trim()) throw new Error(`Question ${index + 1} is missing its topic.`);
    if (!String(prompt || '').trim()) throw new Error(`Question ${index + 1} is missing its question text.`);
    if (!Array.isArray(q.options) || q.options.length !== 4 || q.options.some(o => !String(o).trim())) throw new Error(`Question ${index + 1} must have exactly four non-empty options.`);
    if (!Number.isInteger(answer) || answer < 0 || answer > 3) throw new Error(`Question ${index + 1} needs a correctIndex from 0 to 3 (A to D).`);
    if (!String(q.explanation || '').trim()) throw new Error(`Question ${index + 1} needs a short explanation.`);
    return [String(q.topic).trim(), String(prompt).trim(), q.options.map(String), answer, String(q.explanation).trim(), String(q.image || q.imageUrl || '').trim(), String(q.imageAlt || q.alt || '').trim()];
  });
}

export function validateQuestionBatch(batch, { mediaUrls = {}, requireResolved = true } = {}) {
  if (!Number.isInteger(Number(batch?.week)) || Number(batch.week) < 1) throw new Error('Week must be a positive whole number.');
  if (!Array.isArray(batch.questions) || batch.questions.length !== 25) throw new Error('A weekly batch must contain exactly 25 questions.');
  const questions = questionRows(batch);
  return questions.map((q, i) => {
    const ref = q[5];
    if (!ref) return q;
    if (/^https:\/\//i.test(ref)) return q;
    const uploaded = mediaUrls[ref];
    if (uploaded) return [...q.slice(0, 5), uploaded, q[6] || ref];
    if (!requireResolved) return q;
    throw new Error(`Question ${i + 1} refers to image "${ref}". Upload a matching image file or use an HTTPS image URL.`);
  });
}

export function referencedImages(batch) {
  return questionRows(batch).map(q => q[5]).filter(ref => ref && !/^https:\/\//i.test(ref));
}
