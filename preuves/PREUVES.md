# Index des preuves - TP6

Toutes les preuves ont été produites pendant la réalisation du TP, le 12 décembre 2026, sur les VM `rt-ssir` (routeur), `dmz-nginx` (reverse proxy), `web-wp` (WordPress), `nas-nc` (Nextcloud) et `client-ssir`, depuis le PC Windows jouant le rôle de poste de la salle.

- [`captures/`](captures/) : captures d'écran (consoles des VM, navigateur, iPhone, VirtualBox) ;
- [`journaux/`](journaux/) : sorties de commandes copiées depuis les terminaux SSH et PowerShell.

Les mots de passe apparaissant dans certaines sorties ont été remplacés par `********`.

## Correspondance avec les livrables demandés

| Livrable demandé | Preuves |
|---|---|
| Fichiers de configuration | [`../configs/`](../configs/) |
| Scripts réalisés | [`../scripts/`](../scripts/), scripts d'installation dans `../configs/web-wp/` et `../configs/nas-nc/` |
| Règles de filtrage | [`../configs/rt-ssir/nat-ssir.sh`](../configs/rt-ssir/nat-ssir.sh), J09, J14, J15, J17, J18 |
| Fonctionnement des services | J03 à J08, J10, C10 à C14 |
| Accès autorisés | J10, J11, J16, C10 à C14, C20 |
| Accès interdits | J12, J13 (faille avant durcissement), J16, J17 |
| Journaux | J08 (Apache), J11 (Nginx), J17 (refus du pare-feu) |
| Persistance | J18 |

## Captures d'écran

| Réf. | Fichier | Contenu | Étape |
|---|---|---|---|
| C01 | [`01_dmz-nginx_adresse_provisoire_dhcp.png`](captures/01_dmz-nginx_adresse_provisoire_dhcp.png) | Clone `dmz-nginx` au premier démarrage : 192.168.51.114 reçue du DHCP du routeur | 1 |
| C02 | [`02_web-wp_adresse_provisoire_dhcp.png`](captures/02_web-wp_adresse_provisoire_dhcp.png) | Clone `web-wp` : 192.168.51.100 | 1 |
| C03 | [`03_nas-nc_adresse_provisoire_dhcp.png`](captures/03_nas-nc_adresse_provisoire_dhcp.png) | Clone `nas-nc` : 192.168.51.126 | 1 |
| C10 | [`10_wordpress_accueil_navigateur_salle.png`](captures/10_wordpress_accueil_navigateur_salle.png) | Page d'accueil WordPress depuis le navigateur Windows, `http://192.168.1.27/` | 6 |
| C11 | [`11_wordpress_tableau_de_bord_via_proxy.png`](captures/11_wordpress_tableau_de_bord_via_proxy.png) | Tableau de bord WordPress (`admin-ssir`) via le proxy | 6 |
| C12 | [`12_nextcloud_connexion_via_proxy.png`](captures/12_nextcloud_connexion_via_proxy.png) | Page de connexion Nextcloud, `http://192.168.1.27/nextcloud/` | 6 |
| C13 | [`13_nextcloud_tableau_de_bord_via_proxy.png`](captures/13_nextcloud_tableau_de_bord_via_proxy.png) | Tableau de bord Nextcloud (`admin-nc`) via le proxy | 6 |
| C14 | [`14_iphone_wordpress_via_proxy.jpeg`](captures/14_iphone_wordpress_via_proxy.jpeg) | WordPress depuis l'iPhone (Wi-Fi de la Livebox) | 6 |
| C20 | [`20_client-ssir_sortie_internet_apres_durcissement.png`](captures/20_client-ssir_sortie_internet_apres_durcissement.png) | `client-ssir` joint `deb.debian.org` après durcissement : la sortie du LAN est préservée | 7 |
| C30a | [`30a_instantane_rt-ssir.png`](captures/30a_instantane_rt-ssir.png) | Instantanés de `rt-ssir` : « TP5 OK », « avant durcissement », « TP6 OK » | 8 |
| C30b | [`30b_instantane_client-ssir.png`](captures/30b_instantane_client-ssir.png) | Instantané « TP6 OK » de `client-ssir` | 8 |
| C30c | [`30c_instantane_dmz-nginx.png`](captures/30c_instantane_dmz-nginx.png) | Instantané « TP6 OK » de `dmz-nginx` | 8 |
| C30d | [`30d_instantane_web-wp.png`](captures/30d_instantane_web-wp.png) | Instantané « TP6 OK » de `web-wp` | 8 |
| C30e | [`30e_instantane_nas-nc.png`](captures/30e_instantane_nas-nc.png) | Instantané « TP6 OK » de `nas-nc` | 8 |

