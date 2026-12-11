import Foundation

public extension PlaybookPrompt {
  /// Le prompt à coller à la fin d’une session Claude Code pour en garder le savoir-faire. Une seule règle de tri : ce
  /// que l’agent peut refaire seul devient une skill, ce qui demande une décision humaine devient une étape de
  /// playbook. L’agent propose d’abord son classement, et n’écrit que ce que la personne garde.
  ///
  /// `playbooks` et `skills` : les dossiers où écrire. `existing` : les playbooks déjà là, pour rattacher ce qu’il
  /// trouve à l’un d’eux plutôt que d’en créer un de plus.
  static func dissecting(playbooks: String, skills: String, existing: [Playbook]) -> String {
    let mine = existing.isEmpty
      ? "Je n’ai encore aucun playbook."
      : "Mes playbooks : " + existing.map { "\($0.title) (\($0.id).md)" }.joined(separator: ", ") + "."
    return """
    Décortique cette session pour Îlot : je veux garder chez moi le savoir-faire qu’elle contient, dans des fichiers \
    que n’importe quel agent pourra relire.

    1. Relis toute la session depuis le début. Si une partie a été résumée, dis-le et travaille avec ce qui reste.
    2. Classe ce qu’elle contient avec une seule règle : ce que l’agent peut refaire seul est un savoir-faire ; ce qui \
    demande une décision de ma part est une étape de playbook.
       - Savoir-faire : les enchaînements techniques, les réglages, les commandes, les versions qui ont marché.
       - Décisions : les moments où j’ai choisi, validé, refusé ou réorienté, et ce qui a fondé mon choix.
       - Responsabilités : les gestes que je dois faire moi-même (payer, créer un compte, accepter des conditions, \
    valider une mise en production, envoyer à un client).
       - Outils et modèles réellement utilisés, avec le rôle de chacun.
       - Pièges : ce qui a raté, et comment on s’en est sorti.
    3. Dis à quoi ça se rattache : un de mes playbooks, une variante de l’un d’eux pour un cas plus précis, ou un \
    nouveau playbook. \(mine)
    4. Montre-moi ce classement ici, sans rien écrire. Pour chaque élément, dis s’il est avéré dans la session ou \
    déduit par toi.
    5. Écris seulement ce que je garde, une fois que je te l’ai dit :
       - Une skill par savoir-faire, dans « \(skills)/<nom>/SKILL.md », au format Agent Skills :

         ---
         name: nom-en-minuscules-avec-tirets
         description: Ce qu’elle fait et quand s’en servir, en une ou deux phrases.
         ---

         Puis les étapes, les commandes, les réglages et les pièges. Garde seulement ce qu’un modèle ne sait pas \
    déjà, en moins de 500 lignes.
       - Un playbook, nouveau ou variante, dans « \(playbooks) ». Relis d’abord un de mes playbooks pour en reprendre \
    le format exact (# Titre, puis une section ## par étape avec fichiers:, sortie:, prompt: et outils:). Une \
    variante porte le nom du playbook d’origine suivi du cas (developpement-saas.md) et le dit dans sa ligne source:. \
    Ne modifie jamais un playbook existant : propose-moi le changement ici.
       - Dans une étape, un outil qui engage de l’argent porte l’étiquette « (engage de l’argent) » dans outils:, et \
    la sortie: dit qui fait le geste.
    6. Ni secret, ni clé, ni mot de passe, ni donnée personnelle dans ce que tu écris. Remplace les noms de clients \
    par « Client A », « Client B ».
    """
  }
}
