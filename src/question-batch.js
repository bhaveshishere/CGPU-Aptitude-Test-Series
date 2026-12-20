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

function parseDelimited(text, delimiter) {
  const rows=[];let row=[],cell='',quoted=false;
  for(let i=0;i<text.length;i++){
    const c=text[i];
    if(c==='"'&&quoted&&text[i+1]==='"'){cell+='"';i++}
    else if(c==='"')quoted=!quoted;
    else if(c===delimiter&&!quoted){row.push(cell);cell=''}
    else if((c==='\n'||c==='\r')&&!quoted){if(c==='\r'&&text[i+1]==='\n')i++;row.push(cell);if(row.some(v=>v.trim()))rows.push(row);row=[];cell=''}
    else cell+=c;
  }
  row.push(cell);if(row.some(v=>v.trim()))rows.push(row);
  return rows;
}

export function parseQuestionInput(text, { week = 1, duration = 35 } = {}) {
  const source=String(text||'').trim();
  if(!source)throw new Error('Paste a JSON or spreadsheet-style question batch.');
  if(source.startsWith('{')||source.startsWith('[')){
    let parsed;try{parsed=JSON.parse(source)}catch(e){throw new Error(`Invalid JSON: ${e.message}`)}
    return Array.isArray(parsed)?{week:Number(week),duration_minutes:Number(duration),questions:parsed}:{...parsed,week:parsed.week??Number(week),duration_minutes:parsed.duration_minutes??Number(duration)};
  }
  const firstLine=source.split(/\r?\n/,1)[0],delimiter=firstLine.includes('\t')?'\t':',';
  const rows=parseDelimited(source,delimiter);
  if(!rows.length)throw new Error('No question rows were found.');
  const first=rows[0].map(v=>v.toLowerCase().trim()).join(' ');
  if(first.includes('topic')&&(first.includes('question')||first.includes('prompt')))rows.shift();
  const questions=rows.map((r,i)=>{
    if(r.length<8)throw new Error(`Spreadsheet row ${i+1} needs 8 columns: topic, question, A, B, C, D, correct answer, explanation.`);
    const key=r[6].trim().toUpperCase();
    const correctIndex=/^[A-D]$/.test(key)?key.charCodeAt(0)-65:/^[0-3]$/.test(key)?Number(key):-1;
    if(correctIndex<0)throw new Error(`Spreadsheet row ${i+1}: correct answer must be A, B, C or D.`);
    return [r[0],r[1],[r[2],r[3],r[4],r[5]],correctIndex,r[7],r[8]||'',r[9]||''];
  });
  return {week:Number(week),duration_minutes:Number(duration),questions};
}

export function validateQuestionBatch(batch, { mediaUrls = {}, requireResolved = true } = {}) {
  if (!Number.isInteger(Number(batch?.week)) || Number(batch.week) < 1) throw new Error('Week must be a positive whole number.');
  if (!Array.isArray(batch.questions) || batch.questions.length < 1 || batch.questions.length > 100) throw new Error('A weekly batch must contain between 1 and 100 questions.');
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
