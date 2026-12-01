# Documentation du lab CTF securite reseaux

Cette documentation couvre les trois parties du projet.

1. [Conception de l'infrastructure](01-conception.md) - architecture, segmentation, pare-feu,
   monitoring et vulnerabilites volontaires.
2. [Plan d'attaque](02-attaque.md) - reconnaissance, exploration, exploitation et recuperation
   des flags.
3. [Reponse a incident](03-reponse-incident.md) - detection, plan de continuite / reprise et
   remediation.

## Schemas

Les schemas sont ecrits en Mermaid dans `docs/schemas/` et compiles en PNG avec `make schemas`.

- Topologie : `schemas/out/topologie.png`
- VLANs : `schemas/out/vlans.png`
- Flux pare-feu : `schemas/out/flux-firewall.png`
- Chaine d'attaque : `schemas/out/chaine-attaque.png`
- Monitoring : `schemas/out/monitoring.png`
