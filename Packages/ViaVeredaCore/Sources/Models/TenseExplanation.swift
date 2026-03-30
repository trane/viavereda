import Foundation

public struct TenseExplanation: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let tense: Tense
    public let description: String
    public let usageNotes: String
    /// Localization keys for common mistakes. Use with `LocalizedStringKey` or `String(localized:)`.
    public let commonMistakeKeys: [String]
    /// Example sentences in Portuguese (not localized).
    public let exampleSentences: [String]

    public init(
        id: String,
        tense: Tense,
        description: String,
        usageNotes: String,
        commonMistakeKeys: [String],
        exampleSentences: [String]
    ) {
        self.id = id
        self.tense = tense
        self.description = description
        self.usageNotes = usageNotes
        self.commonMistakeKeys = commonMistakeKeys
        self.exampleSentences = exampleSentences
    }
}

// MARK: - Static Explanations

extension TenseExplanation {
    /// Returns the explanation for a given tense.
    public static func forTense(_ tense: Tense) -> TenseExplanation {
        explanations[tense]!
    }

    private static let explanations: [Tense: TenseExplanation] = [
        .presente: TenseExplanation(
            id: "presente",
            tense: .presente,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.presente.1",
                "tense.mistake.presente.2"
            ],
            exampleSentences: [
                "Eu falo português todos os dias.",
                "Ela trabalha em São Paulo."
            ]
        ),
        .preteritoPerfeito: TenseExplanation(
            id: "preterito-perfeito",
            tense: .preteritoPerfeito,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.preterito-perfeito.1",
                "tense.mistake.preterito-perfeito.2"
            ],
            exampleSentences: [
                "Ontem eu comi pizza.",
                "Eles viajaram para o Brasil."
            ]
        ),
        .preteritoImperfeito: TenseExplanation(
            id: "preterito-imperfeito",
            tense: .preteritoImperfeito,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.preterito-imperfeito.1",
                "tense.mistake.preterito-imperfeito.2"
            ],
            exampleSentences: [
                "Quando era criança, eu brincava na rua.",
                "Ela sempre estudava à noite."
            ]
        ),
        .futuroDoPresente: TenseExplanation(
            id: "futuro-do-presente",
            tense: .futuroDoPresente,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.futuro-do-presente.1",
                "tense.mistake.futuro-do-presente.2"
            ],
            exampleSentences: [
                "Amanhã eu estudarei mais.",
                "Eles viajarão para Lisboa."
            ]
        ),
        .futuroDoPreterito: TenseExplanation(
            id: "futuro-do-preterito",
            tense: .futuroDoPreterito,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.futuro-do-preterito.1",
                "tense.mistake.futuro-do-preterito.2"
            ],
            exampleSentences: [
                "Eu compraria um carro se tivesse dinheiro.",
                "Ela disse que viria."
            ]
        ),
        .presenteDoSubjuntivo: TenseExplanation(
            id: "presente-do-subjuntivo",
            tense: .presenteDoSubjuntivo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.presente-do-subjuntivo.1",
                "tense.mistake.presente-do-subjuntivo.2"
            ],
            exampleSentences: [
                "Espero que você fale com ele.",
                "Duvido que ela venha."
            ]
        ),
        .preteritoImperfeitoDoSubjuntivo: TenseExplanation(
            id: "preterito-imperfeito-do-subjuntivo",
            tense: .preteritoImperfeitoDoSubjuntivo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.preterito-imperfeito-do-subjuntivo.1",
                "tense.mistake.preterito-imperfeito-do-subjuntivo.2"
            ],
            exampleSentences: [
                "Se eu tivesse tempo, viajaria mais.",
                "Gostaria que você ficasse."
            ]
        ),
        .futuroDoSubjuntivo: TenseExplanation(
            id: "futuro-do-subjuntivo",
            tense: .futuroDoSubjuntivo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.futuro-do-subjuntivo.1",
                "tense.mistake.futuro-do-subjuntivo.2"
            ],
            exampleSentences: [
                "Quando você chegar, me avise.",
                "Se ela quiser, pode vir."
            ]
        ),
        .gerundioParticipio: TenseExplanation(
            id: "gerundio-participio",
            tense: .gerundioParticipio,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.gerundio-participio.1",
                "tense.mistake.gerundio-participio.2"
            ],
            exampleSentences: [
                "Estou estudando português.",
                "O trabalho está feito."
            ]
        ),
        .imperativo: TenseExplanation(
            id: "imperativo",
            tense: .imperativo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.imperativo.1",
                "tense.mistake.imperativo.2"
            ],
            exampleSentences: [
                "Fale mais devagar, por favor.",
                "Venha cá!"
            ]
        ),
        .imperativoAfirmativo: TenseExplanation(
            id: "imperativo-afirmativo",
            tense: .imperativoAfirmativo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.imperativo-afirmativo.1",
                "tense.mistake.imperativo-afirmativo.2"
            ],
            exampleSentences: [
                "Abra a porta!",
                "Coma suas verduras."
            ]
        ),
        .imperativoNegativo: TenseExplanation(
            id: "imperativo-negativo",
            tense: .imperativoNegativo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.imperativo-negativo.1",
                "tense.mistake.imperativo-negativo.2"
            ],
            exampleSentences: [
                "Não fale alto!",
                "Não faça isso."
            ]
        ),
        .presenteContinuo: TenseExplanation(
            id: "presente-continuo",
            tense: .presenteContinuo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.presente-continuo.1",
                "tense.mistake.presente-continuo.2"
            ],
            exampleSentences: [
                "Eu estou comendo agora.",
                "Ela está trabalhando."
            ]
        ),
        .passadoContinuo: TenseExplanation(
            id: "passado-continuo",
            tense: .passadoContinuo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.passado-continuo.1",
                "tense.mistake.passado-continuo.2"
            ],
            exampleSentences: [
                "Eu estava dormindo quando você ligou.",
                "Eles estavam jogando futebol."
            ]
        ),
        .futuroContinuo: TenseExplanation(
            id: "futuro-continuo",
            tense: .futuroContinuo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.futuro-continuo.1",
                "tense.mistake.futuro-continuo.2"
            ],
            exampleSentences: [
                "Amanhã às três, eu estarei trabalhando.",
                "Eles estarão viajando."
            ]
        ),
        .presenteContinuoDoSubjuntivo: TenseExplanation(
            id: "presente-continuo-do-subjuntivo",
            tense: .presenteContinuoDoSubjuntivo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.presente-continuo-do-subjuntivo.1",
                "tense.mistake.presente-continuo-do-subjuntivo.2"
            ],
            exampleSentences: [
                "Duvido que ele esteja dormindo.",
                "Espero que estejam se divertindo."
            ]
        ),
        .passadoContinuoDoSubjuntivo: TenseExplanation(
            id: "passado-continuo-do-subjuntivo",
            tense: .passadoContinuoDoSubjuntivo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.passado-continuo-do-subjuntivo.1",
                "tense.mistake.passado-continuo-do-subjuntivo.2"
            ],
            exampleSentences: [
                "Se eu estivesse estudando, teria passado.",
                "Gostaria que você estivesse ouvindo."
            ]
        ),
        .futuroContinuoDoSubjuntivo: TenseExplanation(
            id: "futuro-continuo-do-subjuntivo",
            tense: .futuroContinuoDoSubjuntivo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.futuro-continuo-do-subjuntivo.1",
                "tense.mistake.futuro-continuo-do-subjuntivo.2"
            ],
            exampleSentences: [
                "Quando você estiver viajando, me ligue.",
                "Se estivermos trabalhando, não poderemos ir."
            ]
        ),
        .futuroComposto: TenseExplanation(
            id: "futuro-composto",
            tense: .futuroComposto,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.futuro-composto.1",
                "tense.mistake.futuro-composto.2"
            ],
            exampleSentences: [
                "Até amanhã, terei terminado o trabalho.",
                "Eles terão chegado às oito."
            ]
        ),
        .preteritoPerfeitoComposto: TenseExplanation(
            id: "preterito-perfeito-composto",
            tense: .preteritoPerfeitoComposto,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.preterito-perfeito-composto.1",
                "tense.mistake.preterito-perfeito-composto.2"
            ],
            exampleSentences: [
                "Eu tenho estudado muito ultimamente.",
                "Ela tem viajado bastante."
            ]
        ),
        .maisQuePerfeitoComposto: TenseExplanation(
            id: "mais-que-perfeito-composto",
            tense: .maisQuePerfeitoComposto,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.mais-que-perfeito-composto.1",
                "tense.mistake.mais-que-perfeito-composto.2"
            ],
            exampleSentences: [
                "Quando cheguei, ele já tinha saído.",
                "Ela tinha comido antes de sair."
            ]
        ),
        .futuroDoPresenteComposto: TenseExplanation(
            id: "futuro-do-presente-composto",
            tense: .futuroDoPresenteComposto,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.futuro-do-presente-composto.1",
                "tense.mistake.futuro-do-presente-composto.2"
            ],
            exampleSentences: [
                "Até dezembro, terei aprendido português.",
                "Eles terão terminado o projeto."
            ]
        ),
        .futuroDoPreterítoComposto: TenseExplanation(
            id: "futuro-do-preterito-composto",
            tense: .futuroDoPreterítoComposto,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.futuro-do-preterito-composto.1",
                "tense.mistake.futuro-do-preterito-composto.2"
            ],
            exampleSentences: [
                "Eu teria ido se soubesse.",
                "Ela teria feito diferente."
            ]
        ),
        .preteritoPerfeitoDoSubjuntivo: TenseExplanation(
            id: "preterito-perfeito-do-subjuntivo",
            tense: .preteritoPerfeitoDoSubjuntivo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.preterito-perfeito-do-subjuntivo.1",
                "tense.mistake.preterito-perfeito-do-subjuntivo.2"
            ],
            exampleSentences: [
                "Espero que ele tenha chegado bem.",
                "Duvido que tenham terminado."
            ]
        ),
        .preteritoMaisQuePerfeitoDoSubjuntivo: TenseExplanation(
            id: "preterito-mais-que-perfeito-do-subjuntivo",
            tense: .preteritoMaisQuePerfeitoDoSubjuntivo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.preterito-mais-que-perfeito-do-subjuntivo.1",
                "tense.mistake.preterito-mais-que-perfeito-do-subjuntivo.2"
            ],
            exampleSentences: [
                "Se eu tivesse estudado mais, teria passado.",
                "Gostaria que você tivesse vindo."
            ]
        ),
        .futuroCompostoDoSubjuntivo: TenseExplanation(
            id: "futuro-composto-do-subjuntivo",
            tense: .futuroCompostoDoSubjuntivo,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.futuro-composto-do-subjuntivo.1",
                "tense.mistake.futuro-composto-do-subjuntivo.2"
            ],
            exampleSentences: [
                "Quando você tiver terminado, me avise.",
                "Se eles tiverem chegado, começaremos."
            ]
        ),
        .infinitivoPessoal: TenseExplanation(
            id: "infinitivo-pessoal",
            tense: .infinitivoPessoal,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.infinitivo-pessoal.1",
                "tense.mistake.infinitivo-pessoal.2"
            ],
            exampleSentences: [
                "É importante estudarmos juntos.",
                "Para vocês entenderem melhor."
            ]
        ),
        .infinitivoPessoalComposto: TenseExplanation(
            id: "infinitivo-pessoal-composto",
            tense: .infinitivoPessoalComposto,
            description: "",
            usageNotes: "",
            commonMistakeKeys: [
                "tense.mistake.infinitivo-pessoal-composto.1",
                "tense.mistake.infinitivo-pessoal-composto.2"
            ],
            exampleSentences: [
                "Lamento termos chegado atrasados.",
                "Depois de termos comido, saímos."
            ]
        )
    ]
}
