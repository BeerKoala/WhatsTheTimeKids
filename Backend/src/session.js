import prompts from './prompts.json' with { type: 'json' };
export function sessionStart(language) {
  if (!['de', 'en', 'ru'].includes(language)) throw new Error('invalid_language');
  return { type: 'session.start', session: {
    model: 'gpt-live-1', store: false,
    instructions: prompts.voice.replace('{languageRule}', { de: 'Speak simple German.', en: 'Speak simple English.', ru: 'Speak simple Russian.' }[language])
      .replace('delegate to the backend for report_clock_answer.', 'delegate to the client for clock-answer extraction and app grading.'),
    audio: { output: { voice: 'marin' } },
    delegation: { type: 'client' },
  } };
}
