# TP6 - DMZ avec reverse proxy Nginx (WordPress et Nextcloud)

**Auteur :** Youcef Yousfi - STRI 5A, UPSSITECH
**Enseignant :** Fabrice Crasnier
**UE :** Sécurité des systèmes et des composants

## Sommaire

1. [Objectif](#1-objectif)
2. [Adaptation de l'environnement](#2-adaptation-de-lenvironnement)
3. [Architecture et plan d'adressage](#3-architecture-et-plan-dadressage)
4. [Choix d'architecture et de sécurité](#4-choix-darchitecture-et-de-sécurité)
5. [Mise en œuvre](#5-mise-en-œuvre)
6. [Matrice de flux, tests et preuves](#6-matrice-de-flux-tests-et-preuves)
7. [Problèmes rencontrés](#7-problèmes-rencontrés)
8. [Réponses aux questions de l'énoncé](#8-réponses-aux-questions-de-lénoncé)
9. [Limites et pistes d'amélioration](#9-limites-et-pistes-damélioration)
10. [Contenu du dépôt](#10-contenu-du-dépôt)

---

## 1. Objectif

À partir du routeur réalisé au TP5, construire une architecture de type **DMZ** dans laquelle :

- un **reverse proxy Nginx** est le **seul point d'entrée** depuis le réseau de la salle ;
- deux **services internes**, **WordPress** et **Nextcloud**, sont publiés à travers ce proxy et ne sont jamais joignables directement ;
- le routeur assure le **routage**, la **translation d'adresses (NAT / DNAT)** et le **filtrage** des flux ;
- les **accès autorisés et interdits** sont vérifiés, avant et après durcissement du filtrage.

### Note pédagogique : intérêt et limites de la virtualisation

Comme pour le TP5, le TP a été réalisé sur des machines virtuelles, en l'absence de Raspberry Pi. Les objectifs restent les mêmes : construire une architecture où un seul service est exposé à l'extérieur, publier des applications internes derrière un reverse proxy, et maîtriser les flux par le routage, la translation d'adresses et le filtrage.

La virtualisation permet de faire tourner simultanément les cinq machines de l'architecture, ce qui exigerait plusieurs Raspberry Pi et deux binômes. Elle facilite aussi l'expérimentation du filtrage : un instantané pris avant le durcissement permettait de revenir en arrière après une règle trop restrictive, et la faille de la configuration initiale a pu être démontrée puis corrigée sans risque.

En revanche, la couche physique et les contraintes du matériel embarqué ne sont pas couvertes. Héberger Nextcloud ou WordPress sur un Raspberry Pi pose des questions de performances, de stockage sur carte SD et de temps de démarrage que les VM masquent. Le point d'accès Wi-Fi du routeur reste également hors du périmètre.

## 2. Adaptation de l'environnement

| Composant de l'énoncé | Composant utilisé | Adresse | Rôle |
|---|---|---|---|
| Réseau de la salle 192.168.100.0/24 | Réseau de la Livebox 192.168.1.0/24 | - | Réseau « extérieur » |
| Passerelle de la salle 192.168.100.254 | Livebox | 192.168.1.1 | Accès Internet |
| PC de la salle | PC Windows 11 hôte (PowerShell, navigateur) et iPhone sur le Wi-Fi de la Livebox | 192.168.1.25 / 192.168.1.x | Clients externes |
| Routeur RPi G1 (TP5), `eth1` = 192.168.100.20 | VM `rt-ssir`, Debian 13, `enp0s3` | 192.168.1.27 ; `br0` 192.168.51.1 | Routage, NAT, DNAT, filtrage |
| Raspberry DMZ (Nginx) | VM `dmz-nginx`, Debian 13, 1 Go | 192.168.51.10 | Reverse proxy |
| Serveur Web interne (VM G1) | VM `web-wp`, Debian 13, 1 Go - Apache, PHP 8.4, MariaDB, WordPress 7.2 | 192.168.51.20 | Service interne |
| Serveur de fichiers (VM G2) | VM `nas-nc`, Debian 13, 2 Go - Apache, PHP 8.4, MariaDB, Nextcloud 35.0.4 | 192.168.51.30 | Service interne |
| Switch et câbles du réseau SSIR | Réseau interne VirtualBox `lan-ssir` | 192.168.51.0/24 | LAN du TP5 |
| PC du réseau SSIR | VM `client-ssir` | 192.168.51.50 | Tests depuis l'intérieur |
| Deux binômes (G1 et G2) | Réalisation par une seule personne | - | - |
| Administration SSH | WSL (Ubuntu) sur le PC hôte, rebond par le routeur (`ssh -J`) | - | Clés SSH sur toutes les VM |

Les trois serveurs ont été obtenus par **clonage intégral** de la VM modèle `debian-base`, avec régénération des adresses MAC, des clés SSH et de l'identifiant de machine ([`identite_serveur.sh`](scripts/identite_serveur.sh)).

## 3. Architecture et plan d'adressage

### Schéma réseau : zones, équipements, services et flux

```mermaid
flowchart TB
    subgraph SALLE["Zone salle (non fiable) - LAN Livebox 192.168.1.0/24"]
        direction LR
        PC["PC Windows<br/>192.168.1.25"]
        IPH["iPhone<br/>192.168.1.x"]
        BOX["Livebox<br/>192.168.1.1"]
    end

    subgraph RT["rt-ssir - routeur et pare-feu"]
        WAN["enp0s3 (rôle eth1)<br/>192.168.1.27"]
        FW["DNAT tcp/80 vers 192.168.51.10<br/>FORWARD : politique DROP<br/>MASQUERADE en sortie"]
        BR["br0 - 192.168.51.1<br/>dnsmasq DHCP et DNS"]
    end

    subgraph SSIR["LAN SSIR G1 - 192.168.51.0/24 (réseau interne lan-ssir)"]
        subgraph DMZ["Zone DMZ (exposée)"]
            PX["dmz-nginx - 192.168.51.10<br/>Nginx reverse proxy :80"]
        end
        subgraph INT["Zone interne (protégée)"]
            WP["web-wp - 192.168.51.20<br/>Apache + WordPress"]
            NC["nas-nc - 192.168.51.30<br/>Apache + Nextcloud"]
            CLI["client-ssir - 192.168.51.50"]
        end
    end

    PC -->|"HTTP 80 vers 192.168.1.27"| WAN
    IPH -->|"HTTP 80 vers 192.168.1.27"| WAN
    WAN --> FW --> BR
    BR -->|"autorisé : tcp/80"| PX
    PX -->|"/ vers :80"| WP
    PX -->|"/nextcloud/ vers :80"| NC
    PC -. "interdit : accès direct<br/>(journalisé FWD-DROP)" .-x WP
    PC -. "interdit : SSH direct" .-x NC
    CLI -->|"sortie autorisée (NAT)"| BR
    BOX --- WAN
```

### Chemin d'une requête depuis la salle

```mermaid
sequenceDiagram
    participant S as PC salle 192.168.1.25
    participant R as rt-ssir 192.168.1.27
    participant P as dmz-nginx 192.168.51.10
    participant W as web-wp 192.168.51.20

    S->>R: GET http://192.168.1.27/
    Note over R: PREROUTING : DNAT vers 192.168.51.10:80<br/>(destination = le routeur lui-même)
    Note over R: FORWARD : enp0s3 vers br0, tcp/80, NEW vers 192.168.51.10 : ACCEPT
    R->>P: GET / (source 192.168.1.25 conservée)
    Note over P: location / : proxy_pass http://192.168.51.20
    P->>W: GET / (source 192.168.51.10, en-tête X-Forwarded-For 192.168.1.25)
    W-->>P: 200 page WordPress
    P-->>R: 200
    Note over R: conntrack : retour autorisé (ESTABLISHED), source réécrite en 192.168.1.27
    R-->>S: 200 page WordPress
```

### Plan d'adressage

| Machine | Interface | Adresse | Obtention | Zone |
|---|---|---|---|---|
| Livebox | LAN | 192.168.1.1/24 | Fixe | Salle |
| PC Windows | Ethernet 2 | 192.168.1.25/24 | DHCP Livebox | Salle |
| rt-ssir | enp0s3 (rôle eth1) | 192.168.1.27/24 | DHCP Livebox | Frontière |
| rt-ssir | br0 | 192.168.51.1/24 | Statique | Frontière |
| dmz-nginx | enp0s3 | 192.168.51.10/24 | Statique (`/etc/network/interfaces`) | DMZ |
| web-wp | enp0s3 | 192.168.51.20/24 | Statique | Interne |
| nas-nc | enp0s3 | 192.168.51.30/24 | Statique | Interne |
| client-ssir | enp0s3 | 192.168.51.50/24 | Bail statique dnsmasq | Interne |

### Services publiés

| URL publique (salle) | Traitée par | Transmise à |
|---|---|---|
| `http://192.168.1.27/ping` | Nginx directement | - (réponse de test) |
| `http://192.168.1.27/` | Nginx, `location /` | WordPress, `http://192.168.51.20` |
| `http://192.168.1.27/nextcloud/` | Nginx, `location /nextcloud/` | Nextcloud, `http://192.168.51.30/nextcloud/` |

## 4. Choix d'architecture et de sécurité

| Choix | Justification |
|---|---|
| **Un seul point d'entrée : le reverse proxy** | Les serveurs applicatifs ne sont jamais exposés. Le proxy centralise les journaux, masque la topologie interne et pourra porter le TLS et le filtrage HTTP. |
| **Deux services sur un même proxy, par chemin** (`/` et `/nextcloud/`) | Une seule adresse et un seul port publiés (variante « second service à une URL » de l'énoncé). Nextcloud est servi sous le même chemin côté serveur, ce qui évite toute réécriture d'URL. |
| **DNAT limité au trafic destiné au routeur** (`-m addrtype --dst-type LOCAL`) | Seul `http://192.168.1.27` est redirigé. La première version, sans cette condition, redirigeait tout le port 80 traversant le routeur (voir section 7). |
| **Politique FORWARD à DROP** | Tout transit est interdit par défaut ; seuls trois flux sont autorisés (sortie du LAN, retours établis, HTTP vers le proxy). C'est le principe du moindre privilège. |
| **Journalisation des refus** (`LOG`, préfixe `FWD-DROP:`, limité à 5/min) | Traçabilité des tentatives bloquées, sans risque de saturer les journaux. |
| **Persistance dans `nat-ssir.sh` + service systemd** | Filtrage, NAT et DNAT réappliqués à chaque démarrage ; fonction `ajoute` idempotente (`iptables -C` avant `-A`). |
| **Adresses fixes sur les serveurs** | Cibles stables pour le DNAT, le `proxy_pass` et le filtrage. Choisies hors de la plage DHCP (.100 à .150). |
| **`trusted_domains` et `trusted_proxies` dans Nextcloud** | Nextcloud n'accepte que les noms connus (192.168.51.30, 192.168.1.27) et fait confiance au seul proxy 192.168.51.10 pour l'en-tête `X-Forwarded-For`. |
| **URL WordPress = adresse publique** (`http://192.168.1.27`) | Les liens générés par WordPress pointent vers l'entrée publique, jamais vers l'adresse interne. |
| **Données Nextcloud hors du dossier web** (`/srv/nextcloud-data`) | Les fichiers des utilisateurs ne peuvent pas être servis directement par Apache, même en cas d'erreur de configuration. |
| **Base de données et utilisateur dédiés par application** (`wpuser`, `ncuser`) | Chaque application n'a de droits que sur sa propre base. |
| **Contrôle d'intégrité** (`sha256sum`, hash MD5 vérifié par WP-CLI) | Les archives logicielles téléchargées sont vérifiées avant installation. |
| **Mots de passe saisis au clavier** (`read -s`, `--prompt`) | Aucun mot de passe n'apparaît dans les scripts ni dans l'historique du shell. Les sorties de commandes publiées sont masquées. |
| **Administration par SSH avec clé et rebond** (`ssh -J` via le routeur) | Les serveurs internes restent sans route depuis la salle ; seul le routeur sert de bastion d'administration. |

## 5. Mise en œuvre

Les fichiers complets sont dans [`configs/`](configs/). Toutes les commandes ont été exécutées en SSH depuis WSL.

### 5.1 Création des trois serveurs

1. Clonage intégral de `debian-base` dans VirtualBox (nouvelles adresses MAC), carte réseau en réseau interne `lan-ssir`.
2. Au premier démarrage, adresse provisoire reçue du DHCP du routeur (192.168.51.114, .100, .126).
3. Connexion par rebond : `ssh -J ssir@192.168.1.27 ssir@192.168.51.1xx`.
4. Identité et adresse fixe : [`identite_serveur.sh`](scripts/identite_serveur.sh) (nom, clés SSH, machine-id, [`/etc/network/interfaces`](configs/dmz-nginx/interfaces), [`/etc/resolv.conf`](configs/commun/resolv.conf)).
5. Copie de la clé SSH : `ssh-copy-id -o ProxyJump=ssir@192.168.1.27 ssir@192.168.51.10`.

### 5.2 Reverse proxy (`dmz-nginx`)

```bash
sudo apt install -y nginx curl
sudo rm -f /etc/nginx/sites-enabled/default
sudo ln -s /etc/nginx/sites-available/ssir_proxy.conf /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx
```

Configuration : [`ssir_proxy.conf`](configs/dmz-nginx/ssir_proxy.conf). Le site par défaut est supprimé pour que seule cette configuration réponde.

### 5.3 WordPress (`web-wp`)

Apache, PHP 8.4, MariaDB, puis WordPress installé en ligne de commande avec WP-CLI : [`installation_wordpress.sh`](configs/web-wp/installation_wordpress.sh). Page de test de l'énoncé : [`ssir.html`](configs/web-wp/ssir.html).

### 5.4 Nextcloud (`nas-nc`)

Apache, PHP 8.4, MariaDB, archive officielle vérifiée par SHA-256, installation par `occ` : [`installation_nextcloud.sh`](configs/nas-nc/installation_nextcloud.sh), [`nextcloud-apache.conf`](configs/nas-nc/nextcloud-apache.conf).

### 5.5 Publication et filtrage (`rt-ssir`)

Version finale de [`nat-ssir.sh`](configs/rt-ssir/nat-ssir.sh), lancée au démarrage par [`nat-ssir.service`](configs/rt-ssir/nat-ssir.service) :

```bash
iptables -P FORWARD DROP
# Sortie du LAN et retours
ajoute filter FORWARD -i br0 -o enp0s3 -m conntrack --ctstate NEW,ESTABLISHED,RELATED -j ACCEPT
ajoute filter FORWARD -i enp0s3 -o br0 -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
# La salle ne joint que le reverse proxy, en HTTP
ajoute filter FORWARD -i enp0s3 -o br0 -p tcp -d 192.168.51.10 --dport 80 -m conntrack --ctstate NEW -j ACCEPT
# Journalisation des refus
ajoute filter FORWARD -m limit --limit 5/min -j LOG --log-prefix "FWD-DROP: " --log-level 4
# NAT
ajoute nat POSTROUTING -o enp0s3 -j MASQUERADE
ajoute nat PREROUTING -i enp0s3 -p tcp --dport 80 -m addrtype --dst-type LOCAL -j DNAT --to-destination 192.168.51.10:80
```

La mise en place s'est faite en deux temps, comme le propose l'énoncé :

1. **DNAT avec politique FORWARD à ACCEPT** : publication fonctionnelle, mais faille démontrée (section 6).
2. **Durcissement** : politique à DROP, flux strictement nécessaires, refus journalisés, DNAT restreint.

Un instantané VirtualBox « avant durcissement » a été pris sur `rt-ssir` avant la seconde étape.

## 6. Matrice de flux, tests et preuves

### Matrice de flux (politique finale)

| # | Source | Destination | Service | Décision | Règle |
|---|---|---|---|---|---|
| F1 | Salle (192.168.1.0/24) | Routeur 192.168.1.27 | TCP 80 | **Autorisé**, redirigé vers le proxy | DNAT + FORWARD règle 3 |
| F2 | Reverse proxy 192.168.51.10 | web-wp 192.168.51.20 | TCP 80 | **Autorisé** | Même réseau, commuté par br0 |
| F3 | Reverse proxy 192.168.51.10 | nas-nc 192.168.51.30 | TCP 80 | **Autorisé** | Même réseau, commuté par br0 |
| F4 | LAN SSIR 192.168.51.0/24 | Salle / Internet | Tous | **Autorisé** (NAT) | FORWARD règle 1 + MASQUERADE |
| F5 | Salle / Internet | LAN SSIR | Retours de connexions établies | **Autorisé** | FORWARD règle 2 |
| F6 | Salle | web-wp 192.168.51.20 | TCP 80 (direct) | **Interdit** | Politique DROP |
| F7 | Salle | nas-nc 192.168.51.30 | TCP 22, 80 (direct) | **Interdit** | Politique DROP |
| F8 | Salle | dmz-nginx 192.168.51.10 | Autre que TCP 80 (ex. SSH) | **Interdit** | Politique DROP |
| F9 | Salle | LAN SSIR | ICMP, NetBIOS, tout autre flux | **Interdit**, journalisé | Politique DROP + LOG |

### Tests réalisés

Les références C (captures) et J (journaux) renvoient à [`preuves/PREUVES.md`](preuves/PREUVES.md).

| # | Test | Résultat | Statut | Preuves |
|---|---|---|---|---|
| T1 | Trois serveurs : nom, adresse fixe, clé SSH | dmz-nginx .10, web-wp .20, nas-nc .30 | ✅ | C01-C03, J01 |
| T2 | DNS des serveurs après passage en adresse fixe | Échec, puis corrigé et persistant | ✅ après correction | J02 |
| T3 | Nginx joignable depuis le routeur | `Welcome to nginx!` | ✅ | J03 |
| T4 | WordPress installé et joignable depuis le routeur | `<title>WordPress SSIR G1</title>` | ✅ | J04 |
| T5 | Nextcloud installé | `"installed":true`, version 35.0.4 | ✅ | J05, J06 |
| T6 | Reverse proxy : `/ping`, `/`, `/ssir.html`, `/nextcloud/` | Les quatre réponses attendues | ✅ | J07 |
| T7 | Les serveurs ne voient que le proxy | Source `192.168.51.10` dans le journal Apache | ✅ | J08 |
| T8 | Publication vers la salle (DNAT) | `/ping`, page de test et Nextcloud depuis PowerShell | ✅ | J09, J10 |
| T9 | Navigateur et iPhone depuis la salle | WordPress (accueil, tableau de bord), Nextcloud (connexion, tableau de bord) | ✅ | C10-C14 |
| T10 | Le proxy voit le vrai client | Source `192.168.1.25` dans le journal Nginx | ✅ | J11 |
| T11 | Accès direct sans route | Échec (absence de routage) | ✅ attendu | J12 |
| T12 | **Faille** : accès direct avec route, FORWARD = ACCEPT | SSH vers 192.168.51.30 **accessible** | ❌ faille démontrée | J13 |
| T13 | Durcissement appliqué | Politique DROP, 3 ACCEPT + LOG | ✅ | J14 |
| T14 | DNAT trop large détecté et corrigé | `ADDRTYPE match dst-type LOCAL` | ✅ après correction | J15 |
| T15 | **Accès interdits** après durcissement (avec route) | 192.168.51.20:80 et 192.168.51.30:22 : **False** | ✅ | J16 |
| T16 | **Accès autorisés** après durcissement | `/ping`, WordPress, Nextcloud via le proxy ; sortie du LAN | ✅ | J16, C20 |
| T17 | Refus journalisés | Lignes `FWD-DROP` (ICMP, SSH, NetBIOS), 24 paquets refusés | ✅ | J17 |
| T18 | Persistance après redémarrage du routeur | Politique DROP, règles et DNAT restaurés | ✅ | J18 |
| T19 | Instantanés « TP6 OK » | Cinq VM | ✅ | C30a-C30e |

Le script [`test_acces_dmz.ps1`](scripts/test_acces_dmz.ps1) rejoue l'ensemble de la matrice depuis Windows et indique pour chaque flux s'il est conforme (`-AvecRoute` pour simuler l'attaquant).

## 7. Problèmes rencontrés

| # | Problème | Cause | Solution |
|---|---|---|---|
| 1 | Plus de résolution DNS sur les serveurs après le passage en adresse fixe | Au redémarrage, `dhcpcd` a relâché le bail provisoire et vidé `/etc/resolv.conf` (seuls les commentaires « Generated by dhcpcd » restaient) | `nameserver 192.168.51.1` écrit dans `/etc/resolv.conf` ; persistance vérifiée après redémarrage (J02) |
| 2 | `curl : commande introuvable` sur le routeur | Paquet non installé au TP5 | `sudo apt install -y curl` |
| 3 | Décompression de Nextcloud impossible : « Aucun espace disponible » | Sous Debian 13, `/tmp` est un **tmpfs en RAM** (environ 1 Go sur une VM de 2 Go), trop petit pour l'archive et ses 849 Mo de fichiers | Téléchargement dans `/var/tmp` et décompression directe dans `/var/www/html` (J05) |
| 4 | Mot de passe d'administration WordPress faible, affiché en clair par WP-CLI | Saisie de démonstration | Masqué dans les preuves ; à remplacer par un mot de passe robuste (`wp user update admin-ssir --prompt=user_pass`) |
| 5 | Échec de connexion à WordPress avec `ssir` | Confusion entre le compte Linux et le compte WordPress | Connexion avec `admin-ssir` |
| 6 | **DNAT trop large** : après durcissement, `192.168.51.20:80` restait joignable | La règle redirigeait **tout** le trafic TCP/80 entrant par `enp0s3`, quelle que soit sa destination, vers le proxy | Condition `-m addrtype --dst-type LOCAL` : seul le trafic adressé au routeur est redirigé (J15) |
| 7 | Routeur injoignable (« No route to host ») et connexion console refusée après une mise en veille du PC | La veille a interrompu le pont VirtualBox sur la carte USB Ethernet ; clavier de la console désynchronisé | Arrêt propre puis redémarrage de `rt-ssir`, connexion par SSH avec clé ; configuration intacte grâce à la persistance |
| 8 | Messages `watchdog: BUG: soft lockup` dans les consoles | VM figées pendant la veille de l'hôte | Sans conséquence |

## 8. Réponses aux questions de l'énoncé

**1. Pourquoi parle-t-on de DMZ ? Quelle différence entre exposer directement 192.168.51.20 et passer par un reverse proxy ?**

La DMZ est la zone qui reçoit le trafic de l'extérieur, isolée de la zone interne qu'elle protège. Ici, seul le proxy 192.168.51.10 est joignable depuis la salle. Exposer directement 192.168.51.20 mettrait le serveur applicatif (Apache, PHP, WordPress et sa base) au contact de l'extérieur, avec toute sa surface d'attaque. Avec le proxy, l'extérieur ne dialogue qu'avec Nginx, qui ne relaie que les chemins prévus, journalise les accès et masque les adresses internes (J08 : WordPress ne voit que 192.168.51.10).

**2. Que se passe-t-il avec FORWARD à DROP ? Quelles règles minimales garder ?**

Tout transit est refusé, y compris la sortie du LAN : sans règle, les serveurs ne pourraient plus faire leurs mises à jour. Les règles minimales retenues sont :

- LAN vers salle : `-i br0 -o enp0s3 ... NEW,ESTABLISHED,RELATED -j ACCEPT` ;
- retours vers le LAN : `-i enp0s3 -o br0 ... ESTABLISHED,RELATED -j ACCEPT` ;
- salle vers DMZ, port 80 seulement : `-i enp0s3 -o br0 -p tcp -d 192.168.51.10 --dport 80 ... NEW -j ACCEPT`.

**3. Avantages d'un reverse proxy ? Limiter les méthodes HTTP ? Imposer HTTPS ?**

Le proxy centralise les journaux (J11), sert de terminaison TLS, filtre les requêtes, peut mettre en cache et limiter le débit, et masque la topologie interne. Pour limiter les méthodes : `limit_except GET POST HEAD { deny all; }` dans chaque `location`. Pour HTTPS : un bloc `listen 443 ssl` avec certificat (autorité interne comme au TP2), une redirection `return 301 https://$host$request_uri;` sur le port 80, et le DNAT du port 443 sur le routeur à la place du port 80.

**4. Publier un second service (192.168.51.30) à une URL dédiée ?**

C'est ce qui a été réalisé : `location /nextcloud/ { proxy_pass http://192.168.51.30; }`. Nextcloud étant installé sous `/nextcloud` sur son serveur, le chemin est transmis tel quel, sans réécriture.

## 9. Limites et pistes d'amélioration

- **La DMZ n'est pas un segment séparé.** Conformément à l'énoncé, le proxy et les serveurs internes partagent le réseau 192.168.51.0/24. Le trafic entre eux est commuté par le pont `br0` et ne traverse pas la chaîne FORWARD : un proxy compromis pourrait atteindre tous les ports des serveurs internes. Une vraie DMZ placerait le proxy sur un segment distinct (troisième interface du routeur ou VLAN), avec une seule règle autorisée de la DMZ vers 192.168.51.20:80 et 192.168.51.30:80.
- **HTTP sans chiffrement** : les identifiants WordPress et Nextcloud circulent en clair entre la salle et le proxy. Ajouter HTTPS sur le proxy (section 8, question 3).
- **Chaîne INPUT du routeur non filtrée** : le SSH du routeur reste ouvert à toute la salle. Le filtrage de l'INPUT et la restriction de SSH font l'objet du TP7.
- **Mot de passe administrateur WordPress** initial faible, à remplacer.

## 10. Contenu du dépôt

```text
.
├── README.md                              documentation technique (ce fichier)
├── configs/
│   ├── rt-ssir/
│   │   ├── nat-ssir.sh                    routage, NAT, DNAT, filtrage (version finale)
│   │   └── nat-ssir.service               lancement au démarrage
│   ├── dmz-nginx/
│   │   ├── ssir_proxy.conf                reverse proxy Nginx
│   │   └── interfaces                     adresse fixe 192.168.51.10
│   ├── web-wp/
│   │   ├── installation_wordpress.sh      installation Apache, MariaDB, WordPress
│   │   ├── ssir.html                      page de test de l'énoncé
│   │   └── interfaces                     adresse fixe 192.168.51.20
│   ├── nas-nc/
│   │   ├── installation_nextcloud.sh      installation Apache, MariaDB, Nextcloud
│   │   ├── nextcloud-apache.conf          configuration Apache
│   │   └── interfaces                     adresse fixe 192.168.51.30
│   └── commun/resolv.conf                 DNS des serveurs
├── scripts/
│   ├── identite_serveur.sh                identité et adresse fixe d'un clone
│   ├── test_acces_dmz.ps1                 validation de la matrice de flux (Windows)
│   └── collecte_preuves_tp6.sh            collecte des journaux du routeur
└── preuves/
    ├── PREUVES.md                         index des preuves
    ├── captures/                          captures d'écran
    └── journaux/                          sorties de commandes
```
