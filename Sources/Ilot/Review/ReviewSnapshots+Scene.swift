#if DEBUG
extension ReviewSnapshots {
  enum Scene: String, CaseIterable {
    case today = "aujourdhui"
    case todayEmpty = "aujourdhui-vide"
    /// En séance, personne n’attend.
    case todayCalm = "aujourdhui-seance"
    /// Deux sessions attendent, hors séance.
    case todayWaiting = "aujourdhui-attente"
    /// La taille minimale de la fenêtre.
    case todayCompact = "aujourdhui-min"
    /// Barre latérale masquée.
    case todayCollapsed = "aujourdhui-replie"
    /// Barre latérale masquée après l’ouverture, comme d’un clic sur son bouton.
    case todayHidden = "aujourdhui-masquee"
    /// Barre latérale rouverte après l’ouverture.
    case todayShown = "aujourdhui-rouverte"
    /// Le rapport du matin déplié, puis « Ce qui t’attend » : sessions, portes et une boucle en retard.
    case todayReport = "aujourdhui-rapport"
    /// Sans boucle : le registre seul (deux sessions, une porte), sans carte de rapport.
    case todayNoLoop = "aujourdhui-sans-boucle"
    /// « Ouvrir la fiche » sur la première ligne de « Ce qui t’attend », après l’affichage, comme d’un clic.
    case todayOpenProject = "aujourdhui-ouvrir-fiche"
    /// Une journée chargée sans séance : la nuit, un matin creux, un après-midi d’allers-retours.
    case todayCrowded = "aujourdhui-chargee"
    /// La même, la frise survolée à 14 h 25.
    case todayProbe = "aujourdhui-chargee-survol"
    /// La même, la séquence du site dépliée.
    case todayUnfolded = "aujourdhui-chargee-deplie"
    /// La même à la taille minimale de la fenêtre.
    case todayCrowdedCompact = "aujourdhui-chargee-min"
    case projects = "projets"
    case cycles = "projets-cycles"
    case projectsCompact = "projets-min"
    /// Les projets archivés.
    case projectsArchived = "projets-archives"
    case detail = "fiche"
    case detailCompact = "fiche-min"
    /// Une étape qui nomme son décideur et ses verdicts (playbook inventé).
    case detailVerdicts = "fiche-verdicts"
    /// Le même playbook, après un verdict « À corriger » d’hier.
    case detailToFix = "fiche-a-corriger"
    /// Le même playbook en voie courte, à une étape qui prévoit ses outils.
    case detailTools = "fiche-outils"
    /// La fiche, panneau fermé.
    case detailBare = "fiche-sans-panneau"
    /// Le panneau fermé après l’ouverture, comme d’un clic sur son bouton.
    case detailClosing = "fiche-panneau-ferme"
    case week = "semaine"
    /// Une semaine passée : « Cette semaine » apparaît.
    case weekPast = "semaine-passee"
    case settings = "reglages"
    /// Réglages › Base sans base choisie.
    case settingsNoBase = "reglages-base-aucune"
    /// Réglages › Base, l’historique en pause sur un conflit, rien à déménager.
    case settingsBasePaused = "reglages-base-pause"
    case guides = "guides"
    case guidesCompact = "guides-min"
    /// Un guide par scène : `guide-playbooks`, `guide-projects`…
    case guideStart = "guide-start"
    case guideIsland = "guide-island"
    case guidePlaybooks = "guide-playbooks"
    case guideProjects = "guide-projects"
    case guideWriting = "guide-writing"
    case guideSharing = "guide-sharing"
    case guideBase = "guide-base"
    case guideLoops = "guide-loops"
    case guidePlaybooksCompact = "guide-playbooks-min"
    case catalogue = "catalogue"
    case catalogueCompact = "catalogue-min"
    /// Un modèle choisi dans « Vu avec ».
    case catalogueLens = "catalogue-vu-avec"
    /// Un texte cherché sans résultat.
    case catalogueSearch = "catalogue-recherche"
    case catalogueEntry = "catalogue-fiche"
    /// Le mur de classement, avec quelques outils déjà classés et le rappel ouvert.
    case catalogueSort = "catalogue-tri"
    case catalogueModel = "catalogue-modele"
    /// La Ruche à l’étape Build, un modèle choisi, une marque « Je l’ai », un doublon et des outils repliés.
    case catalogueShelf = "catalogue-etagere"
    /// Aucun projet suivi n’a de playbook ; la lecture de l’installation remise à plus tard.
    case catalogueNoProject = "catalogue-sans-projet"
    /// Une fiche et son bloc « Pour toi, ici », marquée « Je l’ai ».
    case catalogueCard = "catalogue-carte"
    /// Ta trousse d’après un inventaire inventé : une fiche dont le modèle n’a plus besoin, des listes illisibles.
    case catalogueKit = "catalogue-trousse"
    /// La lecture de l’installation pas encore demandée.
    case catalogueInvite = "catalogue-invitation"
    /// L’écran d’installation d’un paquet qui déclenche chaque signal ; un connecteur présent, un manquant, un facultatif.
    case package = "paquet-installation"
    /// Un paquet sans rien à signaler.
    case packageCalm = "paquet-installation-sobre"
    /// Une archive refusée.
    case packageError = "paquet-erreur"
    /// La mise à jour d’un paquet installé : remplacés, gardés, un à comparer, un ajouté, un retiré, du code changé.
    case packageUpdate = "paquet-mise-a-jour"
    /// Le même paquet, déjà à jour.
    case packageUpToDate = "paquet-a-jour"
    /// Une boucle par état de santé, sur sa fiche.
    case loopBlocked = "fiche-boucle-bloquee"
    case loopLate = "fiche-boucle-en-retard"
    case loopSilent = "fiche-boucle-muette"
    case loopNoLesson = "fiche-boucle-sans-lecon"
    case loopFine = "fiche-boucle-en-forme"
    /// « Ce que tu retiens de ce cycle ? », posée par « Nouveau cycle ».
    case loopLesson = "fiche-lecon"
    /// Les boucles dans Projets, en liste et en cycles.
    case loopProjects = "projets-boucles"
    case loopCycles = "projets-cycles-boucles"
    /// L’affiche d’un playbook, au repos, puis une étape survolée : seuls ses outils restent.
    case poster = "affiche"
    case posterStage = "affiche-etape"
    /// L’affiche d’un grand playbook : la feuille s’élargit, le parcours défile, les tuiles passent à la ligne.
    case posterWide = "affiche-large"

    /// La scène montre les boucles inventées en plus des projets ordinaires.
    var showsLoops: Bool {
      [.loopBlocked, .loopLate, .loopSilent, .loopNoLesson, .loopFine, .loopLesson, .loopProjects, .loopCycles]
        .contains(self)
    }

    /// La scène se regarde dans la fenêtre des Réglages ; les scènes de la base, sur leur seul volet.
    var isSettings: Bool { [.settings, .settingsNoBase, .settingsBasePaused].contains(self) }

    /// La journée chargée du fil.
    var isCrowded: Bool { [.todayCrowded, .todayProbe, .todayUnfolded, .todayCrowdedCompact].contains(self) }

    /// La scène se regarde dans la feuille posée sur l’Atelier.
    var isSheet: Bool {
      [.package, .packageCalm, .packageError, .packageUpdate, .packageUpToDate, .loopLesson, .poster, .posterStage,
       .posterWide]
        .contains(self)
    }
  }
}
#endif
