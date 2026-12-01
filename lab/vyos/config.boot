/* Configuration VyOS de la passerelle / pare-feu du lab CTF. */
/* Routeur sur un baton : eth1 porte les trois VLANs en sous-interfaces 802.1q. */
/* eth0 = reseau de gestion (sortie "internet" via NAT). */

interfaces {
    ethernet eth0 {
        /* Interface de gestion, adresse fournie par containerlab (DHCP). */
        address dhcp
        description "mgmt / wan"
    }
    ethernet eth1 {
        description "trunk vers OVS"
        /* VLAN 10 - utilisateurs */
        vif 10 {
            address 10.10.10.1/24
            description "gw-users"
        }
        /* VLAN 20 - administration / monitoring */
        vif 20 {
            address 10.10.20.1/24
            description "gw-admin"
        }
        /* VLAN 100 - DMZ / services exposes */
        vif 100 {
            address 10.10.100.1/24
            description "gw-dmz"
        }
    }
    loopback lo {
    }
}

/* Traduction d'adresses pour la sortie vers le reseau de gestion. */
nat {
    source {
        rule 100 {
            outbound-interface {
                name eth0
            }
            source {
                address 10.10.0.0/16
            }
            translation {
                address masquerade
            }
        }
    }
}

/* Pare-feu : politique de transit par defaut = rejet, autorisations explicites. */
firewall {
    ipv4 {
        forward {
            filter {
                default-action drop
                /* Autorise les sessions deja etablies dans les deux sens. */
                rule 10 {
                    action accept
                    state {
                        established enable
                        related enable
                    }
                }
                /* users -> dmz : web (80/443) et bastion SSH (22) */
                rule 100 {
                    action accept
                    inbound-interface {
                        name eth1.10
                    }
                    outbound-interface {
                        name eth1.100
                    }
                    protocol tcp
                    destination {
                        port 22,80,443
                    }
                }
                /* users -> admin : consultation Grafana uniquement (3000) */
                rule 110 {
                    action accept
                    inbound-interface {
                        name eth1.10
                    }
                    outbound-interface {
                        name eth1.20
                    }
                    protocol tcp
                    destination {
                        port 3000
                    }
                }
                /* dmz -> admin : envoi des logs (syslog 1514) et metriques (loki 3100, mimir 9009) */
                rule 200 {
                    action accept
                    inbound-interface {
                        name eth1.100
                    }
                    outbound-interface {
                        name eth1.20
                    }
                    protocol tcp_udp
                    destination {
                        port 1514,3100,9009
                    }
                }
                /* admin -> tout : administration autorisee */
                rule 300 {
                    action accept
                    inbound-interface {
                        name eth1.20
                    }
                }
                /* journalise le trafic rejete pour analyse (reponse a incident) */
                rule 900 {
                    action drop
                    log
                }
            }
        }
    }
}

system {
    host-name vyos-gw
    /* Journalisation vers le collecteur Alloy (VLAN admin). */
    syslog {
        host 10.10.20.13 {
            facility all {
                level info
            }
            port 1514
            protocol udp
        }
    }
}
