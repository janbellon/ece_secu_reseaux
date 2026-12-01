# Partie 3 - Reponse a incident

## Detection

Les regles d'alerte sont provisionnees dans
`lab/monitoring/grafana/provisioning/alerting/rules.yaml` et visibles dans Grafana (section
Alerting). Le tableau de bord `CTF - Securite / Detection` affiche les memes signaux.

| Phase d'attaque | Signal | Alerte |
|-----------------|--------|--------|
| Reconnaissance (nmap) | pic de paquets rejetes par VyOS | Pic de flux rejetes par le pare-feu |
| Reconnaissance (enum web) | plus de 10 reponses HTTP 4xx en 5 min | Scan ou enumeration du serveur web |
| Exploitation web (traversal) | `..` ou forme encodee (`%2e%2e`...) dans les acces nginx | Tentative de path traversal |
| Chaine d'appro (backdoor) | telechargement de `apt-helper_1.0_all.deb` | Telechargement du paquet backdoore |
| Acces initial (bastion) | `Accepted password for` dans les logs sshd | Connexion SSH par mot de passe |
| Acces initial (force brute) | echecs d'authentification SSH | Force brute SSH sur le bastion |
| Elevation de privileges | `USER=root ; COMMAND=` dans les logs sudo | Commande sudo executee en root |

Toutes les sources (nginx, HAProxy, bastion, VyOS) envoient leurs logs en syslog vers Alloy, qui
les transmet a Loki. nginx journalise l'adresse du vrai client transmise par HAProxy
(`X-Forwarded-For`), ce qui garde les alertes web exploitables derriere le load balancer. Les requetes
LogQL comptent les evenements sur une fenetre de 5 minutes. Une erreur d'evaluation (Loki
indisponible) place la regle en erreur au lieu de la laisser au vert.

Les notifications partent vers un webhook volontairement factice : les alertes se consultent dans
Grafana.

## Plan de continuite et de reprise (PCA / PRA)

### Continuite (PCA)

- Segmentation : la DMZ est isolee des VLANs users et admin par le pare-feu ; elle ne peut joindre
  que le port syslog d'Alloy. Le reseau de gestion containerlab est coupe ou filtre dans chaque
  noeud, donc une compromission du serveur web ou du bastion ne donne pas acces a la supervision.
- Conservation des preuves : Loki et Mimir stockent dans `lab/data/`, qui survit a la destruction
  du lab (retention 72 h).
- Redondance applicative : les services exposes (web, bastion) peuvent etre redeployes a l'identique
  depuis les images du depot (`make build`), ce qui garantit un retour a un etat connu.
- Sauvegarde de configuration : les configurations (VyOS, nginx, monitoring) sont versionnees dans le
  depot Git. La configuration est l'infrastructure (Infrastructure as Code).

### Reprise (PRA)

Procedure de remise en service apres incident :

1. Isoler le noeud compromis (couper son port OVS ou le VLAN concerne).
2. Exporter les logs utiles depuis Grafana / Loki (ils restent dans `lab/data/`).
3. Detruire et reconstruire l'environnement : `make destroy && make deploy`.
4. Restaurer les configurations saines depuis Git.
5. Rejouer les scripts d'attaque pour verifier que les failles sont corrigees.
6. Verifier dans Grafana que les alertes ne se declenchent plus.

Un simple redemarrage de noeud (`podman restart`) fait perdre son adresse IP et ses filtres, poses
depuis l'hote : relancer `make post-deploy`, qui est idempotent.

Objectifs indicatifs : RTO (temps de reprise) de l'ordre de quelques minutes grace au redeploiement
automatise ; RPO (perte de donnees) nul pour la configuration (versionnee).

## Remediation par vulnerabilite

### V1 - Path traversal nginx

- Corriger la directive : faire correspondre le slash du `location` et de l'`alias`, ou utiliser
  `root` au lieu d'`alias`.

```
location /files/ {
    alias /var/www/files/;
}
```

- Desactiver `autoindex` sur les repertoires sensibles.
- Ne jamais stocker de secret dans ou a cote de la racine web.

### V2 - Depot apt backdoore

- Le depot est deja signe (GPG) et les clients verifient la signature, mais cela ne suffit pas :
  la signature est produite par la chaine de build compromise. Il faut proteger la cle de
  signature (hors du serveur de build, idealement sur HSM) et rendre les builds reproductibles.
- Controler l'integrite des paquets (hash connus, revue des scripts de maintenance `postinst`).
- Restreindre l'acces au depot et activer la journalisation des telechargements.

### V3 - Bastion SSH

- Supprimer les mots de passe faibles et interdire la reutilisation ; preferer les cles SSH.
- Desactiver l'authentification par mot de passe (`PasswordAuthentication no`).
- Supprimer la regle sudo dangereuse : ne jamais autoriser `find` (ni tout binaire permettant
  `-exec`/un shell) en NOPASSWD. Appliquer le moindre privilege.
- Mettre en place fail2ban ou un equivalent contre la force brute.

## Ameliorations possibles

- Ajouter un canal de notification reel (mail, webhook actif).
- Collecter des metriques par noeud (node_exporter) en plus de celles de l'hote.
- Ajouter des regles de pare-feu de journalisation plus fines par service.
