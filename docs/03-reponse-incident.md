# Partie 3 - Reponse a incident

## Detection

La stack de monitoring detecte chaque phase de l'attaque. Les regles d'alerte sont provisionnees
dans `lab/monitoring/grafana/provisioning/alerting/rules.yaml` et visibles dans Grafana (section
Alerting). Le tableau de bord `CTF - Securite / Detection` affiche les memes signaux.

| Phase d'attaque | Signal | Alerte |
|-----------------|--------|--------|
| Reconnaissance (nmap, enum) | pic de reponses HTTP 404 | Scan ou enumeration du serveur web |
| Exploitation web (traversal) | motif `..` dans les acces nginx | Tentative de path traversal |
| Chaine d'appro (backdoor) | telechargement de `apt-helper_1.0_all.deb` | Telechargement du paquet backdoore |
| Acces initial (bastion) | echecs d'authentification SSH | Force brute SSH sur le bastion |

Toutes les sources envoient leurs logs en syslog vers Alloy, qui les transmet a Loki. Les requetes
LogQL utilisees par les alertes comptent les evenements sur une fenetre de 5 minutes.

## Plan de continuite et de reprise (PCA / PRA)

### Continuite (PCA)

- Segmentation : la DMZ est isolee des VLANs users et admin par le pare-feu. Une compromission du
  serveur web ne donne pas acces direct a la supervision.
- Redondance applicative : les services exposes (web, bastion) peuvent etre redeployes a l'identique
  depuis les images du depot (`make build`), ce qui garantit un retour a un etat connu.
- Sauvegarde de configuration : les configurations (VyOS, nginx, monitoring) sont versionnees dans le
  depot Git. La configuration est l'infrastructure (Infrastructure as Code).

### Reprise (PRA)

Procedure de remise en service apres incident :

1. Isoler le noeud compromis (couper son port OVS ou le VLAN concerne).
2. Detruire et reconstruire l'environnement : `make destroy && make deploy`.
3. Restaurer les configurations saines depuis Git.
4. Rejouer les scripts d'attaque pour verifier que les failles sont corrigees.
5. Verifier dans Grafana que les alertes ne se declenchent plus.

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

- Signer le depot (GPG) et verifier les signatures cote clients.
- Controler l'integrite des paquets (hash connus, chaine de build maitrisee).
- Restreindre l'acces au depot et activer la journalisation des telechargements.

### V3 - Bastion SSH

- Supprimer les mots de passe faibles et interdire la reutilisation ; preferer les cles SSH.
- Desactiver l'authentification par mot de passe (`PasswordAuthentication no`).
- Supprimer la regle sudo dangereuse : ne jamais autoriser `find` (ni tout binaire permettant
  `-exec`/un shell) en NOPASSWD. Appliquer le moindre privilege.
- Mettre en place fail2ban ou un equivalent contre la force brute.

## Ameliorations possibles

- Ajouter un Alertmanager ou un canal de notification reel (mail, webhook actif).
- Collecter des metriques systeme (node_exporter) sur chaque noeud vers Mimir.
- Ajouter des regles de pare-feu de journalisation plus fines par service.
