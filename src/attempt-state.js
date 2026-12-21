export function beginTimedAttempt({ name, rollNumber, durationMinutes, questionCount, existing = null, now = Date.now() }) {
  const fullName = String(name || '').trim();
  const roll = String(rollNumber || '').trim();
  if (!fullName || !roll) throw new Error('Name and roll/admission number are required before the timer starts.');
  const hasStarted = Number.isFinite(Number(existing?.startedAt)) && Number(existing?.startedAt) > 0;
  return {
    ...(existing || {}),
    startedAt: hasStarted ? Number(existing.startedAt) : Number(now),
    durationSeconds: hasStarted ? Number(existing.durationSeconds) : Number(durationMinutes) * 60,
    answers: existing?.answers || Array(questionCount).fill(null),
    fullName,
    rollNumber: roll,
    query: existing?.query || '',
    leaderboardOptIn: Boolean(existing?.leaderboardOptIn),
    submitted: false
  };
}

export function secondsRemaining(startedAt, durationSeconds, now = Date.now()) {
  const start = Number(startedAt);
  const duration = Number(durationSeconds);
  if (!Number.isFinite(start) || !Number.isFinite(duration) || duration <= 0) return 0;
  return Math.max(0, Math.ceil((start + duration * 1000 - Number(now)) / 1000));
}

export function isAttemptBeforeReset(state, resetAt) {
  const startedAt = Number(state?.startedAt);
  const resetTime = Date.parse(resetAt);
  return Number.isFinite(startedAt) && Number.isFinite(resetTime) && resetTime > startedAt;
}

export function serializeAttempt(state) {
  return JSON.stringify(state);
}

export function deserializeAttempt(serialized) {
  if (!serialized) return null;
  try {
    const value = JSON.parse(serialized);
    return value && typeof value === 'object' ? value : null;
  } catch {
    return null;
  }
}

export function formatElapsed(seconds) {
  const total = Math.max(0, Math.floor(Number(seconds) || 0));
  return `${Math.floor(total / 60)}m ${String(total % 60).padStart(2, '0')}s`;
}
