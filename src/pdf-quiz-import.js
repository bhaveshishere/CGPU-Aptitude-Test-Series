function normalizeSpace(value) {
  return String(value || '').replace(/\s+/g, ' ').trim();
}

export function parsePdfQuestionPaper(text) {
  const source = String(text || '').replace(/\u00a0/g, ' ').replace(/\b([A-Za-z]{1,3})\s+ffi\s+([A-Za-z]+)\b/g, '$1ffi$2');
  const splitAt = source.search(/Answer\s*Key\s*(?:&|and)\s*Shortcut\s*Explanations/i);
  if (splitAt < 0) throw new Error('Could not find an “Answer Key & Shortcut Explanations” section. You can still use the extracted PDF text to fill questions manually.');
  const questionSection = source.slice(0, splitAt)
    .replace(/Submission\s+Con\s*fi\s*rmation[\s\S]*$/i, '')
    .replace(/Section\s+\d+:[\s\S]*?Questions\s+\d+\s*[–-]\s*\d+\s*\([^)]*\)/gi, '')
    .replace(/Weekly\s+CGPU\s+Aptitude\s+Test\s*[–-]\s*Week\s*\[X\]\s*•?\s*TKMCE\s+ECE\s+Page\s+\d+\s+of\s+\d+/gi, '');
  const answerSection = source.slice(splitAt);
  const answerMap = new Map();
  const answerPattern = /\bQ\s*(\d{1,3})\s+([A-D])\s+([\s\S]*?)(?=\bQ\s*\d{1,3}\s+[A-D]\s+|Weekly\s+CGPU\s+Aptitude\s+Test|$)/gi;
  for (const match of answerSection.matchAll(answerPattern)) answerMap.set(Number(match[1]), { key: match[2].toUpperCase(), explanation: normalizeSpace(match[3]) });

  const parsed = [];
  const questionPattern = /\bQ\s*(\d{1,3})\.\s*([\s\S]*?)(?=\bQ\s*\d{1,3}\.\s*|$)/gi;
  for (const match of questionSection.matchAll(questionPattern)) {
    const number = Number(match[1]);
    const body = normalizeSpace(match[2]);
    const options = new Map();
    const optionPattern = /\(([A-D])\)\s*([\s\S]*?)(?=\s*\([A-D]\)\s*|$)/g;
    for (const option of body.matchAll(optionPattern)) options.set(option[1], normalizeSpace(option[2]));
    if (options.size !== 4 || ['A', 'B', 'C', 'D'].some(key => !options.has(key))) continue;
    const firstOption = body.search(/\(A\)\s*/);
    let promptAndTopic = normalizeSpace(body.slice(0, firstOption));
    let topic = 'Aptitude';
    const topicMatch = promptAndTopic.match(/\[([^\]]+)\]\s*$/);
    if (topicMatch) {
      topic = normalizeSpace(topicMatch[1]).toLowerCase().replace(/\b\w/g, c => c.toUpperCase());
      promptAndTopic = normalizeSpace(promptAndTopic.slice(0, topicMatch.index));
    }
    const answer = answerMap.get(number);
    parsed.push({
      number,
      question: [topic, promptAndTopic, ['A', 'B', 'C', 'D'].map(key => options.get(key)), answer ? answer.key.charCodeAt(0) - 65 : -1, answer?.explanation || 'Please add an explanation before publishing.'],
      hasAnswer: Boolean(answer),
    });
  }
  if (!parsed.length) throw new Error('Could not automatically read question blocks and A–D choices from this PDF. You can use the extracted text and enter questions manually.');
  if (parsed.some(item => !item.hasAnswer)) throw new Error('The PDF question answer key is incomplete or could not be read. Please check the key and select the correct options before publishing.');
  return parsed;
}
