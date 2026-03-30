import { describe, test } from 'node:test';
import assert from 'node:assert';
import type { IntermediateVerb } from '../lib/types.ts';
import {
  validateStructure,
  validateQuality,
  validateCoverage,
  type StructuralIssue,
  type QualityIssue,
  type CoverageReport,
} from '../validate-sentences.ts';

describe('Structural Validation', () => {
  test('detects missing blank placeholder', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: {
          eu: 'testo',
          voce_ele_ela: 'testa',
          nos: 'testamos',
          voces_eles_elas: 'testam',
        },
      },
      sentenceTemplates: {
        presente: 'Eu testo muito.', // Missing blank
      },
    };

    const issues = validateStructure(verb);
    assert.ok(issues.length > 0, 'Should detect missing blank');
    assert.ok(
      issues.some((i) => i.field === 'sentenceTemplates.presente'),
      'Should flag presente tense'
    );
  });

  test('detects multiple blanks', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: {
          eu: 'testo',
          voce_ele_ela: 'testa',
          nos: 'testamos',
          voces_eles_elas: 'testam',
        },
      },
      sentenceTemplates: {
        presente: '____ muito e ____ bem.', // Multiple blanks
      },
    };

    const issues = validateStructure(verb);
    assert.ok(issues.length > 0, 'Should detect multiple blanks');
  });

  test('accepts correct blank placeholder', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: {
          eu: 'testo',
          voce_ele_ela: 'testa',
          nos: 'testamos',
          voces_eles_elas: 'testam',
        },
      },
      sentenceTemplates: {
        presente: '____ muito bem.',
      },
    };

    const issues = validateStructure(verb);
    const blankIssues = issues.filter((i) =>
      i.message.toLowerCase().includes('blank')
    );
    assert.strictEqual(
      blankIssues.length,
      0,
      'Should not flag correct blank placeholder'
    );
  });

  test('detects explicit subject pronouns', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: {
          eu: 'testo',
          voce_ele_ela: 'testa',
          nos: 'testamos',
          voces_eles_elas: 'testam',
        },
      },
      sentenceTemplates: {
        presente: 'Eu ____ muito bem.',
      },
    };

    const issues = validateStructure(verb);
    assert.ok(
      issues.some((i) => i.message.toLowerCase().includes('subject')),
      'Should detect explicit subject pronoun'
    );
  });

  test('accepts sentence without explicit subject', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: {
          eu: 'testo',
          voce_ele_ela: 'testa',
          nos: 'testamos',
          voces_eles_elas: 'testam',
        },
      },
      sentenceTemplates: {
        presente: '____ muito bem hoje.',
      },
    };

    const issues = validateStructure(verb);
    const subjectIssues = issues.filter((i) =>
      i.message.toLowerCase().includes('subject')
    );
    assert.strictEqual(
      subjectIssues.length,
      0,
      'Should not flag sentence without explicit subject'
    );
  });

  test('validates all tenses are present', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: { eu: 'testo', voce_ele_ela: 'testa', nos: 'testamos', voces_eles_elas: 'testam' },
        preteritoPerfeito: { eu: 'testei', voce_ele_ela: 'testou', nos: 'testamos', voces_eles_elas: 'testaram' },
      },
      sentenceTemplates: {
        presente: '____ muito bem.',
        // Missing preteritoPerfeito
      },
    };

    const issues = validateStructure(verb);
    assert.ok(
      issues.some((i) => i.message.includes('preteritoPerfeito')),
      'Should detect missing tense'
    );
  });
});

