public enum Tense: String, Codable, CaseIterable, Sendable {
    // Simple tenses
    case presente = "presente"
    case preteritoPerfeito = "preterito-perfeito"
    case preteritoImperfeito = "preterito-imperfeito"
    case futuroDoPresente = "futuro-do-presente"
    case futuroDoPreterito = "futuro-do-preterito"
    case presenteDoSubjuntivo = "presente-do-subjuntivo"
    case preteritoImperfeitoDoSubjuntivo = "preterito-imperfeito-do-subjuntivo"
    case futuroDoSubjuntivo = "futuro-do-subjuntivo"
    case gerundioParticipio = "gerundio-participio"

    // Imperative (original and split)
    case imperativo = "imperativo"
    case imperativoAfirmativo = "imperativo-afirmativo"
    case imperativoNegativo = "imperativo-negativo"

    // Continuous tenses
    case presenteContinuo = "presente-continuo"
    case passadoContinuo = "passado-continuo"
    case futuroContinuo = "futuro-continuo"
    case presenteContinuoDoSubjuntivo = "presente-continuo-do-subjuntivo"
    case passadoContinuoDoSubjuntivo = "passado-continuo-do-subjuntivo"
    case futuroContinuoDoSubjuntivo = "futuro-continuo-do-subjuntivo"

    // Compound tenses
    case futuroComposto = "futuro-composto"
    case preteritoPerfeitoComposto = "preterito-perfeito-composto"
    case maisQuePerfeitoComposto = "mais-que-perfeito-composto"
    case futuroDoPresenteComposto = "futuro-do-presente-composto"
    case futuroDoPreterítoComposto = "futuro-do-preterito-composto"

    // Compound subjunctive tenses
    case preteritoPerfeitoDoSubjuntivo = "preterito-perfeito-do-subjuntivo"
    case preteritoMaisQuePerfeitoDoSubjuntivo = "preterito-mais-que-perfeito-do-subjuntivo"
    case futuroCompostoDoSubjuntivo = "futuro-composto-do-subjuntivo"

    // Infinitive tenses
    case infinitivoPessoal = "infinitivo-pessoal"
    case infinitivoPessoalComposto = "infinitivo-pessoal-composto"
}

extension Tense {
    public var displayName: String {
        switch self {
        case .presente:
            return "Presente"
        case .preteritoPerfeito:
            return "Pretérito Perfeito"
        case .preteritoImperfeito:
            return "Pretérito Imperfeito"
        case .futuroDoPresente:
            return "Futuro do Presente"
        case .futuroDoPreterito:
            return "Futuro do Pretérito"
        case .presenteDoSubjuntivo:
            return "Presente do Subjuntivo"
        case .preteritoImperfeitoDoSubjuntivo:
            return "Pretérito Imperfeito do Subjuntivo"
        case .futuroDoSubjuntivo:
            return "Futuro do Subjuntivo"
        case .gerundioParticipio:
            return "Gerúndio / Particípio"
        case .imperativo:
            return "Imperativo"
        case .imperativoAfirmativo:
            return "Imperativo Afirmativo"
        case .imperativoNegativo:
            return "Imperativo Negativo"
        case .presenteContinuo:
            return "Presente Contínuo"
        case .passadoContinuo:
            return "Passado Contínuo"
        case .futuroContinuo:
            return "Futuro Contínuo"
        case .presenteContinuoDoSubjuntivo:
            return "Presente Contínuo do Subjuntivo"
        case .passadoContinuoDoSubjuntivo:
            return "Passado Contínuo do Subjuntivo"
        case .futuroContinuoDoSubjuntivo:
            return "Futuro Contínuo do Subjuntivo"
        case .futuroComposto:
            return "Futuro Composto"
        case .preteritoPerfeitoComposto:
            return "Pretérito Perfeito Composto"
        case .maisQuePerfeitoComposto:
            return "Pretérito Mais-que-perfeito Composto"
        case .futuroDoPresenteComposto:
            return "Futuro do Presente Composto"
        case .futuroDoPreterítoComposto:
            return "Futuro do Pretérito Composto"
        case .preteritoPerfeitoDoSubjuntivo:
            return "Pretérito Perfeito do Subjuntivo"
        case .preteritoMaisQuePerfeitoDoSubjuntivo:
            return "Pretérito Mais-que-perfeito do Subjuntivo"
        case .futuroCompostoDoSubjuntivo:
            return "Futuro Composto do Subjuntivo"
        case .infinitivoPessoal:
            return "Infinitivo Pessoal"
                case .infinitivoPessoalComposto:
                    return "Infinitivo Pessoal Composto"
                }
            }
        
    /// Localization key for the tense hint. Use with `LocalizedStringKey` or `String(localized:)`.
    public var hintKey: String {
        "tense.hint.\(rawValue)"
    }
}
        