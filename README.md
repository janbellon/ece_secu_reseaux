# Challenge final - Securite Reseaux
# Tasks

## 🛡️ 1 - **Le Chemin de la Glace (Défensif)**

> Votre mission : fortifiez une infrastructure et cachez un flag CTF pour défier les attaquants.
> 
- [ ]  **Concevoir une infrastructure sécurisée**, avec segmentation réseau, politique de sécurité (firewall, accès, logs, monitoring...).
- [ ]  **Insérer volontairement une ou deux vulnérabilités** (choisies et documentées) dans un service (ex. SSH, FTP, Web, config, mot de passe, injection, etc.)
- [ ]  **Cacher le(s) flag(s) CTF** : Le flag doit être caché dans un endroit vulnérable de votre infrastructure. Il peut être dans un fichier non protégé, une page web, ou dans des données non chiffrées.  Le flag doit être clairement identifiable, sous la forme `flag{xxxxxxx}`

---

## 🔥 **2 – Le Chemin du Feu (Offensif)**

> Votre mission : découvrir et récupérer le flag CTF caché dans l’infrastructure.
> 
- [ ]  **Analyser le réseau** : Réaliser une **reconnaissance réseau** (nmap, enum4linux, gobuster, etc.)
- [ ]  **Explorer les services** : Identifier les services ouverts et leurs versions, chercher des failles dans les configurations.
- [ ]  **Exploiter les vulnérabilités** : Vous devez trouver un/des **flag(s) CTF caché** dans un fichier, une variable d’environnement, une page web, ou autre endroit vulnérable.
- [ ]  **Récupérer le flag** : Le flag doit être clairement identifiable, sous la forme `flag{xxxxxxx}`, et peut être dans des fichiers texte ou un script mal protégé.

---

## **⚔️ 3 – Le Chemin du Guerrier (Réponse à incident)**

> Votre mission : Mettre en place stratégie de remédiation
> 
- [ ]  Proposer un plan de continuité / reprise après incident
- [ ]  Mise en place d’alarmes (détections d’incidents)