describe('Quality Validation', () => {
  test('detects sentences that are too short', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: {
          eu: 'testo',
          voce_ele_ela: 'testa',
          nos: 'testamos',
          voces_eles_elas: 'testam',
        },
      },
      sentenceTemplates: {
        presente: '____ bem.', // Too short (2 words)
      },
    };

    const issues = validateQuality(verb);
    assert.ok(
      issues.some((i) => i.message.toLowerCase().includes('short')),
      'Should detect too short sentence'
    );
  });

  test('detects sentences that are too long', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: {
          eu: 'testo',
          voce_ele_ela: 'testa',
          nos: 'testamos',
          voces_eles_elas: 'testam',
        },
      },
      sentenceTemplates: {
        presente:
          '____ muito bem todos os dias da semana quando acordo cedo pela manhã e tenho bastante tempo livre para trabalhar em projetos importantes.', // Too long (24 words)
      },
    };

    const issues = validateQuality(verb);
    assert.ok(
      issues.some((i) => i.message.toLowerCase().includes('long')),
      'Should detect too long sentence'
    );
  });

  test('accepts sentences of ideal length', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: {
          eu: 'testo',
          voce_ele_ela: 'testa',
          nos: 'testamos',
          voces_eles_elas: 'testam',
        },
      },
      sentenceTemplates: {
        presente: '____ muito bem todos os dias da semana.', // 8 words (ideal)
      },
    };

    const issues = validateQuality(verb);
    const lengthIssues = issues.filter(
      (i) =>
        i.message.toLowerCase().includes('short') ||
        i.message.toLowerCase().includes('long')
    );
    assert.strictEqual(
      lengthIssues.length,
      0,
      'Should not flag ideal length sentence'
    );
  });

  test('detects common English words', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: {
          eu: 'testo',
          voce_ele_ela: 'testa',
          nos: 'testamos',
          voces_eles_elas: 'testam',
        },
      },
      sentenceTemplates: {
        presente: '____ the application today.', // English words
      },
    };

    const issues = validateQuality(verb);
    assert.ok(
      issues.some((i) => i.message.toLowerCase().includes('english')),
      'Should detect English words'
    );
  });

  test('detects missing Portuguese punctuation', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: {
          eu: 'testo',
          voce_ele_ela: 'testa',
          nos: 'testamos',
          voces_eles_elas: 'testam',
        },
      },
      sentenceTemplates: {
        presente: '____ muito bem hoje', // Missing period
      },
    };

    const issues = validateQuality(verb);
    assert.ok(
      issues.some((i) => i.message.toLowerCase().includes('punctuation')),
      'Should detect missing punctuation'
    );
  });

  test('accepts proper Portuguese punctuation', () => {
    const verb: IntermediateVerb = {
      infinitive: 'testar',
      translation: 'to test',
      frequencyRank: 100,
      isIrregular: false,
      cefrLevel: 'A1',
      conjugations: {
        presente: {
          eu: 'testo',
          voce_ele_ela: 'testa',
          nos: 'testamos',
          voces_eles_elas: 'testam',
        },
      },
      sentenceTemplates: {
        presente: '____ muito bem hoje.',
      },
    };

    const issues = validateQuality(verb);
    const punctuationIssues = issues.filter((i) =>
      i.message.toLowerCase().includes('punctuation')
    );
    assert.strictEqual(
      punctuationIssues.length,
      0,
      'Should not flag proper punctuation'
    );
  });
});

describe('Coverage Validation', () => {
  test('generates coverage report with all metrics', () => {
    const verbs: IntermediateVerb[] = [
      {
        infinitive: 'testar',
        translation: 'to test',
        frequencyRank: 100,
        isIrregular: false,
        cefrLevel: 'A1',
        conjugations: {
          presente: { eu: 'testo', voce_ele_ela: 'testa', nos: 'testamos', voces_eles_elas: 'testam' },
        },
        sentenceTemplates: {
          presente: '____ muito bem.',
        },
      },
      {
        infinitive: 'estudar',
        translation: 'to study',
        frequencyRank: 200,
        isIrregular: false,
        cefrLevel: 'A2',
        conjugations: {
          presente: { eu: 'estudo', voce_ele_ela: 'estuda', nos: 'estudamos', voces_eles_elas: 'estudam' },
        },
        sentenceTemplates: {
          presente: '____ muito todos os dias.',
        },
      },
    ];

    const report = validateCoverage(verbs);
    assert.ok(report, 'Should generate report');
    assert.ok(report.totalVerbs > 0, 'Should count total verbs');
    assert.ok(report.verbsWithSentences >= 0, 'Should count verbs with sentences');
    assert.ok(report.cefrDistribution, 'Should have CEFR distribution');
  });

  test('identifies verbs without sentence templates', () => {
    const verbs: IntermediateVerb[] = [
      {
        infinitive: 'testar',
        translation: 'to test',
        frequencyRank: 100,
        isIrregular: false,
        cefrLevel: 'A1',
        conjugations: {
          presente: { eu: 'testo', voce_ele_ela: 'testa', nos: 'testamos', voces_eles_elas: 'testam' },
        },
        // No sentenceTemplates
      },
    ];

    const report = validateCoverage(verbs);
    assert.strictEqual(
      report.verbsWithoutSentences,
      1,
      'Should identify verb without sentences'
    );
    assert.ok(
      report.verbsNeedingSentences.includes('testar'),
      'Should list verb needing sentences'
    );
  });

  test('calculates tense coverage correctly', () => {
    const verbs: IntermediateVerb[] = [
      {
        infinitive: 'testar',
        translation: 'to test',
        frequencyRank: 100,
        isIrregular: false,
        cefrLevel: 'A1',
        conjugations: {
          presente: { eu: 'testo', voce_ele_ela: 'testa', nos: 'testamos', voces_eles_elas: 'testam' },
          preteritoPerfeito: { eu: 'testei', voce_ele_ela: 'testou', nos: 'testamos', voces_eles_elas: 'testaram' },
        },
        sentenceTemplates: {
          presente: '____ muito bem.',
          // Missing preteritoPerfeito
        },
      },
    ];

    const report = validateCoverage(verbs);
    assert.ok(report.tenseCoverage, 'Should have tense coverage');
    assert.ok(
      report.tenseCoverage.presente,
      'Should have presente coverage'
    );
    assert.ok(
      report.tenseCoverage.preteritoPerfeito !== undefined,
      'Should track preteritoPerfeito coverage'
    );
  });
});
