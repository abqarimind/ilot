# Mon playbook
source: à compléter : qui a écrit cette méthode

Décris ici ta façon de travailler en deux ou trois phrases : elle est rappelée à l’agent à chaque étape. Puis réécris les étapes ci-dessous avec les mots de ton métier ; tu peux en ajouter, en retirer, les renommer. Les étapes marquées « voie: courte » suffisent pour un petit projet.

## Cadrer
voie: courte
fichiers: mon-playbook-cadrage.md
sortie: La personne qui porte la demande a signé le cadrage : problème, résultat attendu, périmètre et interdits.
prompt: Pose-moi tes questions une à la fois sur ce que je veux obtenir. Puis rédige mon-playbook-cadrage.md : problème, résultat attendu, personnes concernées, périmètre, ce qui est interdit, questions ouvertes. Ne commence rien d’autre avant que je l’aie signé.

## Réunir les preuves
fichiers: mon-playbook-preuves.md
sortie: Chaque affirmation à venir pourra s’appuyer sur une source datée du registre, et les manques sont signalés.
prompt: Lis mon-playbook-cadrage.md. Rassemble les sources utiles et tiens le registre des preuves : pour chacune, la source, la date, ce qu’elle établit et son degré de certitude. Signale ce qui manque ; n’invente aucune source.

## Produire
voie: courte
fichiers: mon-playbook-brouillons.md
sortie: Les brouillons couvrent tout le cadrage, et chaque affirmation renvoie au registre des preuves.
prompt: Lis mon-playbook-cadrage.md, puis mon-playbook-preuves.md s’il existe. Écris les brouillons dans mon-playbook-brouillons.md : c’est le seul fichier où tu rédiges. Rattache chaque affirmation à une preuve, et ne touche jamais à la version approuvée.

## Décider
fichiers: mon-playbook-decisions.md
sortie: Chaque choix ouvert est tranché et noté au journal, avec qui l’a pris et pourquoi.
prompt: Lis mon-playbook-brouillons.md. Liste les choix encore ouverts, avec pour chacun les options et leurs conséquences. Note dans mon-playbook-decisions.md chaque décision que je prends : sa date, qui l’a prise et pourquoi. Ne tranche rien toi-même.

## Contrôler
verdicts: Conforme, À corriger, Arbitrage requis
voie: courte
fichiers: mon-playbook-controle.md
sortie: Chaque pièce a un verdict, au regard du cadrage, des preuves et du journal des décisions.
prompt: Lis mon-playbook-cadrage.md et mon-playbook-brouillons.md, puis mon-playbook-preuves.md et mon-playbook-decisions.md s’ils existent. Contrôle chaque pièce : respect du cadrage et de ses interdits, appui sur une preuve, accord avec les décisions. Note dans mon-playbook-controle.md un verdict par pièce : conforme, à corriger ou arbitrage requis. Ne corrige rien sans me le dire.

## Approuver
décideur: La personne qui signe
voie: courte
fichiers: mon-playbook-version-approuvee.md
sortie: La personne qui signe a relu la version finale et l’approuve.
prompt: Lis mon-playbook-controle.md. Présente à la personne qui signe ce qui part, le verdict du contrôle et les points à relire. Tu ne changes rien toi-même : une fois la version signée, dépose-la telle quelle dans mon-playbook-version-approuvee.md, puis n’y écris plus jamais. Ne publie, n’envoie et ne paie rien.

## Tirer les leçons
porte: aucune
fichiers: mon-playbook-lecons.md
prompt: Lis mon-playbook-decisions.md et mon-playbook-controle.md. Note dans mon-playbook-lecons.md ce qui a marché, ce qui a coincé et ce qu’il faut changer dans la méthode. Puis propose, en brouillon, le cadrage du cycle suivant : c’est la personne qui porte la demande qui le signera.
