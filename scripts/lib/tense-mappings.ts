// scripts/lib/tense-mappings.ts

export const TENSE_MAPPINGS: Record<string, string> = {
  // Simple indicative tenses
  'Presente': 'presente',
  'Pretérito Perfeito': 'preterito-perfeito',
  'Pretérito Imperfeito': 'preterito-imperfeito',
  'Futuro do Presente': 'futuro-do-presente',
  'Futuro do Pretérito': 'futuro-do-preterito',

  // Subjunctive tenses
  'Presente do Subjuntivo': 'presente-do-subjuntivo',
  'Pretérito Imperfeito do Subjuntivo': 'preterito-imperfeito-do-subjuntivo',
  'Futuro do Subjuntivo': 'futuro-do-subjuntivo',

  // Imperative
  'Imperativo Afirmativo': 'imperativo-afirmativo',
  'Imperativo Negativo': 'imperativo-negativo',

  // Continuous tenses (new)
  'Presente Contínuo': 'presente-continuo',
  'Passado Contínuo': 'passado-continuo',
  'Presente Contínuo do Subjuntivo': 'presente-continuo-do-subjuntivo',
  'Passado Contínuo do Subjuntivo': 'passado-continuo-do-subjuntivo',
  'Futuro Contínuo': 'futuro-continuo',
  'Futuro Contínuo do Subjuntivo': 'futuro-continuo-do-subjuntivo',

  // Compound tenses
  'Pretérito Perfeito Composto': 'preterito-perfeito-composto',
  'Pretérito Mais-que-perfeito Composto': 'mais-que-perfeito-composto',
  'Pretérito Perfeito do Subjuntivo': 'preterito-perfeito-do-subjuntivo',
  'Futuro do Presente Composto': 'futuro-do-presente-composto',
  'Futuro do Pretérito Composto': 'futuro-do-preterito-composto',
  'Pretérito Mais-que-perfeito do Subjuntivo': 'preterito-mais-que-perfeito-do-subjuntivo',
  'Futuro Composto do Subjuntivo': 'futuro-composto-do-subjuntivo',

  // Infinitive
  'Infinitivo Pessoal': 'infinitivo-pessoal',
  'Infinitivo Pessoal Composto': 'infinitivo-pessoal-composto',
};

const REVERSE_MAPPINGS: Record<string, string> = Object.fromEntries(
  Object.entries(TENSE_MAPPINGS).map(([k, v]) => [v, k])
);

export function displayNameToId(displayName: string): string | undefined {
  return TENSE_MAPPINGS[displayName];
}

export function idToDisplayName(id: string): string | undefined {
  return REVERSE_MAPPINGS[id];
}
