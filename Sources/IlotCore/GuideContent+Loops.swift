import Foundation

/// Le huitième guide : tes boucles, les projets qui tournent. Le rythme, la leçon de fin de cycle, les cinq états de
/// santé, « Ce qui t’attend » et le rapport du matin, dits simplement, avec un vrai fichier de leçons écrit par
/// `LessonLog` et un vrai rapport écrit par `MorningReport` (`GuideContent+Report`).
extension Guide {
  static let loops = Guide(
    id: .loops, title: "Tes boucles", symbol: "arrow.triangle.2.circlepath",
    summary: "Les projets qui reviennent à date fixe : leur rythme, la leçon de chaque cycle, leur santé, ce qui t’attend et le rapport du matin.",
    blocks: [
      .text("Certains projets se finissent : un site, une marque. D’autres reviennent sans cesse : la lettre du jeudi, une veille chaque matin, la facturation du mois. Dans Îlot, un projet qui revient est une boucle : il suit son playbook étape par étape, puis repart pour un nouveau cycle, à son rythme."),
      .heading("Le rythme"),
      .text("Le rythme dit quand un nouveau cycle doit commencer. Choisis-le sur la fiche du projet : aucun (un projet qui se finit), chaque jour, chaque semaine tel jour, toutes les deux semaines tel jour, ou chaque mois tel jour. Un playbook peut en proposer un : la fiche le reprend, marqué « proposé », tant que tu n’en as pas choisi un toi-même."),
      .example(title: "Lettre du jeudi.md", markdown: headerExample),
      .heading("La leçon de fin de cycle"),
      .text("Quand tu cliques sur « \(PlaybookText.newCycle) » après la dernière étape, Îlot te demande : « \(LessonText.question) » Écris une phrase et clique sur « \(LessonText.record) », ou choisis « \(LessonText.nothing) ». Les deux ferment le cycle ; seul l’oubli compte comme un cycle sans leçon."),
      .text("Avec une base, la leçon va dans un fichier par mois, à côté de tes décisions, et elle est notée dans l’historique. Sans base, elle reste sur la fiche du projet."),
      .example(title: "lecons/2026-12.md", markdown: lessonExample),
      .tip("Au cycle suivant, le prompt de chaque étape invite l’agent à relire les décisions et les leçons du projet dans ta base, avant de se mettre au travail. Il lit les fichiers lui-même : Îlot n’envoie rien à aucun modèle."),
      .heading("La santé d’une boucle"),
      .text("Sur la fiche, une pastille et une phrase disent comment tourne la boucle ; dans Projets, la pastille suffit. Îlot calcule l’état sans IA, d’après tes fichiers et ton journal, et n’affiche que le plus grave."),
      .terms([
        GuideTerm(LoopHealth.State.blocked.label, "Le fichier de l’étape est là, mais ta décision se fait attendre depuis plus de deux jours. Le délai se règle dans Réglages › Base."),
        GuideTerm(LoopHealth.State.late.label, "La date du rythme est passée et le nouveau cycle n’a pas commencé."),
        GuideTerm(LoopHealth.State.silent.label, "Aucune session Claude Code dans le dossier du projet depuis plus d’un rythme : une semaine pour une boucle hebdomadaire."),
        GuideTerm(LoopHealth.State.lessonMissing.label, "Le dernier cycle s’est fermé sans que tu dises ce que tu en retiens."),
        GuideTerm(LoopHealth.State.fine.label, "Rien de tout cela : la phrase dit la prochaine échéance."),
      ]),
      .text("Une boucle bloquée attend ton geste ; une boucle muette, peut-être plus personne. Relance-la, ou retire-lui son rythme : elle redevient un projet qui se finit."),
      .link(.projects),
      .heading("Ce qui t’attend"),
      .text("En tête d’Aujourd’hui, « \(AttentionText.title) » réunit en une seule liste, de la plus ancienne à la plus récente, tout ce qui attend ton geste : les sessions qui ont fini ou te posent une question, les portes dont le fichier est là et qui attendent ta décision, et les boucles dues aujourd’hui ou en retard. Chaque ligne dit depuis quand ; « \(AttentionText.resume) » rouvre la session, « \(AttentionText.open) » mène au projet."),
      .tip("La première phrase dit ta charge du jour : « 3 décisions et 2 sessions t’attendent, la plus ancienne depuis lundi. » C’est le vrai goulot d’une petite équipe : ta capacité à relire."),
      .heading("Le rapport du matin"),
      .text("À la première ouverture de la journée, Aujourd’hui commence par « \(ReportText.title) » : trois lignes par boucle, même quand rien ne s’est passé. Où elle en est ; ce qui s’est passé depuis le dernier rapport (fichier écrit, décision prise, sessions et leur durée) ; le geste attendu ou la prochaine échéance. Une fois lu, il se replie jusqu’au lendemain. Les projets sans rythme n’y sont pas."),
      .text("Avec une base, Îlot l’écrit aussi dans rapports/, un fichier par jour, et le note dans l’historique : sur une semaine, tu gardes la trace de chaque boucle. Rien n’y passe par l’IA."),
      .example(title: "rapports/2026-12-10.md", markdown: reportExample),
      .link(.today),
      .link(.settings(.base)),
    ])

  /// L’en-tête d’un playbook qui propose un rythme.
  static let headerExample = """
    # Lettre du jeudi
    source: Atelier Démo
    rythme: chaque jeudi

    ## Rédaction
    fichiers: brouillon.md
    sortie: La lettre est relue.
    prompt: Écris la lettre de la semaine.
    """

  /// Le début d’un fichier de leçons, écrit par `LessonLog` lui-même, avec des noms inventés.
  static var lessonExample: String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .gmt
    let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 11)) ?? Date()
    let entry = LessonEntry(
      lesson: CycleLesson(cycle: 12, text: "Écrire le titre en dernier : il vient mieux une fois la lettre finie.",
                          date: date),
      project: "Lettre du jeudi", playbook: "Lettre du jeudi")
    return LessonLog.title(for: date, calendar: calendar) + "\n\n" + LessonLog.section(entry, calendar: calendar)
  }
}