## Journaux

| Réf. | Fichier | Contenu | Étape |
|---|---|---|---|
| J01 | [`01_identite_adresse_fixe_dmz-nginx.txt`](journaux/01_identite_adresse_fixe_dmz-nginx.txt) | Nouvelle identité, adresse fixe 192.168.51.10, clé SSH par rebond | 1 |
| J02 | [`02_dns_resolv_conf_vide_et_correction.txt`](journaux/02_dns_resolv_conf_vide_et_correction.txt) | `resolv.conf` vidé par dhcpcd, correction et persistance | 1 |
| J03 | [`03_nginx_installe_dmz.txt`](journaux/03_nginx_installe_dmz.txt) | Nginx actif, joignable depuis le routeur | 2 |
| J04 | [`04_wordpress_installation.txt`](journaux/04_wordpress_installation.txt) | Base `wordpress`, WP-CLI, installation, tests depuis le routeur | 3 |
| J05 | [`05_nextcloud_tmpfs_sature.txt`](journaux/05_nextcloud_tmpfs_sature.txt) | Échec de décompression dans `/tmp` (tmpfs), correction | 4 |
| J06 | [`06_nextcloud_installation.txt`](journaux/06_nextcloud_installation.txt) | Apache, `occ maintenance:install`, `trusted_domains`, `trusted_proxies`, `status.php` | 4 |
| J07 | [`07_reverse_proxy_tests.txt`](journaux/07_reverse_proxy_tests.txt) | `nginx -t`, tests `/ping`, page de test, WordPress, Nextcloud via le proxy | 5 |
| J08 | [`08_web-wp_journal_apache_source_proxy.txt`](journaux/08_web-wp_journal_apache_source_proxy.txt) | Journal Apache : source 192.168.51.10 (le proxy) | 5 |
| J09 | [`09_dnat_regles_initiales.txt`](journaux/09_dnat_regles_initiales.txt) | Première version du DNAT et des règles FORWARD (politique ACCEPT) | 6 |
| J10 | [`10_salle_acces_via_proxy_powershell.txt`](journaux/10_salle_acces_via_proxy_powershell.txt) | Accès depuis la salle via 192.168.1.27 (PowerShell) | 6 |
| J11 | [`11_proxy_journal_client_reel.txt`](journaux/11_proxy_journal_client_reel.txt) | Journal Nginx : client réel 192.168.1.25 | 6 |
| J12 | [`12_salle_acces_direct_sans_route.txt`](journaux/12_salle_acces_direct_sans_route.txt) | Accès direct sans route : échec dû au routage | 6 |
| J13 | [`13_faille_avant_durcissement.txt`](journaux/13_faille_avant_durcissement.txt) | **Faille** : SSH vers 192.168.51.30 accessible depuis la salle (FORWARD = ACCEPT) | 7.1 |
| J14 | [`14_durcissement_forward_drop.txt`](journaux/14_durcissement_forward_drop.txt) | Politique FORWARD passée à DROP | 7.2 |
| J15 | [`15_dnat_trop_large_et_correction.txt`](journaux/15_dnat_trop_large_et_correction.txt) | DNAT trop large détecté, restreint à `dst-type LOCAL` | 7.3 |
| J16 | [`16_validation_apres_durcissement.txt`](journaux/16_validation_apres_durcissement.txt) | Accès interdits bloqués, accès via le proxy maintenu | 7.3 |
| J17 | [`17_journal_refus_et_compteurs.txt`](journaux/17_journal_refus_et_compteurs.txt) | Refus `FWD-DROP` et compteurs des règles | 7.3 |
| J18 | [`18_persistance_apres_redemarrage.txt`](journaux/18_persistance_apres_redemarrage.txt) | Règles restaurées après redémarrage du routeur | 8.1 |

## Preuves complémentaires (facultatives)

| Preuve | Comment l'obtenir |
|---|---|
| Matrice de flux rejouée automatiquement | PowerShell administrateur : `.\scripts\test_acces_dmz.ps1 -AvecRoute`, puis capture du tableau |
| État complet du routeur (`iptables-save`, refus, tests du proxy) | Sur `rt-ssir` : `bash collecte_preuves_tp6.sh`, puis récupération de l'archive avec `scp ssir@192.168.1.27:~/preuves-tp6-rt-ssir-*.tar.gz preuves/journaux/` |
